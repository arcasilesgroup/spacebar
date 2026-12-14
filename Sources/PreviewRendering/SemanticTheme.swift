import AppKit
import SyntaxHighlighting

/// Answers a token's meaning with a system colour, so the preview follows light and dark,
/// Increase Contrast and the accessibility settings instead of a fixed palette.
///
/// Nothing here is a hex value a person chose once. Each role is bound to a system colour,
/// which macOS resolves differently in each appearance and under each contrast setting; that
/// is why the product has no dark theme to maintain and cannot drift away from the system's.
/// The set of roles is kept small because a preview is read at a glance: every extra colour is
/// one more thing the eye has to place.
public struct SemanticTheme: Sendable {
  public init() {}

  /// The colour a run of this kind is painted with. Dynamic: a view that holds it repaints
  /// itself when the system appearance changes.
  public func color(for kind: TokenKind) -> NSColor {
    Self.colorByKind[kind] ?? .labelColor
  }

  /// Which system colour each role is bound to. The table is the whole theme: there is no
  /// hex value here, so light, dark, Increase Contrast and the accessibility settings come
  /// from the system instead of from a palette this repository would have to maintain twice.
  private static let colorByKind: [TokenKind: NSColor] = [
    .keyword: .systemPink,
    .typeName: .systemPurple,
    .functionName: .systemBlue,
    .variable: .labelColor,
    .property: .systemTeal,
    .constant: .systemIndigo,
    .number: .systemOrange,
    .string: .systemRed,
    .comment: .secondaryLabelColor,
    .punctuation: .tertiaryLabelColor,
    .attribute: .systemBrown,
    .tag: .systemGreen,
  ]

  /// The colour that role has in one appearance, resolved. Used by the snapshot tests and by
  /// anything that has to know the value rather than follow the system.
  public func color(for kind: TokenKind, appearance: Appearance) -> NSColor {
    resolved(color(for: kind), for: appearance)
  }

  /// The colour prose is painted in, which is also the colour code's unnamed identifiers use.
  public var text: NSColor { .labelColor }

  /// The colour of a heading too deep to distinguish by size, and of an image's alternative
  /// text.
  public var secondaryText: NSColor { .secondaryLabelColor }

  /// The colour of the least important text: the truncation note, and a footnote's label.
  public var tertiaryText: NSColor { .tertiaryLabelColor }

  /// A link's text: shown as a link so it reads as one, never opened.
  public var link: NSColor { .linkColor }

  /// The marker of a task that is done.
  public var accent: NSColor { .controlAccentColor }

  /// The band behind a code block and behind front matter.
  public var blockFill: NSColor { .quaternarySystemFill }

  /// The rule under a table's header, and the line a thematic break draws.
  public var rule: NSColor { .separatorColor }

  /// The bar beside a quote.
  public var quoteBar: NSColor { .quaternaryLabelColor }

  /// The colour of a painted code preview's text, resolved for one appearance. A snapshot has
  /// to know the value; a live view wants the dynamic colour so it follows the system.
  public func text(for appearance: Appearance?) -> NSColor {
    resolved(text, for: appearance)
  }

  private func resolved(_ colour: NSColor, for appearance: Appearance?) -> NSColor {
    guard let appearance else { return colour }
    var resolved = colour
    appearance.nsAppearance.performAsCurrentDrawingAppearance {
      resolved = colour.usingColorSpace(.sRGB) ?? colour
    }
    return resolved
  }
}

/// Which of the two appearances a colour is asked for.
///
/// Not `NSAppearance.Name` itself: a test that has to name a name is a test that has to know
/// AppKit, and the two appearances the product promises to follow are exactly two.
public enum Appearance: String, Sendable, CaseIterable {
  case light
  case dark

  public var nsAppearance: NSAppearance {
    NSAppearance(named: self == .light ? .aqua : .darkAqua)
      ?? NSAppearance(named: .aqua)
      ?? NSAppearance.currentDrawing()
  }
}
