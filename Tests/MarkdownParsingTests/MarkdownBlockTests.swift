import MarkdownParsing
import Testing

@Suite("Markdown blocks")
struct MarkdownBlockTests {
  @Test("Code and formulas show their text exactly as written")
  func verbatimBlocksAreCodeAndMath() {
    let verbatim = BlockKind.allCases.filter(\.showsTextVerbatim)
    #expect(verbatim == [.codeBlock, .math])
  }

  @Test("Prose is still parsed for emphasis")
  func proseIsNotVerbatim() {
    for kind in [BlockKind.paragraph, .heading, .listItem, .table, .blockQuote] {
      #expect(!kind.showsTextVerbatim)
    }
  }

  @Test("A task item is a list item with a checkbox, and says so")
  func taskItemsReportThemselves() {
    let pending = MarkdownBlock.listItem(
      MarkdownListItem(depth: 0, marker: .task(isChecked: false), inlines: []))
    #expect(pending.kind == .taskItem)
    #expect(pending.kind != .listItem)
    #expect(
      MarkdownBlock.listItem(MarkdownListItem(depth: 0, marker: .bullet, inlines: [])).kind
        == .listItem)
  }

  @Test("A table counts the cells of its longest row")
  func tablesCountTheirLongestRow() {
    let table = MarkdownTable(
      alignments: [.leading, .leading, .leading],
      header: MarkdownTable.Row(cells: [[MarkdownInline(text: "a")]]),
      rows: [MarkdownTable.Row(cells: [[MarkdownInline(text: "1")], [MarkdownInline(text: "2")]])]
    )
    #expect(table.columnCount == 2)
  }

  @Test("An empty document has no blocks and no front matter")
  func anEmptyDocumentIsEmpty() {
    #expect(MarkdownDocument.empty.blocks.isEmpty)
    #expect(MarkdownDocument.empty.frontMatter.isEmpty)
  }

  @Test("A run's styling is compared by value, so equal runs merge and different ones do not")
  func runsMergeOnlyWhenTheyMatch() {
    let plain = [MarkdownInline(text: "a"), MarkdownInline(text: "b")]
    #expect(MarkdownInline.coalesced(plain) == [MarkdownInline(text: "ab")])
    let mixed = [MarkdownInline(text: "a"), MarkdownInline(text: "b", isStrong: true)]
    #expect(MarkdownInline.coalesced(mixed).count == 2)
  }

  @Test("Empty runs never reach a renderer")
  func emptyRunsAreDropped() {
    #expect(MarkdownInline.coalesced([MarkdownInline(text: "")]).isEmpty)
  }
}
