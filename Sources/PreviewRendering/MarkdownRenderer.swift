import AppKit
import MarkdownParsing

/// Paints a Markdown document as attributed text, the way AppKit draws text and nothing else.
///
/// The renderer knows no HTML and no scripting: every block the parser produces has one way of
/// being drawn here, and a file has no way to ask for another.
public struct MarkdownRenderer: Sendable {
  let style: PreviewStyle
  let theme: SemanticTheme

  public init(style: PreviewStyle = .standard, theme: SemanticTheme = SemanticTheme()) {
    self.style = style
    self.theme = theme
  }

  /// The document as text, given the width the text has to fit in and the appearance it will
  /// be read in.
  ///
  /// The appearance is needed for the one thing AppKit cannot keep dynamic: a formula is drawn
  /// into an image, and an image keeps the colour it was drawn with.
  public func render(
    _ document: MarkdownDocument, availableWidth: CGFloat,
    appearance: NSAppearance = NSAppearance.currentDrawing()
  ) -> RenderedPreview {
    MarkdownTextBuilder(
      style: style, theme: theme, availableWidth: availableWidth, appearance: appearance
    ).build(document)
  }
}

/// Builds the attributed text one block at a time, remembering where the shapes go.
final class MarkdownTextBuilder {
  let style: PreviewStyle
  let theme: SemanticTheme
  let availableWidth: CGFloat
  let appearance: NSAppearance
  let text = NSMutableAttributedString()
  var decorations: [RenderedDecoration] = []

  init(
    style: PreviewStyle, theme: SemanticTheme, availableWidth: CGFloat,
    appearance: NSAppearance
  ) {
    self.style = style
    self.theme = theme
    self.appearance = appearance
    // A width of zero is a panel that has not been laid out yet; the renderer still has to
    // answer, and a measure of 600 points is what Quick Look's own previews use.
    self.availableWidth = availableWidth > 120 ? availableWidth : 600
  }

  func build(_ document: MarkdownDocument) -> RenderedPreview {
    if !document.frontMatter.isEmpty { appendFrontMatter(document.frontMatter) }
    append(blocks: document.blocks, indent: 0)
    return RenderedPreview(text: text, decorations: decorations)
  }

  // MARK: - Blocks

  func append(blocks: [MarkdownBlock], indent: CGFloat) {
    for block in blocks { append(block, indent: indent) }
  }

  func append(_ block: MarkdownBlock, indent: CGFloat) {
    switch block {
    case .heading(let level, let inlines):
      appendHeading(level: level, inlines: inlines, indent: indent)
    case .paragraph(let inlines):
      appendParagraph(inlines, indent: indent)
    case .listItem(let item):
      appendListItem(item, indent: indent)
    case .codeBlock(let code):
      appendCodeBlock(code, indent: indent)
    case .blockQuote(let blocks):
      appendBlockQuote(blocks, indent: indent)
    case .table(let table):
      appendTable(table, indent: indent)
    case .thematicBreak:
      appendThematicBreak(indent: indent)
    case .math(let source):
      appendMath(source, indent: indent)
    }
  }

  func appendHeading(level: Int, inlines: [MarkdownInline], indent: CGFloat) {
    let paragraph = paragraph(
      indent: indent,
      spacingBefore: style.headingSpacing(before: level),
      spacingAfter: style.headingSpacingAfter
    )
    let color = level >= 5 ? theme.secondaryText : theme.text
    append(
      run: attributed(
        inlines, font: style.headingFont(level: level), color: color, paragraph: paragraph),
      paragraph: paragraph
    )
  }

  func appendParagraph(_ inlines: [MarkdownInline], indent: CGFloat) {
    let paragraph = paragraph(indent: indent, spacingAfter: style.paragraphSpacing)
    append(
      run: attributed(inlines, font: style.bodyFont, color: theme.text, paragraph: paragraph),
      paragraph: paragraph
    )
  }

  /// One list item: its marker in its own column, and its text hanging from there.
  func appendListItem(_ item: MarkdownListItem, indent: CGFloat) {
    let depthIndent = indent + CGFloat(item.depth) * style.listIndentPerLevel
    let textIndent = depthIndent + style.listMarkerWidth
    if item.marker == .continuation {
      let paragraph = paragraph(indent: textIndent, spacingAfter: style.listSpacing)
      append(
        run: attributed(
          item.inlines, font: style.bodyFont, color: theme.text, paragraph: paragraph),
        paragraph: paragraph)
      return
    }
    let paragraph = paragraph(
      indent: textIndent,
      firstLineIndent: depthIndent,
      spacingAfter: style.listSpacing,
      // Two stops: the first right-aligns the marker a breath before the text's edge, so a
      // two-digit number and a bullet leave the same gap; the second puts the words back at
      // the text's edge, which is where a wrapped line continues.
      tabStops: [
        NSTextTab(textAlignment: .right, location: textIndent - style.listMarkerGap),
        NSTextTab(textAlignment: .left, location: textIndent),
      ]
    )
    let marker = markerText(for: item)
    // A bullet is a dot in the type face and reads as one at body size only if it is a little
    // larger; a number or a checkbox is text and follows the body exactly.
    let markerFont: NSFont
    if case .bullet = item.marker {
      markerFont = .systemFont(ofSize: (style.bodySize * 1.3).rounded(), weight: .regular)
    } else {
      markerFont = style.bodyFont
    }
    let marked = NSMutableAttributedString(
      string: marker + "\t\t",
      attributes: [
        .font: markerFont,
        .foregroundColor: markerColor(for: item),
        .paragraphStyle: paragraph,
      ]
    )
    marked.append(
      attributed(item.inlines, font: style.bodyFont, color: theme.text, paragraph: paragraph))
    append(run: marked, paragraph: paragraph)
  }

  func markerText(for item: MarkdownListItem) -> String {
    switch item.marker {
    case .bullet: "•"
    case .ordered(let number): "\(number)."
    case .task(let isChecked): isChecked ? "☑" : "☐"
    case .continuation: ""
    }
  }

  func markerColor(for item: MarkdownListItem) -> NSColor {
    if case .task(true) = item.marker { return theme.accent }
    return theme.secondaryText
  }

  func appendCodeBlock(_ block: MarkdownCodeBlock, indent: CGFloat) {
    if let label = Self.label(for: block.language) {
      appendCaption(label, indent: indent)
    }
    // A newline ends a paragraph in AppKit, so every line of code is a paragraph of its own
    // and carries the spacing of its place: tight inside the block, open after it.
    let lines = block.code.droppingTrailingNewlines
      .components(separatedBy: "\n")
    let start = text.length
    for (index, line) in lines.enumerated() {
      let isLast = index == lines.count - 1
      let lineParagraph = paragraph(
        indent: indent + style.codePadding.left,
        spacingBefore: index == 0 ? 10 : 0,
        spacingAfter: isLast ? 12 : style.codeLineSpacing,
        lineSpacing: 0,
        defaultTabInterval: 4 * style.monospacedFont.maximumAdvancement.width
      )
      text.append(
        NSAttributedString(
          string: line,
          attributes: [
            .font: style.monospacedFont, .foregroundColor: theme.text,
            .paragraphStyle: lineParagraph,
          ]
        )
      )
      text.append(NSAttributedString(string: "\n", attributes: [.paragraphStyle: lineParagraph]))
    }
    decorations.append(
      RenderedDecoration(
        kind: .codeBlock, range: NSRange(location: start, length: text.length - start),
        leadingInset: indent))
  }

  func appendBlockQuote(_ blocks: [MarkdownBlock], indent: CGFloat) {
    let start = text.length
    append(blocks: blocks, indent: indent + style.quoteIndent)
    guard text.length > start else { return }
    decorations.append(
      RenderedDecoration(
        kind: .quoteBar, range: NSRange(location: start, length: text.length - start),
        leadingInset: indent + 3))
  }

  func appendThematicBreak(indent: CGFloat) {
    let paragraph = paragraph(indent: indent, spacingBefore: 12, spacingAfter: 14)
    let start = text.length
    // A rule is a shape, not a row of dashes: the paragraph only holds the space the shape
    // needs, so a selection never copies a line of punctuation.
    text.append(
      NSAttributedString(
        string: " ",
        attributes: [
          .font: NSFont.systemFont(ofSize: 6), .foregroundColor: NSColor.clear,
          .paragraphStyle: paragraph,
        ]
      )
    )
    append(run: NSAttributedString(), paragraph: paragraph)
    decorations.append(
      RenderedDecoration(
        kind: .thematicBreak, range: NSRange(location: start, length: text.length - start),
        leadingInset: indent))
  }

  func appendMath(_ source: String, indent: CGFloat) {
    // An image keeps the colour it was drawn with, so the colour is resolved for the
    // appearance the preview is being drawn in rather than left dynamic.
    var formulaColor = NSColor.labelColor
    appearance.performAsCurrentDrawingAppearance {
      formulaColor = NSColor(cgColor: theme.text.cgColor) ?? .labelColor
    }
    guard
      let image = MathTypesetter.image(
        for: source, fontSize: style.mathFontSize, color: formulaColor)
    else {
      // No fonts, or LaTeX the typesetter refuses: the source is shown as the code it is,
      // labelled, so a formula still says what it meant instead of vanishing.
      appendCodeBlock(MarkdownCodeBlock(language: "math", code: source), indent: indent)
      return
    }
    let scale = min(1, (availableWidth - indent) / max(image.size.width, 1))
    let attachment = NSTextAttachment()
    attachment.image = image
    attachment.bounds = CGRect(
      x: 0, y: 0, width: image.size.width * scale, height: image.size.height * scale)
    let paragraph = paragraph(
      indent: indent, spacingBefore: 10, spacingAfter: 14, alignment: .center)
    let formula = NSMutableAttributedString(attachment: attachment)
    formula.append(NSAttributedString(string: "\n"))
    formula.addAttribute(
      .paragraphStyle, value: paragraph, range: NSRange(location: 0, length: formula.length))
    text.append(formula)
  }

  func appendCaption(_ caption: String, indent: CGFloat) {
    let paragraph = paragraph(indent: indent, spacingBefore: 10, spacingAfter: 3)
    text.append(
      NSAttributedString(
        string: caption,
        attributes: [
          .font: NSFont.systemFont(ofSize: 10.5, weight: .semibold),
          .foregroundColor: theme.tertiaryText,
          .paragraphStyle: paragraph,
          .kern: 0.6,
        ]
      )
    )
    append(run: NSAttributedString(), paragraph: paragraph)
  }

  /// The words that name a block whose source is not drawn as a picture.
  static func label(for language: String?) -> String? {
    switch language {
    case "mermaid": "MERMAID DIAGRAM · SOURCE"
    case "html": "HTML · SHOWN AS SOURCE, NOT RENDERED"
    case "math", "latex", "tex", "katex": "FORMULA · SOURCE"
    default: nil
    }
  }
}

extension String {
  fileprivate var droppingTrailingNewlines: String {
    var trimmed = self
    while trimmed.hasSuffix("\n") || trimmed.hasSuffix("\r") { trimmed.removeLast() }
    return trimmed
  }
}
