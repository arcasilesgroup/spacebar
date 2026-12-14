import AppKit
import Foundation
import MarkdownParsing
import PreviewRendering
import Testing

/// The corpus and the recorded snapshots, found from this file's path so the test reads the
/// repository it lives in and not a copy of it.
enum TestRepository {
  static let root = URL(filePath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()

  static let fixtures = root.appending(path: "Tests/Fixtures/markdown")
  static let snapshots = root.appending(path: "Tests/PreviewRenderingTests/Snapshots")

  /// The brand's vector logos, as the bundle that ships them carries them.
  static func brandLogo(variant: SealLogoVariant) throws -> Data {
    try Data(contentsOf: brandFolder.appending(path: "\(variant.rawValue).pdf"))
  }

  static let brandFolder = root.appending(path: "Brand")

  /// The brand's artwork, read from `Brand/` as the extension's bundle carries it.
  @MainActor
  static func brandArtwork() throws -> SealArtwork {
    SealArtwork(
      pdfs: [
        .onLight: try brandLogo(variant: .onLight),
        .onDark: try brandLogo(variant: .onDark),
      ])
  }

  /// The signature a preview of this tree draws.
  @MainActor
  static func brandSignature() throws -> PreviewSignature {
    try #require(PreviewSignature(artwork: brandArtwork()))
  }

  /// Whether this tree carries the brand. A fork removes `Brand/` and its previews have no seal,
  /// so there is no artwork to check; a tree that has the folder must have every logo in it.
  static var hasBrand: Bool {
    FileManager.default.fileExists(atPath: brandFolder.path(percentEncoded: false))
  }

  static let noBrand: Comment = "Brand/ is absent: this tree is a fork without the brand's artwork"

  /// The corpus: the thirty real Markdown files at the top of the folder, in name order.
  static var fixtureNames: [String] {
    markdownFiles(in: fixtures).filter { $0 != "FIXTURES.md" }
  }

  /// The files written for this repository to reach syntax the corpus rarely uses, kept apart
  /// so they are snapshotted too but never counted as real files.
  static var extraNames: [String] {
    markdownFiles(in: fixtures.appending(path: "extras")).map { "extras/\($0)" }
  }

  static var allFixtureNames: [String] { fixtureNames + extraNames }

  private static func markdownFiles(in folder: URL) -> [String] {
    let files =
      (try? FileManager.default.contentsOfDirectory(
        at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
    return files.filter { $0.pathExtension == "md" }.map(\.lastPathComponent).sorted()
  }

  /// A fixture by its path under the corpus folder.
  static func fixture(named name: String) throws -> String {
    try String(contentsOf: fixtures.appending(path: name), encoding: .utf8)
  }
}

/// Writes a preview down in words a person can review in a diff.
///
/// Two halves, because two things can regress: what the parser made of the file, and what the
/// renderer drew from it. The model half is one line per block; the render half is one line per
/// paragraph of apperance facts plus the shapes drawn behind it. Long text is abbreviated —
/// the snapshot proves the shape of the page, and the words are the file's own.
enum SnapshotDump {
  static let snapshotWidth: CGFloat = 760

  static func describe(_ markdown: String, appearance: NSAppearance) -> String {
    let document = MarkdownParser().parse(markdown)
    let preview = MarkdownRenderer().render(
      document, availableWidth: snapshotWidth, appearance: appearance)
    var lines = ["## model"]
    lines += modelLines(of: document)
    lines += ["## render", "width \(Int(snapshotWidth)) · height follows the text"]
    lines += renderLines(of: preview, appearance: appearance)
    lines += ["## decorations"]
    lines += decorationLines(of: preview)
    return lines.joined(separator: "\n") + "\n"
  }

  // MARK: - The model

  private static func modelLines(of document: MarkdownDocument) -> [String] {
    var lines = document.frontMatter.map { field in
      "field \"\(field.key)\" = \(quoted(field.value))"
    }
    lines += document.blocks.flatMap { block -> [String] in
      switch block {
      case .heading(let level, let inlines):
        ["heading level=\(level) runs=\(inlines.count) \(quoted(inlinesText(inlines)))"]
      case .paragraph(let inlines):
        ["paragraph runs=\(inlines.count) \(quoted(inlinesText(inlines)))"]
      case .listItem(let item):
        ["listItem" + itemLines(item)]
      case .codeBlock(let code):
        [
          "codeBlock language=\(code.language ?? "none") lines=\(lineCount(of: code.code)) "
            + "chars=\(code.code.count) \(quoted(code.code))"
        ]
      case .blockQuote(let blocks):
        ["blockQuote blocks=\(blocks.count)"]
      case .table(let table):
        [
          "table rows=\(table.rows.count) columns=\(table.columnCount) "
            + "alignments=\(table.alignments.map(\.rawValue).joined(separator: ",")) "
            + "header=\(quoted(table.header.cells.map { inlinesText($0) }.joined(separator: "|")))"
        ]
      case .thematicBreak:
        ["thematicBreak"]
      case .math(let source):
        ["math chars=\(source.count) \(quoted(source))"]
      }
    }
    return lines.isEmpty ? ["(nothing)"] : lines
  }

  private static func itemLines(_ item: MarkdownListItem) -> String {
    let marker: String
    switch item.marker {
    case .bullet: marker = "bullet"
    case .ordered(let number): marker = "ordered:\(number)"
    case .task(let isChecked): marker = "task:\(isChecked ? "checked" : "unchecked")"
    case .continuation: marker = "continuation"
    }
    return " depth=\(item.depth) marker=\(marker) \(quoted(inlinesText(item.inlines)))"
  }

  private static func inlinesText(_ inlines: [MarkdownInline]) -> String {
    inlines.map(\.text).joined()
  }

  private static func lineCount(of code: String) -> Int {
    code.isEmpty ? 0 : code.split(separator: "\n", omittingEmptySubsequences: false).count
  }

  // MARK: - The rendering

  private static func renderLines(of preview: RenderedPreview, appearance: NSAppearance) -> [String]
  {
    let text = preview.text
    var lines: [String] = []
    var paragraphStart = 0
    let units = Array(text.string.utf16)
    for index in 0...units.count
    where index == units.count || units[index] == UInt16(UInt8(ascii: "\n")) {
      let range = NSRange(location: paragraphStart, length: index - paragraphStart)
      let isLastEmpty = index == units.count && range.length == 0
      if !isLastEmpty {
        lines += paragraphLines(of: text, range: range, appearance: appearance)
      }
      paragraphStart = index + 1
    }
    return lines.isEmpty ? ["(nothing)"] : lines
  }

  private static func paragraphLines(
    of text: NSAttributedString, range: NSRange, appearance: NSAppearance
  ) -> [String] {
    let style =
      text.attribute(.paragraphStyle, at: range.location, effectiveRange: nil)
      as? NSParagraphStyle
    let summary = [
      "indent=\(points(style?.headIndent ?? 0))",
      "first=\(points(style?.firstLineHeadIndent ?? 0))",
      "before=\(points(style?.paragraphSpacingBefore ?? 0))",
      "after=\(points(style?.paragraphSpacing ?? 0))",
      "line=\(points(style?.lineSpacing ?? 0))",
      "tabs=\(style?.tabStops.count ?? 0)",
      "align=\(alignmentName(style?.alignment ?? .natural))",
      "\(range.length)ch",
    ].joined(separator: " ")
    var lines = ["[\(summary)] \(quoted(text.attributedSubstring(from: range).string))"]

    var buckets: [(description: String, count: Int)] = []
    text.enumerateAttributes(in: range) { attributes, attributeRange, _ in
      let described = runDescription(attributes, appearance: appearance)
      if let last = buckets.indices.last, buckets[last].description == described {
        buckets[last].count += attributeRange.length
      } else {
        buckets.append((described, attributeRange.length))
      }
    }
    for bucket in buckets {
      lines.append("  \(bucket.description) · \(bucket.count)ch")
    }
    return lines
  }

  private static func runDescription(
    _ attributes: [NSAttributedString.Key: Any], appearance: NSAppearance
  ) -> String {
    var parts: [String] = []
    if let font = attributes[.font] as? NSFont { parts.append(fontName(font)) }
    if let color = attributes[.foregroundColor] as? NSColor {
      parts.append(ColorNaming.name(of: color, in: appearance))
    }
    if let background = attributes[.backgroundColor] as? NSColor {
      parts.append("on:" + ColorNaming.name(of: background, in: appearance))
    }
    if let attachment = attributes[.attachment] as? NSTextAttachment {
      let size = attachment.bounds.size
      parts.append("attachment:\(Int(size.width))x\(Int(size.height))")
    }
    if (attributes[.strikethroughStyle] as? Int ?? 0) != 0 { parts.append("struck") }
    if (attributes[.underlineStyle] as? Int ?? 0) != 0 { parts.append("underlined") }
    return parts.joined(separator: " ")
  }

  private static func decorationLines(of preview: RenderedPreview) -> [String] {
    preview.decorations.map { decoration in
      let end = decoration.range.location + decoration.range.length
      return "\(decoration.kind.rawValue) \(decoration.range.location)..<\(end) "
        + "inset=\(points(decoration.leadingInset))"
    }
  }

  // MARK: - Words

  private static func fontName(_ font: NSFont) -> String {
    let traits = font.fontDescriptor.symbolicTraits
    var parts = [traits.contains(.monoSpace) ? "mono" : "system"]
    if traits.contains(.bold) { parts.append("bold") }
    if traits.contains(.italic) { parts.append("italic") }
    return parts.joined(separator: "+") + " \(points(font.pointSize))"
  }

  static func alignmentName(_ alignment: NSTextAlignment) -> String {
    switch alignment {
    case .left: "left"
    case .right: "right"
    case .center: "center"
    case .justified: "justified"
    default: "natural"
    }
  }

  /// A number a diff can read: whole points, and one decimal only when there is one.
  static func points(_ value: CGFloat) -> String {
    let rounded = (value * 10).rounded() / 10
    return rounded == rounded.rounded() ? String(Int(rounded)) : String(format: "%.1f", rounded)
  }

  private static let quoteLimit = 88

  /// Text as one line, abbreviated past a limit: a snapshot proves the page's shape, and the
  /// words belong to the file.
  static func quoted(_ text: String) -> String {
    let oneLine =
      text
      .replacingOccurrences(of: "\n", with: "⏎")
      .replacingOccurrences(of: "\t", with: "⇥")
    guard oneLine.count > quoteLimit else { return "\"\(oneLine)\"" }
    return "\"" + String(oneLine.prefix(quoteLimit)) + "…\""
  }
}

/// The name of a colour as the product means it, so a snapshot says `label` and not
/// `0.0 0.0 0.0 1.0` and a reader can tell whether a change was intended.
enum ColorNaming {
  private static let known: [(name: String, color: NSColor)] = [
    ("label", .labelColor),
    ("secondaryLabel", .secondaryLabelColor),
    ("tertiaryLabel", .tertiaryLabelColor),
    ("quaternaryLabel", .quaternaryLabelColor),
    ("link", .linkColor),
    ("accent", .controlAccentColor),
    ("separator", .separatorColor),
    ("fill", .quaternarySystemFill),
    ("background", .textBackgroundColor),
    ("clear", .clear),
  ]

  static func name(of color: NSColor, in appearance: NSAppearance) -> String {
    let resolved = resolve(color, in: appearance)
    for candidate in known
    where componentsMatch(resolved, resolve(candidate.color, in: appearance)) {
      return candidate.name
    }
    return hex(resolved)
  }

  private static func resolve(_ color: NSColor, in appearance: NSAppearance) -> NSColor {
    var resolved = color
    appearance.performAsCurrentDrawingAppearance {
      resolved = color.usingColorSpace(.sRGB) ?? color
    }
    return resolved
  }

  private static func componentsMatch(_ first: NSColor, _ second: NSColor) -> Bool {
    let tolerance: CGFloat = 0.004
    return abs(first.redComponent - second.redComponent) < tolerance
      && abs(first.greenComponent - second.greenComponent) < tolerance
      && abs(first.blueComponent - second.blueComponent) < tolerance
      && abs(first.alphaComponent - second.alphaComponent) < tolerance
  }

  private static func hex(_ color: NSColor) -> String {
    let red = Int((color.redComponent * 255).rounded())
    let green = Int((color.greenComponent * 255).rounded())
    let blue = Int((color.blueComponent * 255).rounded())
    let alpha = Int((color.alphaComponent * 255).rounded())
    if alpha == 255 { return String(format: "#%02x%02x%02x", red, green, blue) }
    return String(format: "#%02x%02x%02x%02x", red, green, blue, alpha)
  }
}
