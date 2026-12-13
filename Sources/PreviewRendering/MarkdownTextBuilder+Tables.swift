import AppKit
import MarkdownParsing

extension MarkdownTextBuilder {
  // MARK: - Front matter

  /// Front matter as the table it is: one row per key, the key in the margin's colour.
  func appendFrontMatter(_ fields: [FrontMatterField]) {
    let keys = fields.map { field in
      attributed(
        [MarkdownInline(text: field.key)], font: style.tableHeaderFont,
        color: theme.secondaryText, paragraph: paragraph())
    }
    let values = fields.map { field in
      attributed(
        [MarkdownInline(text: field.value, isCode: false)], font: style.tableFont,
        color: theme.text, paragraph: paragraph())
    }
    let rows = zip(keys, values).map { [$0, $1] }
    let layout = TableLayout.measure(
      rows: rows, columnGap: style.tableColumnGap, availableWidth: availableWidth)
    let start = text.length
    for (index, row) in rows.enumerated() {
      appendTableRow(
        row, layout: layout,
        style: TableRowStyle(
          alignments: [.leading, .leading], indent: style.codePadding.left,
          font: style.tableFont, spacingBefore: index == 0 ? 10 : 0,
          spacingAfter: style.tableRowSpacing))
    }
    decorations.append(
      RenderedDecoration(
        kind: .frontMatter, range: NSRange(location: start, length: text.length - start),
        leadingInset: 0))
  }

  // MARK: - Tables

  func appendTable(_ table: MarkdownTable, indent: CGFloat) {
    let header = table.header.cells.map { cell in
      cellText(cell, font: style.tableHeaderFont, color: theme.text)
    }
    let rows = table.rows.map { row in
      row.cells.map { cell in cellText(cell, font: style.tableFont, color: theme.text) }
    }
    let layout = TableLayout.measure(
      rows: [header] + rows, columnGap: style.tableColumnGap,
      availableWidth: availableWidth - indent)
    let alignments = table.alignments

    let headerStart = text.length
    appendTableRow(
      header, layout: layout,
      style: TableRowStyle(
        alignments: alignments, indent: indent, font: style.tableHeaderFont,
        spacingBefore: 10, spacingAfter: 7))
    decorations.append(
      RenderedDecoration(
        kind: .tableHeaderRule,
        range: NSRange(location: headerStart, length: text.length - headerStart),
        leadingInset: indent))
    for row in rows {
      appendTableRow(
        row, layout: layout,
        style: TableRowStyle(
          alignments: alignments, indent: indent, font: style.tableFont, spacingBefore: 0,
          spacingAfter: style.tableRowSpacing))
    }
    // The space after a table belongs to no row, so the next block does not touch it.
    append(run: NSAttributedString(), paragraph: paragraph(indent: indent, spacingAfter: 6))
  }

  func cellText(_ inlines: [MarkdownInline], font: NSFont, color: NSColor) -> NSAttributedString {
    // A cell is one line by definition: a break inside it would break the columns.
    let singleLine = inlines.map { inline in
      MarkdownInline(
        text: inline.text.replacingOccurrences(of: "\n", with: " "),
        isEmphasized: inline.isEmphasized, isStrong: inline.isStrong,
        isStruckThrough: inline.isStruckThrough, isCode: inline.isCode, target: inline.target)
    }
    return attributed(singleLine, font: font, color: color, paragraph: paragraph())
  }

  func appendTableRow(_ cells: [NSAttributedString], layout: TableLayout, style row: TableRowStyle)
  {
    let cellWidths = cells.map { $0.size().width.rounded(.up) }
    let stops = layout.tabStops(
      for: cellWidths, alignments: row.alignments, indent: row.indent)
    let paragraph = paragraph(
      indent: row.indent, spacingBefore: row.spacingBefore, spacingAfter: row.spacingAfter,
      lineSpacing: 1, tabStops: stops)
    let line = NSMutableAttributedString()
    for (column, cell) in cells.enumerated() {
      // A tab before a cell moves the pen to the cell's own place in its column. The first
      // cell starts where the row starts, so it needs one only when its column has room to
      // spare and its alignment uses it.
      let stop = column < stops.count ? stops[column].location : row.indent
      if column > 0 || stop > row.indent { line.append(tab(font: row.font)) }
      line.append(cell)
    }
    // A paragraph is laid out with the style of its first character, so the row's style has to
    // cover the cells too: the stops belong to the whole line, not to the tabs alone.
    line.addAttribute(
      .paragraphStyle, value: paragraph, range: NSRange(location: 0, length: line.length))
    append(run: line, paragraph: paragraph)
  }

  func tab(font: NSFont) -> NSAttributedString {
    NSAttributedString(string: "\t", attributes: [.font: font])
  }
}

/// How one row of a table is set.
struct TableRowStyle {
  let alignments: [MarkdownTable.Alignment]
  let indent: CGFloat
  let font: NSFont
  let spacingBefore: CGFloat
  let spacingAfter: CGFloat
}
