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
  /// A code or configuration file with the language that colours it: the highlighter is asked
  /// for its spans, and the theme answers with the colours of the appearance being drawn.
  case code(TextPreview)
  case plainText(String)
}

/// Paints a file the one way this product paints anything: as text, in AppKit.
///
/// It is the single entry point the Quick Look extension calls, so the extension has no idea
/// what a heading is and a file has no second way of being drawn. A Markdown document is laid
/// out for the width and the appearance it is given, because a table's columns and a band's
/// width are measured in points; a code file is coloured once for the content it belongs to,
/// because neither the width nor the appearance changes a character or an attribute of it.
public struct PreviewRenderer: Sendable {
  /// The typography every preview of this renderer is drawn with.
  public let style: PreviewStyle
  private let theme: SemanticTheme
  private let markdown: MarkdownRenderer
  private let highlighter = HighlightedText()
  /// The last code preview painted, kept for the content it belongs to: a panel is laid out
  /// again on every resize, and a file is coloured once.
  private let paintedCode = PaintedCode()

  public init(style: PreviewStyle = .standard, theme: SemanticTheme = SemanticTheme()) {
    self.style = style
    self.theme = theme
    self.markdown = MarkdownRenderer(style: style, theme: theme)
  }

  /// The file laid out for a width and an appearance: its Markdown document when it is
  /// Markdown, and the code's characters painted with their roles otherwise.
  public func render(
    _ content: PreviewContent, availableWidth: CGFloat, isTruncated: Bool = false,
    budget: ReadBudget = .standard, appearance: NSAppearance = NSAppearance.currentDrawing()
  ) -> RenderedPreview {
    let body: RenderedPreview
    switch content {
    case .markdown(let document):
      body = markdown.render(document, availableWidth: availableWidth, appearance: appearance)
    case .code(let preview):
      return paintedCodePreview(preview, isTruncated: isTruncated, budget: budget)
    case .plainText(let text):
      body = plainText(text)
    }
    guard isTruncated else { return body }
    return body.appendingParagraph(footer(budget: budget))
  }

  /// A code file as it was painted the first time this content was rendered: the string goes
  /// back to the text view for the new width or appearance untouched, because neither of them
  /// can change it.
  private func paintedCodePreview(
    _ preview: TextPreview, isTruncated: Bool, budget: ReadBudget
  ) -> RenderedPreview {
    paintedCode.reusing(preview, isTruncated: isTruncated, budget: budget) {
      let painted = code(preview, budget: budget)
      guard isTruncated else { return painted }
      return painted.appendingParagraph(footer(budget: budget))
    }
  }

  /// A code file, coloured by its language. The truncation note is the renderer's, so both
  /// kinds of preview say the same thing in the same place. The colours stay dynamic, so the
  /// text view resolves them against the appearance it draws in, Increase Contrast included.
  private func code(_ preview: TextPreview, budget: ReadBudget) -> RenderedPreview {
    let body = TextPreview(
      text: preview.text.droppingTrailingNewlines,
      isTruncated: false,
      language: preview.language,
      secretLayout: nil)
    return RenderedPreview(text: highlighter.attributedString(for: body, budget: budget))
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

/// What one code preview painted, kept for the content it belongs to.
///
/// For code, neither the width nor the appearance changes a character or an attribute: the
/// colours are dynamic, so the text view resolves them itself. A panel is laid out again on
/// every resize and on every change of appearance, so painting the file again would spend the
/// first-paint budget per frame instead.
private final class PaintedCode: @unchecked Sendable {
  /// What a painted string belongs to: the characters and the language, the budget that decides
  /// whether they are coloured and what the truncation note says, and whether one is shown.
  private struct Content: Equatable {
    let preview: TextPreview
    let budget: ReadBudget
    let isTruncated: Bool
  }

  // The lock is the whole of the concurrency story, the same one `GrammarLibrary` tells: a
  // preview may be asked for on more than one thread, and what it guards is immutable once
  // painted.
  private let lock = NSLock()
  private var content: Content?
  private var painted: RenderedPreview?

  /// The preview painted for this content, calling `paint` only when the content is not the one
  /// already painted.
  func reusing(
    _ preview: TextPreview, isTruncated: Bool, budget: ReadBudget,
    painting paint: () -> RenderedPreview
  ) -> RenderedPreview {
    let key = Content(preview: preview, budget: budget, isTruncated: isTruncated)
    lock.lock()
    defer { lock.unlock() }
    if key == content, let painted { return painted }
    let painted = paint()
    content = key
    self.painted = painted
    return painted
  }
}

extension String {
  var droppingTrailingNewlines: String {
    var trimmed = self
    while let last = trimmed.last, last.isNewline { trimmed.removeLast() }
    return trimmed
  }
}
