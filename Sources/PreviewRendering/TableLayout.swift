import AppKit
import MarkdownParsing

/// Where each column of a table starts, and where a cell has to end for its column to line up.
///
/// A table in a text view is a paragraph and a set of tab stops: every cell ends at a tab, and
/// the stop is placed at the column's own alignment point, so a right-aligned column is right
/// on every row without a view per cell. Columns are measured from the text they hold and then
/// scaled to fit the panel, because a preview has no horizontal scrollbar to hide a wide table
/// behind.
struct TableLayout: Equatable {
  /// Each column's content width in points, without the gap that follows it.
  let columnWidths: [CGFloat]
  let columnGap: CGFloat

  static let minimumColumnWidth: CGFloat = 28
  /// Room between the widest cell and the edge a right-aligned cell ends on, so a tab always
  /// has somewhere to go: a tab that lands exactly where the pen already is starts a new line.
  static let cellPadding: CGFloat = 8

  /// Measures every row and returns the columns the widest cell of each needs.
  static func measure(
    rows: [[NSAttributedString]], columnGap: CGFloat, availableWidth: CGFloat
  ) -> TableLayout {
    let columnCount = max(rows.map(\.count).max() ?? 0, 1)
    var widths = Array(repeating: CGFloat(0), count: columnCount)
    for row in rows {
      for (column, cell) in row.enumerated() where column < columnCount {
        widths[column] = max(widths[column], cell.size().width.rounded(.up))
      }
    }

    // Every column keeps a little air after its widest cell, so a right-aligned cell never
    // ends exactly on its own tab stop, and a column with no text still gets that padding.
    widths = widths.map { max($0 + cellPadding, minimumColumnWidth) }

    let gaps = columnGap * CGFloat(columnCount - 1)
    let roomForCells = max(availableWidth - gaps, 0)
    let measured = widths.reduce(0, +)
    if measured > roomForCells, measured > 0 {
      let floor = minimumColumnWidth * CGFloat(columnCount)
      let scale = max(roomForCells, floor) / measured
      widths = widths.map { max(($0 * scale).rounded(.down), minimumColumnWidth) }
    }
    return TableLayout(columnWidths: widths, columnGap: columnGap)
  }

  /// The tab stop each cell of a row starts at.
  ///
  /// Alignment is a computed offset rather than a centred or right tab stop: a tab stop only
  /// moves the pen to a position, and a right or centred stop bends the text *before* it, which
  /// stops working as soon as a cell is nearly as wide as its column. Making the offset from
  /// the cell's own width puts every cell at a left stop it can never miss, however wide the
  /// cell is.
  func tabStops(for cellWidths: [CGFloat], alignments: [MarkdownTable.Alignment], indent: CGFloat)
    -> [NSTextTab]
  {
    var stops: [NSTextTab] = []
    var columnStart = indent
    for (column, columnWidth) in columnWidths.enumerated() {
      let cellWidth = column < cellWidths.count ? min(cellWidths[column], columnWidth) : 0
      let freeSpace = max(columnWidth - cellWidth, 0)
      let alignment = column < alignments.count ? alignments[column] : .leading
      let offset: CGFloat
      switch alignment {
      case .leading: offset = 0
      case .center: offset = freeSpace / 2
      case .trailing: offset = freeSpace
      }
      stops.append(NSTextTab(textAlignment: .left, location: columnStart + offset))
      columnStart += columnWidth + columnGap
    }
    return stops
  }

  /// The width the whole table occupies, which is what a header rule spans.
  var width: CGFloat {
    columnWidths.reduce(0, +) + columnGap * CGFloat(max(columnWidths.count - 1, 0))
  }
}
