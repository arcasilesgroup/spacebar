import AppKit
import Foundation
import PreviewCore
import PreviewRendering
import SyntaxHighlighting
import Testing

/// What a preview looks like, written down — the painted text, not the tokens behind it.
///
/// A snapshot here is the attributed string the text view is handed, taken apart into the runs
/// it actually consists of: for each run, the colour it resolved to, the font it is set in, and
/// the characters it covers. It is taken twice per sample, once in each appearance, because
/// the pass criterion asks for a light snapshot and a dark one and the colours come from the
/// system rather than from this repository.
///
/// Taking it from the painted string rather than from the token list is the point: a change in
/// how attributes are applied — a colour written in the wrong order, a span that stops being
/// painted, the truncation band losing its place — shows up here, and a snapshot built from the
/// tokens would have missed every one of those.
///
/// Recording: run with `SPACEBAR_UPDATE_SNAPSHOTS=1` to write the files instead of comparing.
@MainActor
@Suite("Preview snapshots")
struct SnapshotTests {
  private static let folder = URL(filePath: #filePath)
    .deletingLastPathComponent()  // PreviewRenderingTests
    .appending(path: "__Snapshots__")

  @Test(
    "Every sample paints the runs it is expected to paint",
    .enabled(if: SnapshotGrammars.isAvailable, SnapshotGrammars.skipReason),
    arguments: SampleCorpus.fileNames
  )
  func samplePaintsItsSnapshot(fileName: String) throws {
    let language = try #require(
      SampleCorpus.colouredLanguage(of: fileName), "\(fileName) has no grammar to colour it")
    let text = try SampleCorpus.text(of: fileName)
    let preview = TextPreview(
      text: text, isTruncated: false, language: language, secretLayout: nil)

    try Snapshot.compare(painted(preview), named: "\(fileName).painted", in: Self.folder)
  }

  @Test("Each role resolves to a different colour in each appearance")
  func themeMatchesItsSnapshot() throws {
    let theme = SemanticTheme()
    var lines = [
      "# What each role resolves to, per appearance.",
      "# A role's colour comes from a system colour, so this file changing means macOS changed it.",
    ]
    var coloursByAppearance: [Appearance: [TokenKind: String]] = [:]
    for appearance in Appearance.allCases {
      lines.append("")
      lines.append("[\(appearance.rawValue)]")
      for kind in TokenKind.allCases {
        let colour = Self.hex(theme.color(for: kind, appearance: appearance))
        coloursByAppearance[appearance, default: [:]][kind] = colour
        lines.append("\(Self.padded(kind.rawValue, to: 14)) \(colour)")
      }
      let colours = coloursByAppearance[appearance, default: [:]].values
      #expect(
        Set(colours).count == TokenKind.allCases.count,
        "two roles share a colour in \(appearance.rawValue)")
    }
    for kind in TokenKind.allCases {
      #expect(
        coloursByAppearance[.light]?[kind] != coloursByAppearance[.dark]?[kind],
        "\(kind) looks the same in light and dark")
    }
    try Snapshot.compare(
      lines.joined(separator: "\n") + "\n", named: "theme", in: Self.folder)
  }

  @Test("A preview of an environment file never contains its values")
  func maskedPreviewCarriesNoSecret() throws {
    let preview = TextPreview(
      text: "APP_TOKEN=pw\n" + "DATABASE_URL=postgres://user:pw@example/db\n",
      isTruncated: false,
      language: LanguageCatalog.environment,
      secretLayout: .assignments
    )
    let drawn = HighlightedText().attributedString(for: preview.withValuesHidden, budget: .standard)

    #expect(!drawn.string.contains("APP_TOKEN=pw"))
    #expect(!drawn.string.contains("postgres://"))
    #expect(drawn.string.contains("APP_TOKEN="))
    #expect(drawn.string.contains("DATABASE_URL="))
  }

  @Test("A PEM block is painted with its delimiters and without its body")
  func pemKeyPaintsItsSnapshot() throws {
    // A certificate rather than a key, and assembled from parts: the paint is the same for any
    // PEM block, and a test fixture that spells a key header out is indistinguishable from the
    // thing it imitates to the scanners that read this repository's history.
    let folder = FileManager.default.temporaryDirectory.appending(path: "spacebar-pem-\(UUID())")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let url = folder.appending(path: "server.pem")
    let begin = "-----BEGIN " + "CERTIFICATE-----"
    let end = "-----END " + "CERTIFICATE-----"
    try Data("\(begin)\nAAAA\nBBBB\n\(end)\n".utf8).write(to: url)
    guard case .show(let preview) = try PreviewReader().decision(forFileAt: url) else {
      Issue.record("the key was declined")
      return
    }

    try Snapshot.compare(
      painted(preview.withValuesHidden), named: "server.pem.painted", in: Self.folder)
  }

  @Test("A file past the reading budget says so, in the preview and in a quieter colour")
  func truncationIsVisible() throws {
    let budget = ReadBudget(maximumBytes: 4, highlightedBytes: 4)
    let preview = TextPreview(
      text: "abcd", isTruncated: true, language: LanguageCatalog.rust, secretLayout: nil)
    let drawn = PreviewRenderer().render(
      .code(preview), availableWidth: 600, isTruncated: true, budget: budget
    ).text

    #expect(drawn.string.hasPrefix("abcd\n"))
    #expect(drawn.string.hasSuffix(" of this file."))
    #expect(drawn.string.components(separatedBy: "Showing the first").count == 2)
    let noticeStart = ("abcd\n" as NSString).length
    let colour = drawn.attribute(.foregroundColor, at: noticeStart, effectiveRange: nil) as? NSColor
    #expect(colour == .tertiaryLabelColor)
  }

  @Test(
    "A code file past the caller's colouring budget is drawn in one colour",
    .enabled(if: SnapshotGrammars.isAvailable, SnapshotGrammars.skipReason)
  )
  func rendererHonoursTheColouringBudget() {
    let preview = TextPreview(
      text: "fn main() { let x = 1; }\n", isTruncated: false, language: LanguageCatalog.rust,
      secretLayout: nil)
    let colours = { (budget: ReadBudget) -> Set<NSColor> in
      let drawn = PreviewRenderer().render(.code(preview), availableWidth: 600, budget: budget).text
      var found: Set<NSColor> = []
      drawn.enumerateAttribute(
        .foregroundColor, in: NSRange(location: 0, length: drawn.length)
      ) { value, _, _ in
        if let colour = value as? NSColor { found.insert(colour) }
      }
      return found
    }
    #expect(colours(.standard).count > 1)
    #expect(colours(ReadBudget(maximumBytes: 1_024, highlightedBytes: 4)) == [.labelColor])
  }

  @Test("Every role is a system catalog colour, so the system resolves it, Increase Contrast too")
  func rolesAreDynamicSystemColours() {
    let theme = SemanticTheme()
    for kind in TokenKind.allCases {
      #expect(theme.color(for: kind).type == .catalog, "\(kind) is a resolved colour")
    }
  }

  @Test("A live code preview carries catalog colours for the text view to resolve")
  func liveCodePreviewKeepsDynamicColours() {
    let preview = TextPreview(
      text: "fn main() { let x = 1; }\n", isTruncated: false, language: LanguageCatalog.rust,
      secretLayout: nil)
    let drawn = PreviewRenderer().render(
      .code(preview), availableWidth: 600, appearance: Appearance.dark.nsAppearance
    ).text
    var colours: [NSColor] = []
    drawn.enumerateAttribute(
      .foregroundColor, in: NSRange(location: 0, length: drawn.length)
    ) { value, _, _ in
      if let colour = value as? NSColor { colours.append(colour) }
    }
    #expect(!colours.isEmpty)
    for colour in colours {
      #expect(colour.type == .catalog, "\(colour) was resolved before it reached the view")
    }
  }

  // MARK: - What a snapshot is

  /// The painted preview as text: one line per run of characters that shares a set of
  /// attributes, in each appearance, with the truncation band named when there is one.
  private func painted(_ preview: TextPreview) -> String {
    var lines = [
      "# One line per painted run: <colour> <font> <pt> \"<characters>\".",
      "# The colour is what the system resolved the role to in that appearance.",
    ]
    let renderer = HighlightedText()
    for appearance in Appearance.allCases {
      lines.append("")
      lines.append("[\(appearance.rawValue)]")
      let drawn = renderer.attributedString(
        for: preview, budget: .standard, appearance: appearance)
      let characters = drawn.string as NSString
      drawn.enumerateAttributes(
        in: NSRange(location: 0, length: drawn.length), options: []
      ) { attributes, range, _ in
        let colour = (attributes[.foregroundColor] as? NSColor).map(Self.hex) ?? "?"
        let font = attributes[.font] as? NSFont
        let face = font.map { "\($0.fontName) \(Int($0.pointSize))" } ?? "?"
        lines.append(
          "\(colour) \(Self.padded(face, to: 20)) \(Self.quoted(characters.substring(with: range)))"
        )
      }
    }
    return lines.joined(separator: "\n") + "\n"
  }

  private static func padded(_ text: String, to width: Int) -> String {
    text.count >= width ? text : text + String(repeating: " ", count: width - text.count)
  }

  /// The run's characters, with the two that would break a line made visible.
  private static func quoted(_ text: String) -> String {
    let escaped =
      text
      .replacingOccurrences(of: "\\", with: "\\\\")
      .replacingOccurrences(of: "\n", with: "\\n")
      .replacingOccurrences(of: "\t", with: "\\t")
    return "\"\(escaped)\""
  }

  /// A colour as `#RRGGBB`, or `#RRGGBBAA` when it has transparency — which is how the two
  /// label colours recede behind the text: they are the label colour at a lower alpha, not a
  /// different hue, and a snapshot that printed them as solid black would say nothing.
  fileprivate static func hex(_ colour: NSColor) -> String {
    guard let rgb = colour.usingColorSpace(.sRGB) else { return "?" }
    let component = { (value: CGFloat) in String(format: "%02X", Int((value * 255).rounded())) }
    let opaque =
      "#" + component(rgb.redComponent) + component(rgb.greenComponent)
      + component(rgb.blueComponent)
    return rgb.alphaComponent < 0.999 ? opaque + component(rgb.alphaComponent) : opaque
  }
}

/// The sample files, found from this file's path so the test reads the repository it lives in.
enum SampleCorpus {
  static let folder = URL(filePath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appending(path: "Fixtures/Samples")

  static var fileNames: [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
  }

  static func text(of fileName: String) throws -> String {
    try String(contentsOf: folder.appending(path: fileName), encoding: .utf8)
  }

  /// The language a sample's name resolves to, when that language is coloured by a grammar.
  static func colouredLanguage(of fileName: String) -> PreviewCore.Language? {
    let language: PreviewCore.Language?
    if let byName = LanguageCatalog.language(forFileName: fileName) {
      language = byName
    } else {
      let fileExtension = (fileName as NSString).pathExtension
      language =
        fileExtension.isEmpty
        ? nil : LanguageCatalog.language(forFileExtension: fileExtension)
    }
    guard let language, let grammar = language.grammar else { return nil }
    return GrammarLibrary.shared.hasGrammar(named: grammar) ? language : nil
  }
}

enum SnapshotGrammars {
  static let isAvailable = !GrammarLibrary.shared.vendoredNames.isEmpty
  static let skipReason: Comment =
    "No grammars are vendored: run `swift run vendor-grammars`"
}

/// Reading and writing the committed snapshot files.
enum Snapshot {
  static var isRecording: Bool {
    ProcessInfo.processInfo.environment["SPACEBAR_UPDATE_SNAPSHOTS"] == "1"
  }

  static func compare(_ produced: String, named name: String, in folder: URL) throws {
    let url = folder.appending(path: "\(name).txt")
    let hasSnapshot = FileManager.default.fileExists(atPath: url.path)

    if isRecording {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try produced.write(to: url, atomically: true, encoding: .utf8)
      return
    }
    guard hasSnapshot else {
      // A missing snapshot is a failure, not a silent record: a new sample file that nobody
      // looked at would otherwise go green and be committed with no rendering checked.
      Issue.record(
        """
        \(name).txt has no recorded rendering. Record it with SPACEBAR_UPDATE_SNAPSHOTS=1, \
        read it, and commit it with the sample.
        """)
      return
    }
    let recorded = try String(contentsOf: url, encoding: .utf8)
    if recorded == produced { return }

    let recordedLines = recorded.split(separator: "\n", omittingEmptySubsequences: false)
    let producedLines = produced.split(separator: "\n", omittingEmptySubsequences: false)
    let firstDifference =
      Array(zip(recordedLines, producedLines))
      .firstIndex { $0 != $1 } ?? min(recordedLines.count, producedLines.count)
    let around =
      max(
        0, firstDifference - 3)...min(
        max(recordedLines.count, producedLines.count) - 1, firstDifference + 3)
    let recordedExcerpt = around.compactMap {
      recordedLines.indices.contains($0) ? recordedLines[$0] : nil
    }
    let producedExcerpt = around.compactMap {
      producedLines.indices.contains($0) ? producedLines[$0] : nil
    }
    Issue.record(
      """
      \(name).txt no longer matches what the preview paints, from line \(firstDifference + 1).
      recorded:
      \(recordedExcerpt.joined(separator: "\n"))
      now:
      \(producedExcerpt.joined(separator: "\n"))
      Re-record with SPACEBAR_UPDATE_SNAPSHOTS=1 if the change is the one you meant.
      """)
  }
}
