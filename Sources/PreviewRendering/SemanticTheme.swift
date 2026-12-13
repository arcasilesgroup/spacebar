import AppKit
import SyntaxHighlighting

/// Answers a token's meaning, or a part of a document's structure, with a system colour, so
/// the preview follows light and dark, Increase Contrast and the accessibility settings
/// instead of a fixed palette.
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

  public var text: NSColor { .labelColor }
  public var secondaryText: NSColor { .secondaryLabelColor }
  public var tertiaryText: NSColor { .tertiaryLabelColor }

  /// A link's text: shown as a link so it reads as one, never opened.
  public var link: NSColor { .linkColor }
  /// What a formula or a diagram's label is painted with.
  public var accent: NSColor { .controlAccentColor }

  /// The band behind a code block and behind front matter.
  public var blockFill: NSColor { .quaternarySystemFill }
  /// The rule under a table's header, and the line a thematic break draws.
  public var rule: NSColor { .separatorColor }
  /// The bar beside a quote.
  public var quoteBar: NSColor { .quaternaryLabelColor }
}
