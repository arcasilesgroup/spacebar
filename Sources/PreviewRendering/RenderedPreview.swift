import AppKit

/// What a renderer hands the view: the text to draw, and the shapes to draw behind it.
///
/// A code block's band, a quote's bar, a table's header rule and a thematic break's line are
/// shapes rather than characters, so they are kept apart from the text: nothing a person can
/// select or copy contains the preview's furniture, and a shape cannot leak into a paste.
public struct RenderedPreview {
  public let text: NSAttributedString
  public let decorations: [RenderedDecoration]

  public init(text: NSAttributedString, decorations: [RenderedDecoration] = []) {
    self.text = text
    self.decorations = decorations
  }

}

/// What a shape behind the text is.
public enum DecorationKind: String, Sendable, CaseIterable {
  case codeBlock
  case frontMatter
  case quoteBar
  case tableHeaderRule
  case thematicBreak
}

/// A region of the text that is painted a shape behind.
public struct RenderedDecoration: Equatable, Sendable {
  public let kind: DecorationKind
  /// The characters the shape stands behind, in the rendered text.
  public let range: NSRange
  /// How far the shape starts from the text container's leading edge, in points: a band
  /// inside a quote starts further in than one at the document's edge.
  public let leadingInset: CGFloat

  public init(kind: DecorationKind, range: NSRange, leadingInset: CGFloat = 0) {
    self.kind = kind
    self.range = range
    self.leadingInset = leadingInset
  }
}
