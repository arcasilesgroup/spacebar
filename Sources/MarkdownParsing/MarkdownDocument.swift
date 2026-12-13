/// What a previewer shows of a Markdown file: its front matter, and its blocks in order.
public struct MarkdownDocument: Sendable, Equatable {
  public let frontMatter: [FrontMatterField]
  public let blocks: [MarkdownBlock]

  public init(frontMatter: [FrontMatterField] = [], blocks: [MarkdownBlock]) {
    self.frontMatter = frontMatter
    self.blocks = blocks
  }

  public static let empty = MarkdownDocument(blocks: [])
}

/// The nesting a preview draws, and where deeper nesting stops changing the picture.
///
/// A list or a quote can nest as deep as the file likes, and every level costs horizontal room
/// a preview panel does not have; past these depths the text keeps its bullet or quote bar but
/// stops indenting, so a file cannot push its own words off the right edge.
public struct MarkdownLimits: Sendable, Equatable {
  public let maximumListDepth: Int
  public let maximumQuoteDepth: Int
  /// How deeply a file may nest before the preview stops reading it as Markdown at all.
  ///
  /// Markdown's tree is built by recursion, so nesting is bought with stack, and the stack
  /// belongs to whoever called the parser — a test runner and an extension thread can be an
  /// order of magnitude smaller than a main thread. Sixty-four levels measured safe on a 512 KiB
  /// stack, a real file nests a handful, and a file past the limit is shown as the text it is
  /// instead of spending a stack nobody offered on a shape nobody meant.
  public let maximumParsedNesting: Int

  public static let standard = MarkdownLimits(
    maximumListDepth: 6, maximumQuoteDepth: 6, maximumParsedNesting: 64)

  public init(maximumListDepth: Int, maximumQuoteDepth: Int, maximumParsedNesting: Int = 64) {
    self.maximumListDepth = max(maximumListDepth, 0)
    self.maximumQuoteDepth = max(maximumQuoteDepth, 0)
    self.maximumParsedNesting = max(maximumParsedNesting, 0)
  }
}
