import AppKit
import MarkdownParsing
import Testing

@testable import PreviewRendering

@MainActor
@Suite("Table columns")
struct TableLayoutTests {
  private let font = NSFont.systemFont(ofSize: 12.5)

  private func cell(_ text: String) -> NSAttributedString {
    NSAttributedString(string: text, attributes: [.font: font])
  }

  @Test("A column is as wide as its widest cell")
  func columnsFitTheirWidestCell() {
    let layout = TableLayout.measure(
      rows: [[cell("a"), cell("b")], [cell("a much longer cell"), cell("b")]],
      columnGap: 20, availableWidth: 800)
    #expect(layout.columnWidths[0] > layout.columnWidths[1])
    #expect(layout.columnWidths[0] >= cell("a much longer cell").size().width)
  }

  @Test("Columns that do not fit are scaled to the panel rather than clipped")
  func wideTablesFitThePanel() {
    let rows = [[cell(String(repeating: "x", count: 80)), cell(String(repeating: "y", count: 80))]]
    let layout = TableLayout.measure(rows: rows, columnGap: 20, availableWidth: 400)
    let gaps = 20 * CGFloat(layout.columnWidths.count - 1)
    #expect(layout.columnWidths.reduce(0, +) + gaps <= 400)
    #expect(layout.columnWidths.allSatisfy { $0 >= TableLayout.minimumColumnWidth })
  }

  @Test("Tab stops rise left to right, which is what a tab needs to land")
  func stopsRise() {
    let layout = TableLayout.measure(
      rows: [[cell("a"), cell("b"), cell("c")]], columnGap: 20, availableWidth: 800)
    let widths = [cell("a").size().width, cell("b").size().width, cell("c").size().width]
    let stops = layout.tabStops(
      for: widths, alignments: [.leading, .center, .trailing], indent: 0)
    #expect(stops.count == 3)
    #expect(stops.map(\.location) == stops.map(\.location).sorted())
    #expect(stops.allSatisfy { $0.alignment == .left })
  }

  @Test("A column's alignment decides where its cell starts, never a shifting tab stop")
  func alignmentPlacesTheCell() {
    let layout = TableLayout.measure(
      rows: [[cell("ab")]], columnGap: 0, availableWidth: 800)
    let width = layout.columnWidths[0]
    let cellWidth = cell("ab").size().width
    let leading = layout.tabStops(for: [cellWidth], alignments: [.leading], indent: 0)
    let centre = layout.tabStops(for: [cellWidth], alignments: [.center], indent: 0)
    let trailing = layout.tabStops(for: [cellWidth], alignments: [.trailing], indent: 0)
    #expect(leading[0].location == 0)
    #expect(abs(centre[0].location - (width - cellWidth) / 2) < 0.5)
    #expect(abs(trailing[0].location - (width - cellWidth)) < 0.5)
  }

  @Test("A cell that fills its column cannot push its own stop behind the pen")
  func wideCellsStayInsideTheirColumn() {
    let widest = cell("a very wide cell indeed")
    let layout = TableLayout.measure(rows: [[widest]], columnGap: 0, availableWidth: 800)
    let stops = layout.tabStops(
      for: [widest.size().width], alignments: [.center], indent: 0)
    #expect(stops[0].location >= 0)
    #expect(stops[0].location + widest.size().width <= layout.columnWidths[0] + 1)
  }

  @Test("A column keeps air after its widest cell, so an alignment tab has room to move")
  func columnsKeepPadding() {
    let widest = cell("mmmm")
    let layout = TableLayout.measure(rows: [[widest]], columnGap: 0, availableWidth: 800)
    #expect(layout.columnWidths[0] >= widest.size().width + TableLayout.cellPadding)
  }

  @Test("An empty table still measures one column, so a renderer has a stop to use")
  func anEmptyTableStillMeasures() {
    let layout = TableLayout.measure(rows: [[]], columnGap: 20, availableWidth: 800)
    #expect(layout.columnWidths.count == 1)
  }
}
