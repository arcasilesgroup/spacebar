import MarkdownParsing
import Testing

@Suite("Markdown blocks")
struct MarkdownBlockTests {
  @Test("Code and front matter show their text exactly as written")
  func verbatimBlocksAreCodeAndFrontMatter() {
    let verbatim = BlockKind.allCases.filter(\.showsTextVerbatim)
    #expect(verbatim == [.codeBlock, .frontMatter])
  }

  @Test("Prose is still parsed for emphasis")
  func proseIsNotVerbatim() {
    #expect(!BlockKind.paragraph.showsTextVerbatim)
    #expect(!BlockKind.heading.showsTextVerbatim)
  }

  @Test("A block keeps the kind it was given and the text it was written from")
  func keepsItsKindAndText() {
    let block = MarkdownBlock(kind: .heading, text: "# Arcasiles Spacebar")
    #expect(block.kind == .heading)
    #expect(block.text == "# Arcasiles Spacebar")
  }
}
