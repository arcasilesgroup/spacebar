import AppKit
import MarkdownParsing
import PreviewRendering
import Testing

@MainActor
@Suite("Markdown rendering")
struct MarkdownRendererTests {
  private static var appearance: NSAppearance {
    NSAppearance(named: .aqua) ?? NSAppearance.currentDrawing()
  }
  private let renderer = MarkdownRenderer()

  private func render(_ markdown: String, width: CGFloat = 700) -> RenderedPreview {
    renderer.render(
      MarkdownParser().parse(markdown), availableWidth: width, appearance: Self.appearance)
  }

  @Test("A heading is larger than the body and each level steps down")
  func headingsStepDown() throws {
    let sizes = try [1, 2, 3, 4, 5, 6].map { level -> CGFloat in
      let preview = render(String(repeating: "#", count: level) + " Title\n")
      return try #require(preview.text.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)
        .pointSize
    }
    #expect(sizes == sizes.sorted(by: >))
    #expect(sizes.first! > PreviewStyle.standard.bodySize)
    #expect(Set(sizes).count >= 5)
  }

  @Test("A heading, a paragraph and a list are set at different indents")
  func blocksAreIndentedByTheirRole() {
    let paragraph = render("Text\n")
    let list = render("- item\n")
    let quoted = render("> quoted\n")
    func indent(_ preview: RenderedPreview) -> CGFloat {
      (preview.text.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)?
        .headIndent ?? 0
    }
    #expect(indent(paragraph) == 0)
    #expect(indent(list) > 0)
    #expect(indent(quoted) > indent(paragraph))
  }

  @Test("A code block is monospaced, banded, and bands only itself")
  func codeBlocksAreBanded() throws {
    let preview = render("Before\n\n```swift\nlet x = 1\n```\n\nAfter\n")
    let codeBlocks = preview.decorations.filter { $0.kind == .codeBlock }
    #expect(codeBlocks.count == 1)
    let band = try #require(codeBlocks.first)
    let banded = preview.text.attributedSubstring(from: band.range).string
    #expect(banded.contains("let x = 1"))
    #expect(!banded.contains("Before"))

    let font = try #require(
      preview.text.attribute(.font, at: band.range.location, effectiveRange: nil) as? NSFont)
    #expect(font.fontDescriptor.symbolicTraits.contains(.monoSpace))
  }

  @Test("Every line of a code block is a paragraph of its own, tightly set")
  func codeLinesAreTight() {
    let preview = render("```\nlet a = 1\nlet b = 2\nlet c = 3\n```\n")
    var spacings: [CGFloat] = []
    preview.text.enumerateAttribute(
      .paragraphStyle, in: NSRange(location: 0, length: preview.text.length)
    ) { value, _, _ in
      guard let style = value as? NSParagraphStyle else { return }
      if !spacings.contains(style.paragraphSpacing) { spacings.append(style.paragraphSpacing) }
    }
    #expect(spacings.count == 2, "three code lines and their trailing newline: \(spacings)")
    #expect(spacings.min()! < spacings.max()!)
  }

  @Test("A code block in a file with Windows line endings shows exactly the lines of its LF twin")
  func crlfCodeBlocksMatchTheirLFTwin() {
    let lineFeedFile = "```swift\nlet a = 1\nlet b = 2\n```\n"
    let crlfFile = lineFeedFile.replacingOccurrences(of: "\n", with: "\r\n")
    #expect(render(crlfFile).text.string == render(lineFeedFile).text.string)
  }

  @Test("Plain text with Windows line endings ends on its last line, not an empty one")
  func crlfPlainTextDropsItsTrailingLineEnding() {
    let preview = PreviewRenderer().render(
      .plainText("let x = 1\r\nprint(x)\r\n\r\n"), availableWidth: 700,
      appearance: Self.appearance)
    #expect(preview.text.string == "let x = 1\r\nprint(x)")
  }

  @Test("A quote draws a bar and indents its words")
  func quotesDrawABar() throws {
    let preview = render("> one\n>\n> two\n")
    let bar = try #require(preview.decorations.first { $0.kind == .quoteBar })
    #expect(bar.range.length > 0)
    #expect(bar.leadingInset > 0)
  }

  @Test("A table gets one tab stop per column and a header rule")
  func tablesGetTabStops() throws {
    let preview = render("| a | b | c |\n|---|---|---|\n| 1 | 2 | 3 |\n")
    let rule = try #require(preview.decorations.first { $0.kind == .tableHeaderRule })
    let style = try #require(
      preview.text.attribute(.paragraphStyle, at: rule.range.location, effectiveRange: nil)
        as? NSParagraphStyle)
    #expect(style.tabStops.count == 3)
    #expect(style.tabStops.map(\.location) == style.tabStops.map(\.location).sorted())

    let row = preview.text.attributedSubstring(from: rule.range).string
    #expect(row.contains("\t"))
    #expect(row.contains("a") && row.contains("b") && row.contains("c"))
  }

  @Test("Front matter is drawn as a key-and-value table inside a band")
  func frontMatterIsATable() throws {
    let preview = render("---\ntitle: A title\ndraft: false\n---\n\nBody\n")
    let band = try #require(preview.decorations.first { $0.kind == .frontMatter })
    let text = preview.text.attributedSubstring(from: band.range).string
    #expect(text.contains("title"))
    #expect(text.contains("A title"))
    #expect(text.contains("draft"))
  }

  @Test("A thematic break draws a line and no characters a person can copy")
  func thematicBreaksDrawShapes() throws {
    let preview = render("Before\n\n---\n\nAfter\n")
    let rule = try #require(preview.decorations.first { $0.kind == .thematicBreak })
    let drawn = preview.text.attributedSubstring(from: rule.range).string
    #expect(!drawn.contains("---"))
  }

  @Test("A mermaid block is labelled and shown as source")
  func mermaidIsLabelled() {
    let preview = render("```mermaid\ngraph TD; A-->B\n```\n")
    #expect(preview.text.string.lowercased().contains("mermaid"))
    #expect(preview.text.string.contains("graph TD; A-->B"))
  }

  @Test("Raw HTML is drawn as the source it is, and says so")
  func htmlSaysItIsNotRendered() {
    let preview = render("<div>\n  <p>text</p>\n</div>\n")
    #expect(preview.text.string.lowercased().contains("not rendered"))
    #expect(preview.text.string.contains("<p>text</p>"))
  }

  @Test("A formula becomes a picture when its fonts are there, and its source when they are not")
  func formulasBecomePicturesOrSource() {
    let preview = render("$$\ne^{i\\pi}+1=0\n$$\n")
    if MathTypesetter.areFontsAvailable {
      let hasAttachment =
        preview.text.length > 0
        && preview.text.attribute(.attachment, at: 0, effectiveRange: nil) is NSTextAttachment
      #expect(hasAttachment)
    } else {
      #expect(preview.text.string.contains("e^{i\\pi}+1=0"))
    }
  }

  @Test("LaTeX the typesetter refuses is shown as its source rather than dropped")
  func refusedLaTeXFallsBackToSource() {
    let preview = render("$$\n\\unknowncommand{x}\n$$\n")
    #expect(preview.text.string.contains("unknowncommand"))
  }

  @Test("A formula nested past the typesetter's budget is shown as its labelled source")
  func deepFormulasFallBackToSource() {
    let formula =
      String(repeating: "\\frac{", count: 200) + "x" + String(repeating: "}", count: 200)
    #expect(!MathTypesetter.isWithinTypesettingBudget(formula))
    let preview = render("```math\n" + formula + "\n```\n")
    #expect(preview.text.string.contains("FORMULA · SOURCE"))
    #expect(preview.text.string.contains(formula))
    var pictures = 0
    preview.text.enumerateAttribute(
      .attachment, in: NSRange(location: 0, length: preview.text.length)
    ) { attachment, _, _ in
      if attachment != nil { pictures += 1 }
    }
    #expect(pictures == 0)
  }

  @Test("Plain text is monospaced and keeps every character")
  func plainTextIsMonospaced() throws {
    let preview = PreviewRenderer().render(
      .plainText("let x = 1\nprint(x)\n"), availableWidth: 700, appearance: Self.appearance)
    let font = try #require(preview.text.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)
    #expect(font.fontDescriptor.symbolicTraits.contains(.monoSpace))
    #expect(preview.text.string == "let x = 1\nprint(x)")
  }

  @Test("A truncated file says so, in the preview itself")
  func truncationIsStated() {
    let preview = PreviewRenderer().render(
      .plainText("text\n"), availableWidth: 700, isTruncated: true, appearance: Self.appearance)
    #expect(preview.text.string.contains("Showing the first"))
  }

  @Test("A narrow panel still renders, and a zero width does not divide by nothing")
  func narrowAndUnmeasuredPanelsRender() {
    for width in [CGFloat(0), 80, 320] {
      let preview = render(
        "| a long header | another column |\n|---|---|\n| 1 | 2 |\n", width: width)
      #expect(preview.text.length > 0)
    }
  }

  @Test("A link is painted as a link and is never a run a click can act on")
  func linksAreText() {
    let preview = render("[the guide](https://example.test/guide)\n")
    let attributes = preview.text.attributes(at: 0, effectiveRange: nil)
    #expect(attributes[.link] == nil)
    #expect((attributes[.underlineStyle] as? Int ?? 0) != 0)
  }
}
