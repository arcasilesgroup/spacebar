/// What a block of a Markdown document is, as far as a renderer has to care.
///
/// There is deliberately no raw-HTML case, and no way to add one: the parser has no node that
/// becomes markup a renderer could interpret, so a previewed file cannot carry a script, a
/// frame or a remote image into the view. HTML written in a file arrives here as the text it
/// is — a `codeBlock` — and is shown as such.
public enum BlockKind: String, Sendable, CaseIterable {
  case heading
  case paragraph
  case listItem
  case taskItem
  case codeBlock
  case blockQuote
  case table
  case thematicBreak
  case math

  /// Whether the block's text is shown exactly as written, with no inline emphasis parsed
  /// inside it: a `*` in a code block is a multiplication, not an opening emphasis.
  public var showsTextVerbatim: Bool {
    switch self {
    case .codeBlock, .math: true
    case .heading, .paragraph, .listItem, .taskItem, .blockQuote, .table, .thematicBreak: false
    }
  }
}

/// One block of a Markdown document: its kind, and what it holds.
public enum MarkdownBlock: Sendable, Equatable {
  case heading(level: Int, inlines: [MarkdownInline])
  case paragraph(inlines: [MarkdownInline])
  case listItem(MarkdownListItem)
  case codeBlock(MarkdownCodeBlock)
  /// The quoted blocks, nested as the file nests them.
  case blockQuote(blocks: [MarkdownBlock])
  case table(MarkdownTable)
  case thematicBreak
  /// A formula, kept as the source it was written from: the text is typeset only by a maths
  /// engine, never interpreted by a document runtime.
  case math(source: String)

  public var kind: BlockKind {
    switch self {
    case .heading: .heading
    case .paragraph: .paragraph
    case .listItem(let item): item.isTask ? .taskItem : .listItem
    case .codeBlock: .codeBlock
    case .blockQuote: .blockQuote
    case .table: .table
    case .thematicBreak: .thematicBreak
    case .math: .math
    }
  }

  /// The runs of text the block shows on its own line, for the blocks that have one.
  public var inlines: [MarkdownInline] {
    switch self {
    case .heading(_, let inlines), .paragraph(let inlines): inlines
    case .listItem(let item): item.inlines
    case .codeBlock, .blockQuote, .table, .thematicBreak, .math: []
    }
  }
}

/// One item of a list, already flattened to the depth it is drawn at.
///
/// A list nested inside a list item arrives as its own items with a greater `depth` instead of
/// as children, so a renderer walks one flat sequence and no input can nest without a bound.
public struct MarkdownListItem: Sendable, Equatable {
  /// What stands in front of the item's text.
  public enum Marker: Sendable, Equatable {
    case bullet
    case ordered(number: Int)
    case task(isChecked: Bool)
    /// A paragraph that belongs to the item above it, indented under its text with no marker
    /// of its own: how a loose list item's second paragraph and a nested quote are drawn.
    case continuation
  }

  /// How deep the item sits, from 0 for a list at the document's edge.
  public let depth: Int
  public let marker: Marker
  public let inlines: [MarkdownInline]

  public init(depth: Int, marker: Marker, inlines: [MarkdownInline]) {
    self.depth = depth
    self.marker = marker
    self.inlines = inlines
  }

  public var isTask: Bool {
    if case .task = marker { return true }
    return false
  }

  /// Whether the item stands on its own line or continues the one above it.
  public var isContinuation: Bool {
    marker == .continuation
  }
}

/// A fenced or indented code block: the text exactly as written, and the word after the fence.
public struct MarkdownCodeBlock: Sendable, Equatable {
  /// The fence's language word, as written, without its leading dots; `nil` when it had none.
  public let language: String?
  public let code: String

  public init(language: String?, code: String) {
    self.language = language
    self.code = code
  }
}

/// A pipe table: one row of headings, the rows under it, and where each column's text sits.
public struct MarkdownTable: Sendable, Equatable {
  /// Where a column's text sits inside its width.
  public enum Alignment: String, Sendable, Equatable {
    case leading
    case center
    case trailing
  }

  /// One row of the table: one list of runs per column.
  public struct Row: Sendable, Equatable {
    public let cells: [[MarkdownInline]]

    public init(cells: [[MarkdownInline]]) {
      self.cells = cells
    }

    public var columnCount: Int { cells.count }
  }

  public let alignments: [Alignment]
  public let header: Row
  public let rows: [Row]

  public init(alignments: [Alignment], header: Row, rows: [Row]) {
    self.alignments = alignments
    self.header = header
    self.rows = rows
  }

  /// How many columns the table has: the longest row decides, so no cell is ever dropped.
  public var columnCount: Int {
    rows.reduce(header.columnCount) { columns, row in max(columns, row.columnCount) }
  }
}

/// One `key: value` line of a YAML front matter block, with the value flattened to one line.
public struct FrontMatterField: Sendable, Equatable {
  public let key: String
  public let value: String

  public init(key: String, value: String) {
    self.key = key
    self.value = value
  }
}
