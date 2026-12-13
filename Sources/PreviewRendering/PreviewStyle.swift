import AppKit

/// The typography of a preview, in one place.
///
/// Every size here is a multiple of the body size the system reports, so a person who raises
/// their text size in System Settings gets a larger preview without the product growing a
/// setting for it. The numbers are a scale, not a wish: a heading is legible as a heading at a
/// glance, and prose keeps a line short enough to read.
public struct PreviewStyle: Sendable {
  /// The size everything else is measured from. Zero follows the system's body size.
  public var baseFontSize: CGFloat
  public var contentInset: CGFloat = 26
  /// The measure a preview never exceeds: prose wider than this is tiring to read, so a wide
  /// panel is padded instead of being filled.
  public var maximumMeasure: CGFloat = 760

  public var lineSpacing: CGFloat = 2.5
  public var paragraphSpacing: CGFloat = 10
  /// Room around a heading, above it, so a section reads as a break.
  public var headingSpacingBefore: [CGFloat] = [22, 18, 15, 12, 10, 10]
  public var headingSpacingAfter: CGFloat = 6
  /// Heading sizes as a multiple of the body size, for levels 1 to 6.
  public var headingScales: [CGFloat] = [1.85, 1.5, 1.25, 1.1, 1, 0.94]

  public var listIndentPerLevel: CGFloat = 18
  public var listMarkerWidth: CGFloat = 20
  /// The gap between a marker and the words it introduces.
  public var listMarkerGap: CGFloat = 7
  public var listSpacing: CGFloat = 3

  public var codeFontSize: CGFloat = 11.5
  public var codePadding = NSEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
  public var codeLineSpacing: CGFloat = 2
  public var codeBlockRadius: CGFloat = 7

  public var quoteIndent: CGFloat = 16
  public var quoteBarWidth: CGFloat = 3

  public var tableFontSize: CGFloat = 12.5
  public var tableColumnGap: CGFloat = 22
  public var tableRowSpacing: CGFloat = 6

  public var mathFontSize: CGFloat = 15

  public static let standard = PreviewStyle(baseFontSize: 0)

  public init(baseFontSize: CGFloat = 0) {
    self.baseFontSize = baseFontSize
  }

  /// The body size the system asks for, or the size a preference overrides it with.
  public var bodySize: CGFloat {
    baseFontSize > 0 ? baseFontSize : NSFont.preferredFont(forTextStyle: .body).pointSize
  }

  public var bodyFont: NSFont {
    .systemFont(ofSize: bodySize)
  }

  public var secondaryFontSize: CGFloat {
    (bodySize * 0.92).rounded()
  }

  public var monospacedFont: NSFont {
    .monospacedSystemFont(ofSize: codeFontSize, weight: .regular)
  }

  public var tableFont: NSFont {
    .systemFont(ofSize: tableFontSize)
  }

  public var tableHeaderFont: NSFont {
    .systemFont(ofSize: tableFontSize, weight: .semibold)
  }

  /// A heading's font: the scale, and the weight that makes it read as one.
  public func headingFont(level: Int) -> NSFont {
    let index = min(max(level, 1), headingScales.count) - 1
    let size = (bodySize * headingScales[index]).rounded()
    return .systemFont(ofSize: size, weight: .semibold)
  }

  public func headingSpacing(before level: Int) -> CGFloat {
    let index = min(max(level, 1), headingSpacingBefore.count) - 1
    return headingSpacingBefore[index]
  }

  /// The inset that keeps the measure inside `width`, centred when the panel is wider than it.
  public func horizontalInset(forWidth width: CGFloat) -> CGFloat {
    contentInset + max(0, (width - 2 * contentInset - maximumMeasure) / 2)
  }
}
