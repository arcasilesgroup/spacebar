import AppKit
import SyntaxHighlighting

/// Answers a token's meaning with a system colour, so the preview follows light and dark,
/// Increase Contrast and the accessibility settings instead of a fixed palette.
public struct SemanticTheme: Sendable {
  public init() {}

  /// The colour a run of this kind is painted with.
  public func color(for kind: TokenKind) -> NSColor {
    switch kind {
    case .keyword:
      .systemPurple
    case .type:
      .systemTeal
    case .functionName:
      .systemBlue
    case .variable:
      .labelColor
    case .string:
      .systemRed
    case .number:
      .systemOrange
    case .comment:
      .secondaryLabelColor
    case .punctuation:
      .tertiaryLabelColor
    }
  }
}
