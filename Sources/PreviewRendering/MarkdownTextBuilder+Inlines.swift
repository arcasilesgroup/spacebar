import AppKit
import MarkdownParsing

extension MarkdownTextBuilder {
  // MARK: - Inline runs

  /// The runs of one block, styled: emphasis, strength, code, links and images.
  func attributed(
    _ inlines: [MarkdownInline], font: NSFont, color: NSColor, paragraph style: NSParagraphStyle
  ) -> NSAttributedString {
    let styled = NSMutableAttributedString()
    for inline in inlines {
      styled.append(runs(for: inline, font: font, color: color, paragraph: style))
    }
    return styled
  }

  func runs(
    for inline: MarkdownInline, font: NSFont, color: NSColor, paragraph: NSParagraphStyle
  ) -> NSAttributedString {
    var attributes: [NSAttributedString.Key: Any] = [
      .paragraphStyle: paragraph,
      .foregroundColor: inline.target == nil ? color : targetColor(for: inline),
    ]
    attributes[.font] = styledFont(for: inline, base: font)

    if inline.isCode {
      attributes[.backgroundColor] = theme.blockFill
    }
    if inline.isStruckThrough {
      attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
      attributes[.strikethroughColor] = theme.secondaryText
    }
    if case .link? = inline.target {
      // A link reads as a link and is never followed: a preview opens nothing.
      attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
      attributes[.underlineColor] = theme.link.withAlphaComponent(0.4)
    }
    return NSAttributedString(string: inline.text, attributes: attributes)
  }

  func styledFont(for inline: MarkdownInline, base: NSFont) -> NSFont {
    if inline.isCode {
      let size = (base.pointSize * 0.94).rounded()
      if inline.isStrong {
        return .monospacedSystemFont(ofSize: size, weight: .semibold)
      }
      return .monospacedSystemFont(ofSize: size, weight: .regular)
    }
    let needsBold = inline.isStrong
    let needsItalic = inline.isEmphasized
    guard needsBold || needsItalic else { return base }
    var traits: NSFontDescriptor.SymbolicTraits = []
    if needsBold { traits.insert(.bold) }
    if needsItalic { traits.insert(.italic) }
    let descriptor = base.fontDescriptor.withSymbolicTraits(traits)
    return NSFont(descriptor: descriptor, size: base.pointSize) ?? base
  }

  func targetColor(for inline: MarkdownInline) -> NSColor {
    switch inline.target {
    case .link: theme.link
    case .image: theme.secondaryText
    case nil: theme.text
    }
  }
}
