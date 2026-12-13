import AppKit

extension MarkdownTextBuilder {

  // MARK: - Text plumbing

  /// Appends a run and closes its paragraph, so every block owns whole paragraphs.
  func append(run: NSAttributedString, paragraph: NSParagraphStyle) {
    text.append(run)
    text.append(
      NSAttributedString(
        string: "\n",
        attributes: [
          .font: style.bodyFont, .paragraphStyle: paragraph, .foregroundColor: NSColor.clear,
        ]
      )
    )
  }

  func paragraph(
    indent: CGFloat = 0, firstLineIndent: CGFloat? = nil, spacingBefore: CGFloat = 0,
    spacingAfter: CGFloat = 0, lineSpacing: CGFloat? = nil, tabStops: [NSTextTab] = [],
    alignment: NSTextAlignment = .natural, defaultTabInterval: CGFloat = 0
  ) -> NSParagraphStyle {
    let paragraph = NSMutableParagraphStyle()
    paragraph.headIndent = indent
    paragraph.firstLineHeadIndent = firstLineIndent ?? indent
    paragraph.paragraphSpacingBefore = spacingBefore
    paragraph.paragraphSpacing = spacingAfter
    paragraph.lineSpacing = lineSpacing ?? style.lineSpacing
    paragraph.tabStops = tabStops
    paragraph.defaultTabInterval = defaultTabInterval
    paragraph.alignment = alignment
    return paragraph
  }
}
