import AppKit
import PreviewCore
import SyntaxHighlighting

/// Draws a preview: the file's characters, coloured by meaning, in one monospaced font.
///
/// The whole of the drawing decision lives here so the Quick Look extension stays a thin
/// entry point and the tests can assert what a preview looks like without a window: a font
/// and a colour per token.
public struct HighlightedText: Sendable {
  /// The size the code is set at. Twelve points is Xcode's own default and the size the
  /// plan's brand mock-up measured; at eleven the punctuation starts closing up.
  public static let pointSize: CGFloat = 12

  private let theme: SemanticTheme
  private let highlighter: SourceHighlighter

  public init(
    theme: SemanticTheme = SemanticTheme(), highlighter: SourceHighlighter = SourceHighlighter()
  ) {
    self.theme = theme
    self.highlighter = highlighter
  }

  /// The preview's text, ready for an `NSTextView`.
  ///
  /// `appearance` is how a snapshot asks for the colours of one appearance rather than the
  /// dynamic ones: a live view passes nil and follows the system as it changes.
  public func attributedString(
    for preview: TextPreview, budget: ReadBudget, appearance: Appearance? = nil
  ) -> NSAttributedString {
    // Plan §2.6: past the colouring budget the text is shown monospaced rather than coloured.
    // That is the product's real ceiling on colouring work — a megabyte file is drawn, and the
    // grammar is not asked to walk a tree the size of a novel.
    let isColorable = budget.colorsText(ofByteCount: preview.text.utf8.count)
    let tokens =
      isColorable
      ? (preview.language.map { highlighter.tokens(in: preview.text, language: $0) } ?? [])
      : []
    let drawn = NSMutableAttributedString(
      string: preview.text, attributes: baseAttributes(for: appearance))
    // In the order `Token.normalized` chose, so a span that sits inside another one paints over
    // it: applying attributes is what makes an interpolation inside a string read as code.
    for token in tokens {
      drawn.addAttribute(
        .foregroundColor, value: colour(for: token.kind, appearance: appearance),
        range: token.nsRange)
    }
    return drawn
  }

  private func baseAttributes(for appearance: Appearance?) -> [NSAttributedString.Key: Any] {
    let paragraph = NSMutableParagraphStyle()
    paragraph.lineSpacing = 1
    return [
      .font: Self.font,
      .foregroundColor: theme.text(for: appearance),
      .paragraphStyle: paragraph,
    ]
  }

  /// The colour a role is painted with: the dynamic one for a live view, the resolved one when
  /// a snapshot asks for an appearance.
  private func colour(for kind: TokenKind, appearance: Appearance?) -> NSColor {
    guard let appearance else { return theme.color(for: kind) }
    return theme.color(for: kind, appearance: appearance)
  }

  /// The one font every preview is drawn in. Asked for rather than stored: a font is not
  /// `Sendable`, and AppKit keeps its own cache anyway.
  public static var font: NSFont {
    NSFont.monospacedSystemFont(ofSize: pointSize, weight: .regular)
  }
}

extension Token {
  /// The span as AppKit counts it, which is what a token already is.
  var nsRange: NSRange {
    NSRange(location: range.lowerBound, length: range.upperBound - range.lowerBound)
  }
}
