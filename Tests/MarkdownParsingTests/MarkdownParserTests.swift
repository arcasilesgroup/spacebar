import MarkdownParsing
import PreviewCore
import Testing

@Suite("Markdown parsing")
struct MarkdownParserTests {
  private let parser = MarkdownParser()

  @Test("A heading keeps its level and its inline runs")
  func headingsKeepTheirLevel() {
    let document = parser.parse("## Requirements\n")
    #expect(document.blocks.map(\.kind) == [.heading])
    #expect(document.blocks.first?.inlines.map(\.text) == ["Requirements"])
    #expect(headingLevel(of: document.blocks.first) == 2)
  }

  @Test("Every heading level survives, and levels past six are clamped")
  func headingLevelsAreBounded() {
    let document = parser.parse("###### six\n\n####### seven\n")
    let levels = document.blocks.compactMap(headingLevel)
    #expect(levels.first == 6)
    // Seven hashes is not a heading; the model never invents one past the scale it draws.
    #expect(levels.allSatisfy { (1...6).contains($0) })
  }

  @Test("Emphasis, strength, strikethrough and code become flags on one run")
  func inlineStylesAreFlags() throws {
    let document = parser.parse("**bold** _emphasis_ ~~gone~~ `code`\n")
    let runs = try #require(document.blocks.first?.inlines)
    #expect(runs.contains { $0.text == "bold" && $0.isStrong && !$0.isEmphasized })
    #expect(runs.contains { $0.text == "emphasis" && $0.isEmphasized })
    #expect(runs.contains { $0.text == "gone" && $0.isStruckThrough })
    #expect(runs.contains { $0.text == "code" && $0.isCode })
  }

  @Test("Bold inside italic keeps both flags on a single run")
  func nestedEmphasisCombines() throws {
    let document = parser.parse("**_both_**\n")
    let run = try #require(document.blocks.first?.inlines.first)
    #expect(run.text == "both")
    #expect(run.isStrong && run.isEmphasized)
  }

  @Test("Neighbouring runs of one style arrive merged")
  func runsAreCoalesced() throws {
    let document = parser.parse("plain **one two** three\n")
    let runs = try #require(document.blocks.first?.inlines)
    #expect(runs.map(\.isStrong) == [false, true, false])
    #expect(runs.map(\.text) == ["plain ", "one two", " three"])
  }

  @Test("A link and an image keep their destination as text and load nothing")
  func linksAndImagesKeepTheirDestinations() throws {
    let document = parser.parse("See [the guide](docs/guide.md) and ![a diagram](docs/a.png).\n")
    let runs = try #require(document.blocks.first?.inlines)
    #expect(
      runs.contains { $0.text == "the guide" && $0.target == .link(destination: "docs/guide.md") })
    #expect(runs.contains { $0.text == "a diagram" && $0.target == .image(path: "docs/a.png") })
  }

  @Test("An image with no alt text shows its path rather than nothing")
  func anImageWithoutAltTextShowsItsPath() throws {
    let document = parser.parse("![](docs/only-path.png)\n")
    let runs = try #require(document.blocks.first?.inlines)
    #expect(runs.map(\.text) == ["docs/only-path.png"])
  }

  @Test("A bullet list flattens to items at their depth, in order")
  func bulletListsFlatten() {
    let document = parser.parse("- one\n  - nested\n- two\n")
    let items = listItems(in: document)
    #expect(items.map(\.depth) == [0, 1, 0])
    #expect(items.map { $0.inlines.map(\.text).joined() } == ["one", "nested", "two"])
    #expect(items.allSatisfy { $0.marker == .bullet })
  }

  @Test("An ordered list keeps the number the file starts it at")
  func orderedListsKeepTheirNumbers() {
    let document = parser.parse("3. three\n4. four\n")
    #expect(listItems(in: document).map(\.marker) == [.ordered(number: 3), .ordered(number: 4)])
  }

  @Test("A task list carries its state")
  func taskListsCarryTheirState() {
    let document = parser.parse("- [x] done\n- [ ] pending\n")
    #expect(
      listItems(in: document).map(\.marker) == [.task(isChecked: true), .task(isChecked: false)])
    #expect(document.blocks.map(\.kind) == [.taskItem, .taskItem])
  }

  @Test("A list nested deeper than the limit stops indenting but keeps its marker")
  func deepListsStopIndenting() {
    let markdown = (0..<12).map { level in
      String(repeating: " ", count: level * 2) + "- level \(level)"
    }.joined(separator: "\n")
    let depths = listItems(in: parser.parse(markdown)).map(\.depth)
    #expect(depths.first == 0)
    #expect(depths.max() == MarkdownLimits.standard.maximumListDepth)
  }

  @Test("A quote nests, and past the limit its words keep their room")
  func quotesNest() {
    let document = parser.parse("> outer\n>\n> > inner\n")
    let outer = document.blocks.first
    guard case .blockQuote(let blocks) = outer else {
      Issue.record("the first block is not a quote: \(String(describing: outer))")
      return
    }
    #expect(blocks.first?.kind == .paragraph)
    #expect(blocks.last?.kind == .blockQuote)
  }

  @Test("A table keeps its cells, its padding and its alignments")
  func tablesKeepTheirCells() throws {
    let markdown = """
      | Left | Centre | Right |
      |:-----|:------:|------:|
      | a    | b      | 1     |
      | 2    |        |       |

      """
    let table = try #require(firstTable(in: parser.parse(markdown)))
    #expect(table.alignments == [.leading, .center, .trailing])
    #expect(table.columnCount == 3)
    #expect(table.rows.count == 2)
    #expect(table.header.cells.map { $0.map(\.text).joined() } == ["Left", "Centre", "Right"])
    #expect(table.rows[1].cells.count == 3)
  }

  @Test("A short table row keeps its missing columns open")
  func shortRowsArePadded() throws {
    let table = try #require(firstTable(in: parser.parse("| a | b | c |\n|---|---|---|\n| 1 |\n")))
    #expect(table.rows.first?.cells.map(\.count) == [1, 0, 0])
  }

  @Test("A fenced block keeps its language and its text exactly")
  func fencedCodeKeepsItsLanguage() {
    let document = parser.parse("```swift\nlet x = 1\n```\n")
    guard case .codeBlock(let code) = document.blocks.first else {
      Issue.record("the block is not code")
      return
    }
    #expect(code.language == "swift")
    #expect(code.code == "let x = 1\n")
  }

  @Test("A mermaid fence stays a code block, so a renderer can label it")
  func mermaidStaysCode() {
    let document = parser.parse("```mermaid\ngraph TD; A-->B\n```\n")
    guard case .codeBlock(let code) = document.blocks.first else {
      Issue.record("the block is not code")
      return
    }
    #expect(code.language == "mermaid")
    #expect(document.blocks.first?.kind == .codeBlock)
  }

  @Test("A formula is a formula whether it is fenced or set in dollar signs")
  func formulasArriveAsSource() {
    #expect(parser.parse("```math\ne^{i\\pi}+1=0\n```\n").blocks.map(\.kind) == [.math])
    #expect(parser.parse("$$\na^2+b^2=c^2\n$$\n").blocks.map(\.kind) == [.math])
    #expect(parser.parse("```latex\nx^2\n```\n").blocks.map(\.kind) == [.math])
  }

  @Test("A paragraph that merely mentions dollars stays prose")
  func dollarsInProseAreProse() {
    #expect(parser.parse("It costs $5 and $6.\n").blocks.map(\.kind) == [.paragraph])
  }

  @Test(
    "A formula keeps the backslashes LaTeX means, which Markdown would spend as escapes",
    arguments: [
      ("$$\\{1,2\\}$$\n", "\\{1,2\\}"),
      ("$$a\\,b\\;c\\!d$$\n", "a\\,b\\;c\\!d"),
      (
        "$$\n\\begin{matrix}a&b\\\\c&d\\end{matrix}\n$$\n", "\\begin{matrix}a&b\\\\c&d\\end{matrix}"
      ),
      ("> $$\n> x \\, y\n> $$\n", "x \\, y"),
      ("$$a--b$$\n", "a--b"),
    ])
  func formulasKeepTheirSource(markdown: String, source: String) {
    let blocks = parser.parse(markdown).blocks
    let formula = blocks.first.flatMap { block -> MarkdownBlock? in
      switch block {
      case .blockQuote(let quoted): quoted.first
      default: block
      }
    }
    #expect(formula == .math(source: source))
  }

  @Test("Two formulas in one sentence are prose, not one formula that spans the words")
  func twoFormulasInASentenceAreProse() {
    #expect(parser.parse("$$a$$ and $$b$$\n").blocks.map(\.kind) == [.paragraph])
  }

  @Test("A thematic break is its own block")
  func thematicBreaksAreBlocks() {
    #expect(parser.parse("---\n").blocks.map(\.kind) == [.thematicBreak])
    #expect(parser.parse("***\n").blocks.map(\.kind) == [.thematicBreak])
  }

  @Test("Front matter moves out of the blocks and into its own field")
  func frontMatterIsSeparate() {
    let document = parser.parse("---\ntitle: A title\ndraft: false\n---\n\n# Heading\n")
    #expect(document.frontMatter.map(\.key) == ["title", "draft"])
    #expect(document.frontMatter.map(\.value) == ["A title", "false"])
    #expect(document.blocks.map(\.kind) == [.heading])
  }

  @Test("A file with no front matter is read as the Markdown it is")
  func noFrontMatterIsNoFields() {
    let document = parser.parse("# Heading\n\nText\n")
    #expect(document.frontMatter.isEmpty)
    #expect(document.blocks.count == 2)
  }

  @Test("An empty file is an empty document")
  func emptyInputIsAnEmptyDocument() {
    #expect(parser.parse("").blocks.isEmpty)
    #expect(parser.parse("").frontMatter.isEmpty)
  }

  @Test("Parsing the same text twice gives the same document")
  func parsingIsDeterministic() {
    let markdown = "# A\n\n- one\n- two\n\n| a | b |\n|---|---|\n| 1 | 2 |\n"
    #expect(parser.parse(markdown) == parser.parse(markdown))
  }

  // MARK: - Helpers

  private func headingLevel(of block: MarkdownBlock?) -> Int? {
    guard case .heading(let level, _) = block else { return nil }
    return level
  }

  private func listItems(in document: MarkdownDocument) -> [MarkdownListItem] {
    document.blocks.compactMap { block in
      guard case .listItem(let item) = block else { return nil }
      return item
    }
  }

  private func firstTable(in document: MarkdownDocument) -> MarkdownTable? {
    for block in document.blocks {
      if case .table(let table) = block { return table }
    }
    return nil
  }
}
