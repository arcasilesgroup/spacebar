/// The kinds of block a Markdown document is made of.
///
/// There is deliberately no raw-HTML case: a file never reaches WebKit, so no document can
/// run script or ask a server for an image by being previewed. A block that arrives as
/// inline HTML from the parser is shown as its own text.
public enum BlockKind: String, Sendable, CaseIterable {
  case heading
  case paragraph
  case listItem
  case taskItem
  case codeBlock
  case blockQuote
  case table
  case thematicBreak
  case frontMatter

  /// Whether the block's text is shown exactly as written, with no inline emphasis parsed
  /// inside it: a `*` in a code block is a multiplication, not an opening emphasis.
  public var showsTextVerbatim: Bool {
    switch self {
    case .codeBlock, .frontMatter:
      true
    default:
      false
    }
  }
}

/// One block of a Markdown document, with the text it was written from.
public struct MarkdownBlock: Sendable, Equatable {
  public let kind: BlockKind
  public let text: String

  public init(kind: BlockKind, text: String) {
    self.kind = kind
    self.text = text
  }
}
