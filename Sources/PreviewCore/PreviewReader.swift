import Foundation

/// Reads a file once and answers what the preview should do with it.
///
/// Two things decide the answer and neither costs a second read: the first eight kilobytes
/// say whether the file is text at all, and the file's name — then its extension, then its
/// `#!` line — says what language it is. Everything after that is the reading budget.
public struct PreviewReader: Sendable {
  public let budget: ReadBudget

  public init(budget: ReadBudget = .standard) {
    self.budget = budget
  }

  /// What to draw for this file. Throws only when the file cannot be read: a file that is
  /// not text is a decision, not an error.
  public func decision(forFileAt url: URL) throws -> PreviewDecision {
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }

    // The sniff window, then the rest. A binary is turned away after the first read, so the
    // megabyte behind a disk image is never touched.
    let leading = try handle.read(upToCount: TextDetection.sniffedByteCount) ?? Data()

    // A byte-order mark is read before the NUL sniff: every character of a UTF-16 file has a
    // zero in it, and Windows PowerShell writes its scripts that way. Without this a `.ps1`
    // from a Windows machine would be declined as binary.
    if let mark = TextDetection.byteOrderMark(in: leading) {
      let bytes = try allBytes(of: handle, startingWith: leading)
      guard let preview = utf16Preview(of: bytes, mark: mark, url: url)
      else { return .decline(.binary) }
      return .show(preview)
    }

    // A binary property list is text once it is decoded, and the plist type is one this
    // preview claims: decode it to XML within the same reading budget rather than decline it.
    if TextDetection.opensBinaryPropertyList(leading) {
      let bytes = try allBytes(of: handle, startingWith: leading)
      guard
        let xml = try? PropertyListSerialization.data(
          fromPropertyList: PropertyListSerialization.propertyList(from: bytes, format: nil),
          format: .xml, options: 0)
      else { return .decline(.binary) }
      let (text, isTruncated) = budget.visibleText(of: xml)
      return .show(
        TextPreview(
          text: text,
          isTruncated: isTruncated,
          language: LanguageCatalog.propertyList,
          secretLayout: nil))
    }

    guard TextDetection.isText(leading) else { return .decline(.binary) }

    let bytes = try allBytes(of: handle, startingWith: leading)
    let (text, isTruncated) = budget.visibleText(of: bytes)
    let language = language(forFileAt: url, leadingText: text)

    return .show(
      TextPreview(
        text: text,
        isTruncated: isTruncated,
        language: language,
        secretLayout: secretLayout(forFileAt: url, language: language, leadingText: text)
      )
    )
  }

  /// Everything the budget allows, given the first window that has already been read.
  private func allBytes(of handle: FileHandle, startingWith leading: Data) throws -> Data {
    guard leading.count < budget.maximumBytes + 1,
      leading.count == TextDetection.sniffedByteCount
    else { return leading }
    var bytes = leading
    let remainder = try handle.read(upToCount: budget.maximumBytes + 1 - bytes.count) ?? Data()
    bytes.append(remainder)
    return bytes
  }

  /// The preview of a file that announced itself as UTF-16, or nil when it is not text after
  /// all — a binary that happens to begin with the two bytes of a byte-order mark, bytes that do
  /// not decode as UTF-16, or a UTF-32 document, which starts with the same mark and decodes to
  /// a NUL after every character.
  private func utf16Preview(
    of bytes: Data, mark: TextDetection.ByteOrderMark, url: URL
  ) -> TextPreview? {
    let isTruncated = bytes.count > budget.maximumBytes
    var body = bytes.dropFirst(mark.byteCount).prefix(budget.maximumBytes)
    let encoding: String.Encoding =
      mark == .utf16LittleEndian ? .utf16LittleEndian : .utf16BigEndian
    // A cut at the budget can land inside a code unit or between the two halves of a surrogate
    // pair; the incomplete character is dropped rather than decoded as a replacement character.
    body = body.prefix(body.count - body.count % 2)
    if isTruncated, body.count >= 2 {
      let last = Array(body.suffix(2))
      let unit =
        mark == .utf16LittleEndian
        ? UInt16(last[0]) | UInt16(last[1]) << 8 : UInt16(last[0]) << 8 | UInt16(last[1])
      if (0xD800...0xDBFF).contains(unit) { body = body.dropLast(2) }
    }
    guard let text = String(data: body, encoding: encoding), !text.contains("\u{0}")
    else { return nil }

    let language = language(forFileAt: url, leadingText: text)
    return TextPreview(
      text: text,
      isTruncated: isTruncated,
      language: language,
      secretLayout: secretLayout(forFileAt: url, language: language, leadingText: text)
    )
  }

  /// How the secrets in a file are laid out, or nil when it has none to hide: a PEM block by its
  /// opening line whatever the file is called, a credential file by its name, and any other
  /// environment file as assignments.
  func secretLayout(forFileAt url: URL, language: Language?, leadingText: String) -> SecretLayout? {
    if SecretMasker.opensPEMBlock(leadingText) { return .pemBlock }
    let credentialLayout = LanguageCatalog.credentialLayout(
      forFileName: url.lastPathComponent,
      inFolder: url.deletingLastPathComponent().lastPathComponent)
    if let credentialLayout { return credentialLayout }
    return language == LanguageCatalog.environment ? .environment : nil
  }

  /// The language a file is shown as: its whole name first — `Makefile`, `Cargo.lock` and
  /// `Dockerfile` have no extension worth reading, and `.aws/credentials` needs its folder too —
  /// then a PEM block's opening line, which makes a key with no telling name an environment file
  /// so its body is hidden, then its extension, then the interpreter its first line names.
  func language(forFileAt url: URL, leadingText: String) -> Language? {
    let fileName = url.lastPathComponent
    let folderName = url.deletingLastPathComponent().lastPathComponent
    if let byName = LanguageCatalog.language(forFileName: fileName, inFolder: folderName) {
      return byName
    }
    if SecretMasker.opensPEMBlock(leadingText) { return LanguageCatalog.environment }
    if let byExtension = Self.language(forPathExtension: (fileName as NSString).pathExtension) {
      return byExtension
    }
    guard let interpreter = Shebang.interpreter(in: leadingText) else { return nil }
    return LanguageCatalog.language(forInterpreter: interpreter)
  }

  /// The language an extension names, or nil when there is no extension to read.
  private static func language(forPathExtension pathExtension: String) -> Language? {
    guard !pathExtension.isEmpty else { return nil }
    return LanguageCatalog.language(forFileExtension: pathExtension)
  }
}

/// The interpreter a script's first line asks for.
public enum Shebang {
  /// The program name a `#!` line names, with its path and its arguments removed, or nil
  /// when the file does not start with one.
  ///
  /// `#!/usr/bin/env python3 -u` is `python3`: `env` runs the program it is given, so the
  /// name that decides the language is the argument, not `env` itself.
  public static func interpreter(in text: String) -> String? {
    let firstLine = text.prefix(256).prefix { !$0.isNewline }
    guard firstLine.hasPrefix("#!") else { return nil }

    let words = firstLine.dropFirst(2)
      .split(whereSeparator: \.isWhitespace)
      .map(String.init)
    guard let program = words.first else { return nil }

    let name = (program as NSString).lastPathComponent
    guard name == "env" else { return name }
    // `env` takes its own options and then the program: `env -S python3 -u`,
    // `env FOO=1 node`. The first word that is neither an option nor an assignment is it.
    let isOptionOrAssignment = { (word: String) in word.hasPrefix("-") || word.contains("=") }
    return words.dropFirst().first { !isOptionOrAssignment($0) }
      .map { ($0 as NSString).lastPathComponent }
  }
}
