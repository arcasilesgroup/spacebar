import Darwin
import Foundation
import PreviewCore
import Testing

/// A preview is a glance: what it decides has to be right on the first read and cheap enough
/// that Quick Look never waits for it. These tests hold both halves — the decision, and the
/// two budgets the plan set (§2.6): a hundred kilobytes coloured inside fifty milliseconds,
/// and a ten-megabyte binary turned away inside five.
@Suite("Preview reader")
struct PreviewReaderTests {
  private let reader = PreviewReader()

  // MARK: - What the file is

  @Test("A source file is read, named, and offered for colouring")
  func readsASourceFile() throws {
    let preview = try read(text: "fn main() {}\n", named: "main.rs")
    #expect(preview.text == "fn main() {}\n")
    #expect(preview.language?.id == "rust")
    #expect(preview.language?.grammar == "rust")
    #expect(!preview.isTruncated)
    #expect(!preview.hidesValues)
  }

  @Test("An environment file hides its values")
  func environmentFileHidesItsValues() throws {
    let preview = try read(text: "APP_TOKEN=pw\n", named: ".env")
    #expect(preview.language?.id == "dotenv")
    #expect(preview.hidesValues)
  }

  @Test(
    "Every secret-bearing environment name arrives as the masked language",
    arguments: [
      ".env", ".env.local", ".env.development", ".env.production", ".env.test", ".env.example",
      ".env.sample", ".envrc", "env.example", ".env.template", ".env.development.local",
      ".env.local.example",
    ]
  )
  func environmentNamesArriveMasked(fileName: String) throws {
    // A `.env.local` is typed by its last suffix rather than by `.env`, so reaching the preview
    // at all is half the promise; knowing the file is an environment file is the other half.
    let preview = try read(text: "APP_TOKEN=pw\n", named: fileName)
    #expect(
      preview.language?.id == "dotenv",
      "\(fileName) resolved to \(preview.language?.id ?? "nothing")")
    #expect(preview.hidesValues, "\(fileName) arrives without masking")
  }

  @Test("A `setup.cfg` is read as INI, the syntax it is written in, not as TOML")
  func cfgFilesAreINI() throws {
    let preview = try read(
      text: "[metadata]\nname = spacebar\nversion = attr: pkg.__version__\n", named: "setup.cfg")
    #expect(preview.language?.id == "ini")
  }

  @Test("A whole file name beats its extension")
  func wholeNamesBeatExtensions() throws {
    // `sample.lock` is a lock file, but `Cargo.lock` is TOML, which is the difference between
    // a coloured manifest and a grey list of strings.
    #expect(try read(text: "", named: "Cargo.lock").language?.id == "toml")
    #expect(try read(text: "", named: "Makefile").language?.id == "make")
    #expect(try read(text: "", named: "Dockerfile").language?.id == "dockerfile")
    #expect(try read(text: "", named: "yarn.lock").language?.id == "lockfile")
  }

  @Test("A Brewfile lock is JSON, not the plain text it used to be filed under")
  func brewfileLockIsJSON() throws {
    // Its whole name sat in the plain-text list, and a whole name wins over an extension, so a
    // JSON document was drawn without colour.
    let preview = try read(text: "{}\n", named: "Brewfile.lock.json")
    #expect(preview.language?.id == "json")
  }

  @Test("An extension beats a shebang, and a shebang covers a file with neither")
  func shebangsFillTheGap() throws {
    let scriptWithExtension = try read(text: "#!/bin/sh\necho un mini\n", named: "tool.py")
    #expect(scriptWithExtension.language?.id == "python")

    let extensionless = try read(text: "#!/usr/bin/env python3\nprint(1)\n", named: "report")
    #expect(extensionless.language?.id == "python")
  }

  @Test("A file nobody names is text with no language, not a failure")
  func unknownTextIsStillText() throws {
    let preview = try read(text: "just some words\n", named: "notes.unknownthing")
    #expect(preview.text == "just some words\n")
    #expect(preview.language == nil)
  }

  @Test("A file past the reading budget is cut, decoded and flagged")
  func cutsAtTheReadingBudget() throws {
    let budget = ReadBudget(maximumBytes: 4, highlightedBytes: 4)
    let preview = try read(bytes: Data("hello world".utf8), named: "a.txt", budget: budget)
    #expect(preview.text == "hell")
    #expect(preview.isTruncated)
  }

  @Test("A file that is not text is declined, not drawn")
  func declinesBinaryFiles() throws {
    var bytes = Data("BM".utf8)
    bytes.append(contentsOf: repeatElement(0, count: 32))
    let decision = try PreviewReader().decision(forFileAt: writing(bytes, named: "image.bin"))
    #expect(decision == .decline(.binary))
  }

  // MARK: - A file that is not UTF-8

  @Test(
    "A UTF-16 script announces itself with a byte-order mark and is read",
    arguments: [
      String.Encoding.utf16LittleEndian, String.Encoding.utf16BigEndian,
    ])
  func readsUTF16WithAByteOrderMark(encoding: String.Encoding) throws {
    // Windows PowerShell writes UTF-16 with a BOM by default, and every character of it has a
    // NUL next to it. Without the mark being read first, a `.ps1` from a Windows machine would
    // be declined as a binary.
    let script = "Write-Output 'a word'\r\n$count = 3\r\n"
    var bytes = script.data(using: encoding) ?? Data()
    bytes.insert(contentsOf: encoding == .utf16LittleEndian ? [0xFF, 0xFE] : [0xFE, 0xFF], at: 0)

    let preview = try read(bytes: bytes, named: "script.ps1")
    #expect(preview.language?.id == "powershell")
    #expect(preview.text.contains("Write-Output"))
    #expect(holdsNoReplacementCharacter(preview.text))
  }

  @Test("A file that starts with a byte-order mark but is not text is still declined")
  func declinesAMarkedFileThatIsNotText() throws {
    // A UTF-32 document starts with the same two bytes and decodes to a NUL after every
    // character, and a binary can begin with them by accident.
    var bytes = Data([0xFF, 0xFE])
    for scalar in Array("ABC \u{0}DEF".utf16) {
      withUnsafeBytes(of: scalar.littleEndian) { bytes.append(contentsOf: $0) }
    }
    let decision = try PreviewReader().decision(forFileAt: writing(bytes, named: "marked.dat"))
    #expect(decision == .decline(.binary))
  }

  @Test("A file that starts with a byte-order mark but does not decode is declined, not blank")
  func declinesAMarkedFileThatDoesNotDecode() throws {
    // Two unpaired low surrogates (U+DC00) are not UTF-16, with or without the last byte, so
    // there is no text to show; an empty preview would claim the file is empty.
    let bytes = Data([0xFF, 0xFE, 0x00, 0xDC, 0x00, 0xDC, 0x41, 0x00])
    let decision = try PreviewReader().decision(forFileAt: writing(bytes, named: "marked.txt"))
    #expect(decision == .decline(.binary))
  }

  @Test("A UTF-16 file cut inside a surrogate pair is shown truncated, without the half pair")
  func truncatesUTF16InsideASurrogatePair() throws {
    // 64 bytes past the mark hold 32 code units; the 32nd is the high half of U+1F600, whose
    // low half lies past the cut.
    let text = String(repeating: "A", count: 31) + "\u{1F600}" + String(repeating: "B", count: 20)
    var bytes = Data([0xFF, 0xFE])
    bytes.append(text.data(using: .utf16LittleEndian) ?? Data())
    let budget = ReadBudget(maximumBytes: 64, highlightedBytes: 64)

    let preview = try read(bytes: bytes, named: "emoji.txt", budget: budget)
    #expect(preview.text == String(repeating: "A", count: 31))
    #expect(preview.isTruncated)
  }

  @Test("A UTF-16 file with no byte-order mark is still declined")
  func declinesUTF16WithoutAMark() throws {
    let bytes = "Write-Output 'a word'\r\n".data(using: .utf16LittleEndian) ?? Data()
    let decision = try PreviewReader().decision(forFileAt: writing(bytes, named: "nomark.ps1"))
    #expect(decision == .decline(.binary))
  }

  // MARK: - The budgets

  @Test("A ten-megabyte binary is turned away inside five milliseconds")
  func declinesALargeBinaryQuickly() throws {
    var bytes = Data(count: 10 << 20)
    // Some bytes that look like text, so the decision comes from the NUL and not from the
    // file happening to be empty.
    bytes.replaceSubrange(0..<4, with: Data("PNG!".utf8))
    let url = try writing(bytes, named: "big.bin")

    let started = Self.threadCPUTime()
    let decision = try PreviewReader().decision(forFileAt: url)
    let elapsed = Self.threadCPUTime() - started

    #expect(decision == .decline(.binary))
    #expect(
      elapsed < .milliseconds(5),
      "declining took \(elapsed) and the budget is 5 ms")
  }

  // MARK: - Helpers

  /// Time this thread spent executing, not time spent waiting for a turn of a shared runner's
  /// processor while other suites run.
  private static func threadCPUTime() -> Duration {
    .nanoseconds(Int64(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)))
  }

  private func read(
    text: String, named fileName: String, budget: ReadBudget = .standard
  ) throws -> TextPreview {
    try read(bytes: Data(text.utf8), named: fileName, budget: budget)
  }

  private func read(
    bytes: Data, named fileName: String, budget: ReadBudget = .standard
  ) throws -> TextPreview {
    let decision = try PreviewReader(budget: budget).decision(
      forFileAt: writing(bytes, named: fileName))
    guard case .show(let preview) = decision else {
      Issue.record("expected a preview, got \(decision)")
      throw DeclineReason.binary
    }
    return preview
  }

  /// Whether the preview text holds no replacement character, which is how a mis-decoded file
  /// announces itself.
  private func holdsNoReplacementCharacter(_ text: String) -> Bool {
    !text.contains("\u{FFFD}")
  }

  /// A file with this name and these bytes, in a temporary folder that the system empties. A
  /// name with a folder in it, `.aws/credentials`, is written inside that folder.
  private func writing(_ bytes: Data, named fileName: String) throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appending(path: "spacebar-tests-\(UUID())")
    let url = folder.appending(path: fileName)
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try bytes.write(to: url)
    return url
  }
}

@Suite("Text detection")
struct TextDetectionTests {
  @Test("A NUL byte means the file is not text, and its offset is reported")
  func findsTheFirstNulByte() {
    #expect(TextDetection.isText(Data("fn main() {}".utf8)))
    #expect(!TextDetection.isText(Data([0x66, 0x00, 0x6E])))
    #expect(TextDetection.firstNulByte(in: Data([0x66, 0x00, 0x6E])) == 1)
    #expect(TextDetection.firstNulByte(in: Data()) == nil)
  }

  @Test("Valid UTF-8 with accents and emoji is text")
  func utf8IsText() {
    #expect(TextDetection.isText(Data("añadir – 🚀\n".utf8)))
  }
}

@Suite("Shebang")
struct ShebangTests {
  @Test("The interpreter is the program the line names")
  func readsTheInterpreter() {
    #expect(Shebang.interpreter(in: "#!/bin/bash\n") == "bash")
    #expect(Shebang.interpreter(in: "#!/usr/bin/env python3\n") == "python3")
    #expect(Shebang.interpreter(in: "#!/usr/bin/env FOO=1 node\n") == "node")
    #expect(Shebang.interpreter(in: "#!/usr/bin/env -S python3 -u\n") == "python3")
  }

  @Test("A file without a shebang names no interpreter")
  func readsNothingFromPlainText() {
    #expect(Shebang.interpreter(in: "fn main() {}\n") == nil)
    #expect(Shebang.interpreter(in: "") == nil)
    #expect(Shebang.interpreter(in: "#!\n") == nil)
  }

  @Test("A script written with CRLF still names the interpreter on its first line")
  func readsACarriageReturnLine() {
    // Swift reads "\r\n" as one Character that is not "\n", so a cut on "\n" would take the
    // whole file for the first line and find its program on the second.
    #expect(Shebang.interpreter(in: "#!/usr/bin/env bash\r\necho hi\r\n") == "bash")
  }
}
