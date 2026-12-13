import AppKit
import MarkdownParsing
import PreviewCore

/// What a previewed file is, as far as drawing it goes, read once.
///
/// Markdown arrives already parsed: the document does not depend on the panel's width or
/// appearance, so a preview that is resized or switches to dark mode is laid out again and
/// never parsed again.
public enum PreviewContent: Equatable, Sendable {
  case markdown(MarkdownDocument)
  case plainText(String)
}

/// Paints a file the one way this product paints anything: as text, in AppKit.
///
/// It is the single entry point the Quick Look extension calls, so the extension has no idea
/// what a heading is and a file has no second way of being drawn. Everything it does depends
/// on the width and the appearance it is given: a parsed Markdown document is laid out, and
/// everything else is monospaced text, which is what F2 replaces with a highlighter.
public struct PreviewRenderer: Sendable {
  /// The typography every preview of this renderer is drawn with.
  public let style: PreviewStyle
  private let theme: SemanticTheme
  private let markdown: MarkdownRenderer

  public init(style: PreviewStyle = .standard, theme: SemanticTheme = SemanticTheme()) {
    self.style = style
    self.theme = theme
    self.markdown = MarkdownRenderer(style: style, theme: theme)
  }

  /// The file laid out for a width and an appearance: its Markdown document when it is
  /// Markdown, monospaced characters otherwise.
  public func render(
    _ content: PreviewContent, availableWidth: CGFloat, isTruncated: Bool = false,
    budget: ReadBudget = .standard, appearance: NSAppearance = NSAppearance.currentDrawing()
  ) -> RenderedPreview {
    let body: RenderedPreview
    switch content {
    case .markdown(let document):
      body = markdown.render(document, availableWidth: availableWidth, appearance: appearance)
    case .plainText(let text):
      body = plainText(text)
    }
    guard isTruncated else { return body }
    return body.appendingParagraph(footer(budget: budget))
  }

  private func plainText(_ text: String) -> RenderedPreview {
    let paragraph = NSMutableParagraphStyle()
    paragraph.lineSpacing = style.codeLineSpacing
    return RenderedPreview(
      text: NSAttributedString(
        string: text.droppingTrailingNewlines,
        attributes: [
          .font: style.monospacedFont, .foregroundColor: theme.text, .paragraphStyle: paragraph,
        ]
      )
    )
  }

  /// Said in the preview itself: a file that stops mid-sentence otherwise reads as a broken
  /// file instead of a shortened one.
  private func footer(budget: ReadBudget) -> NSAttributedString {
    let paragraph = NSMutableParagraphStyle()
    paragraph.paragraphSpacingBefore = 14
    let limit = budget.maximumBytes.formatted(.byteCount(style: .file))
    return NSAttributedString(
      string: "Showing the first \(limit) of this file.",
      attributes: [
        .font: NSFont.systemFont(ofSize: style.secondaryFontSize),
        .foregroundColor: theme.tertiaryText,
        .paragraphStyle: paragraph,
      ]
    )
  }
}

extension RenderedPreview {
  /// The preview with one more paragraph after it, decorated ranges untouched.
  fileprivate func appendingParagraph(_ paragraph: NSAttributedString) -> RenderedPreview {
    let combined = NSMutableAttributedString(attributedString: text)
    combined.append(NSAttributedString(string: "\n"))
    combined.append(paragraph)
    return RenderedPreview(text: combined, decorations: decorations)
  }
}

extension String {
  fileprivate var droppingTrailingNewlines: String {
    var trimmed = self
    while trimmed.hasSuffix("\n") || trimmed.hasSuffix("\r") { trimmed.removeLast() }
    return trimmed
  }
}
