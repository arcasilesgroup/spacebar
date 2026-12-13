import Foundation
import Markdown

/// Turns Markdown into the blocks and runs a renderer paints, and never into anything a
/// document runtime could run.
///
/// The file goes through `swift-markdown` (CommonMark plus the GFM extensions: tables, task
/// lists, strikethrough) into a tree, and this parser copies that tree into the product's own
/// model. Nothing walks back out: no HTML, no script, no remote resource, no link is followed.
/// `parse` takes any string at all and answers a document, so a hostile file costs the preview
/// its own contents and nothing more.
public struct MarkdownParser: Sendable {
  private let limits: MarkdownLimits

  /// The fence words whose contents are a formula, and the word a renderer labels them with.
  static let mathLanguages: Set<String> = ["math", "latex", "tex", "katex"]

  public init(limits: MarkdownLimits = .standard) {
    self.limits = limits
  }

  public func parse(_ markdown: String) -> MarkdownDocument {
    let (frontMatter, body) = FrontMatterReader.read(from: markdown)
    guard NestingBudget.estimate(of: body) <= limits.maximumParsedNesting else {
      // A file nested past the limit is still previewed, as the text it is: the words and the
      // markers survive, and nothing recursive is asked of the parser.
      return MarkdownDocument(
        frontMatter: frontMatter,
        blocks: [.paragraph(inlines: [MarkdownInline(text: body)])])
    }
    // No parse options: block directives, symbol links and any other extension that would give
    // a file a way to reach the app are off, so the only syntax understood is CommonMark's.
    let parsed = DeepStack.run { [self] in
      blocks(in: Document(parsing: body, options: []))
    }
    return MarkdownDocument(frontMatter: frontMatter, blocks: parsed)
  }

  /// A paragraph that is nothing but `$$…$$` is a formula, the one display-maths syntax a
  /// Markdown file can carry without an extension.
  private static func displayMathSource(in runs: [MarkdownInline]) -> String? {
    guard runs.count == 1, !runs[0].isCode, runs[0].target == nil else { return nil }
    let text = runs[0].text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard text.hasPrefix("$$"), text.hasSuffix("$$"), text.count > 4 else { return nil }
    let source = text.dropFirst(2).dropLast(2).trimmingCharacters(in: .whitespacesAndNewlines)
    return source.isEmpty ? nil : source
  }

  // MARK: - Blocks

  private func blocks(
    in container: Markup, listDepth: Int = 0, quoteDepth: Int = 0
  ) -> [MarkdownBlock] {
    container.children.flatMap { block(from: $0, listDepth: listDepth, quoteDepth: quoteDepth) }
  }

  private func block(from markup: Markup, listDepth: Int, quoteDepth: Int) -> [MarkdownBlock] {
    if let leaf = leafBlocks(from: markup) { return leaf }
    return containerBlocks(from: markup, listDepth: listDepth, quoteDepth: quoteDepth)
  }

  /// The blocks that hold text and no other block.
  private func leafBlocks(from markup: Markup) -> [MarkdownBlock]? {
    switch markup {
    case let heading as Heading:
      let runs = inlines(in: heading)
      return runs.isEmpty ? [] : [.heading(level: min(max(heading.level, 1), 6), inlines: runs)]

    case let paragraph as Paragraph:
      let runs = inlines(in: paragraph)
      guard !runs.isEmpty else { return [] }
      if let source = Self.displayMathSource(in: runs) { return [.math(source: source)] }
      return [.paragraph(inlines: runs)]

    case let code as CodeBlock:
      return [codeBlockModel(from: code)]

    case let table as Table:
      return [.table(tableModel(from: table))]

    case is ThematicBreak:
      return [.thematicBreak]

    case let html as HTMLBlock:
      // Rule 4 of the product: nothing a file contains is interpreted. HTML arrives as the
      // source text it is, labelled, and never as markup.
      return [.codeBlock(MarkdownCodeBlock(language: "html", code: html.rawHTML))]

    default:
      return nil
    }
  }

  /// The blocks that hold other blocks.
  private func containerBlocks(from markup: Markup, listDepth: Int, quoteDepth: Int)
    -> [MarkdownBlock]
  {
    switch markup {
    case let list as UnorderedList:
      return items(of: list, listDepth: listDepth, quoteDepth: quoteDepth)
    case let list as OrderedList:
      return items(of: list, listDepth: listDepth, quoteDepth: quoteDepth)
    case let quote as BlockQuote:
      return quoteBlocks(quote, listDepth: listDepth, quoteDepth: quoteDepth)
    default:
      // A container the model has no place for keeps its contents rather than losing them.
      return blocks(in: markup, listDepth: listDepth, quoteDepth: quoteDepth)
    }
  }

  /// A fenced block, as code — or as a formula, when its fence says so.
  private func codeBlockModel(from code: CodeBlock) -> MarkdownBlock {
    let language = code.language?.trimmingCharacters(in: .whitespaces).lowercased()
    guard let language, !language.isEmpty else {
      return .codeBlock(MarkdownCodeBlock(language: nil, code: code.code))
    }
    guard !Self.mathLanguages.contains(language) else { return .math(source: code.code) }
    return .codeBlock(MarkdownCodeBlock(language: language, code: code.code))
  }

  private func quoteBlocks(_ quote: BlockQuote, listDepth: Int, quoteDepth: Int)
    -> [MarkdownBlock]
  {
    let quoted = blocks(in: quote, listDepth: listDepth, quoteDepth: quoteDepth + 1)
    guard !quoted.isEmpty else { return [] }
    // A quote inside a quote stops drawing a new bar at the limit, so the words keep their room
    // on screen and the nesting cannot push them off it.
    return quoteDepth < limits.maximumQuoteDepth ? [.blockQuote(blocks: quoted)] : quoted
  }

  // MARK: - Lists

  private func items(of list: Markup, listDepth: Int, quoteDepth: Int) -> [MarkdownBlock] {
    let depth = min(listDepth, limits.maximumListDepth)
    let isOrdered = list is OrderedList
    let start = (list as? OrderedList).map { Int($0.startIndex) } ?? 1
    var blocks: [MarkdownBlock] = []
    for (offset, child) in list.children.enumerated() {
      guard let item = child as? ListItem else { continue }
      let marker: MarkdownListItem.Marker
      if let checkbox = item.checkbox {
        marker = .task(isChecked: checkbox == .checked)
      } else if isOrdered {
        marker = .ordered(number: start + offset)
      } else {
        marker = .bullet
      }
      var contents = Array(item.children)
      var itemInlines: [MarkdownInline] = []
      if let paragraph = contents.first as? Paragraph {
        itemInlines = inlines(in: paragraph)
        contents.removeFirst()
      }
      blocks.append(
        .listItem(MarkdownListItem(depth: depth, marker: marker, inlines: itemInlines)))
      // What follows the item's own line — a second paragraph, a nested list, a code block —
      // belongs to the item: a paragraph keeps the item's indent and no marker, and a block
      // keeps its place one level in.
      for content in contents {
        if let paragraph = content as? Paragraph {
          blocks.append(
            .listItem(
              MarkdownListItem(
                depth: depth, marker: .continuation, inlines: inlines(in: paragraph))))
        } else {
          blocks += block(from: content, listDepth: depth + 1, quoteDepth: quoteDepth)
        }
      }
    }
    return blocks
  }

  // MARK: - Tables

  private func tableModel(from table: Table) -> MarkdownTable {
    let columnCount = max(table.maxColumnCount, 1)
    let alignments = (0..<columnCount).map { column -> MarkdownTable.Alignment in
      switch table.columnAlignments.indices.contains(column) ? table.columnAlignments[column] : nil
      {
      case .center: .center
      case .right: .trailing
      case .left, nil: .leading
      }
    }
    let bodyRows = Array(table.body.rows)
    return MarkdownTable(
      alignments: alignments,
      header: MarkdownTable.Row(cells: cells(of: table.head, columnCount: columnCount)),
      rows: bodyRows.map { row in
        MarkdownTable.Row(cells: cells(of: row, columnCount: columnCount))
      }
    )
  }

  private func cells(of row: any TableCellContainer, columnCount: Int) -> [[MarkdownInline]] {
    let rendered: [[MarkdownInline]] = Array(row.cells).map { cell in inlines(in: cell) }
    return rendered + Self.emptyCells(count: columnCount - rendered.count)
  }

  /// The missing cells of a row shorter than the table: an empty cell holds its column open.
  private static func emptyCells(count: Int) -> [[MarkdownInline]] {
    (0..<max(count, 0)).map { _ in [] }
  }

  // MARK: - Inlines

  /// How the runs inside a node are styled, accumulated as the tree is walked.
  private struct Format {
    var isEmphasized = false
    var isStrong = false
    var isStruckThrough = false
    var target: MarkdownInline.Target?

    func run(_ text: String, isCode: Bool = false) -> MarkdownInline {
      MarkdownInline(
        text: text,
        isEmphasized: isEmphasized,
        isStrong: isStrong,
        isStruckThrough: isStruckThrough,
        isCode: isCode,
        target: target
      )
    }
  }

  private func inlines(in markup: Markup) -> [MarkdownInline] {
    MarkdownInline.coalesced(runs(in: markup, format: Format()))
  }

  private func runs(in markup: Markup, format: Format) -> [MarkdownInline] {
    if let leaf = leafRuns(in: markup, format: format) { return leaf }
    return containerRuns(in: markup, format: format)
  }

  /// The inline nodes that hold text and no other node.
  private func leafRuns(in markup: Markup, format: Format) -> [MarkdownInline]? {
    switch markup {
    case let text as Text:
      return [format.run(text.string)]
    case let code as InlineCode:
      return [format.run(code.code, isCode: true)]
    case is SoftBreak:
      return [format.run(" ")]
    case is LineBreak:
      return [format.run("\n")]
    case let html as InlineHTML:
      // Rule 4: an HTML span is the characters it was written with.
      return [format.run(html.rawHTML)]
    case let image as Image:
      // An image is never loaded: its alt text stands where the picture would be, and its
      // path stays text beside it so a person still learns what the file pointed at.
      let path = image.source ?? ""
      let alt = nested(image, format) { $0.target = .image(path: path) }
      return alt.isEmpty ? [format.run(path, isCode: true)] : alt
    default:
      return nil
    }
  }

  /// The inline nodes that style their children.
  private func containerRuns(in markup: Markup, format: Format) -> [MarkdownInline] {
    switch markup {
    case let emphasis as Emphasis:
      return nested(emphasis, format) { $0.isEmphasized = true }
    case let strong as Strong:
      return nested(strong, format) { $0.isStrong = true }
    case let struckThrough as Strikethrough:
      return nested(struckThrough, format) { $0.isStruckThrough = true }
    case let link as Link:
      return nested(link, format) { $0.target = .link(destination: link.destination ?? "") }
    default:
      // A node the model has no place for keeps its contents rather than losing them.
      return runs(inChildrenOf: markup, format: format)
    }
  }

  private func nested(_ markup: Markup, _ outer: Format, add styling: (inout Format) -> Void)
    -> [MarkdownInline]
  {
    var inner = outer
    styling(&inner)
    return runs(inChildrenOf: markup, format: inner)
  }

  private func runs(inChildrenOf markup: Markup, format: Format) -> [MarkdownInline] {
    markup.children.flatMap { runs(in: $0, format: format) }
  }
}
