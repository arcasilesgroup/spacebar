import Foundation
import MarkdownParsing
import Testing

@Suite("YAML front matter")
struct FrontMatterTests {
  private let parser = MarkdownParser()

  @Test("Simple keys and values become rows")
  func simpleKeysBecomeRows() {
    let document = parser.parse("---\ntitle: A title\ndraft: false\n---\nBody\n")
    #expect(document.frontMatter.map(\.key) == ["title", "draft"])
    #expect(document.frontMatter.map(\.value) == ["A title", "false"])
  }

  @Test("A list under a key becomes one row of comma-separated values")
  func listsFlattenToOneRow() {
    let document = parser.parse("---\ntags:\n  - markdown\n  - quicklook\n---\n")
    #expect(document.frontMatter == [FrontMatterField(key: "tags", value: "markdown, quicklook")])
  }

  @Test("A nested map stays under its key rather than becoming top-level rows")
  func nestedMapsStayUnderTheirKey() {
    let document = parser.parse("---\nmeta:\n  author: someone\n  date: today\n---\n")
    #expect(document.frontMatter.count == 1)
    #expect(document.frontMatter.first?.key == "meta")
    #expect(document.frontMatter.first?.value.contains("author: someone") == true)
    #expect(document.frontMatter.first?.value.contains("date: today") == true)
  }

  @Test("Quoted values show the string, not the quotes")
  func quotesAreRemoved() {
    let document = parser.parse("---\ntitle: \"Quoted title\"\nother: 'single'\n---\n")
    #expect(document.frontMatter.map(\.value) == ["Quoted title", "single"])
  }

  @Test("A colon inside a value does not end the key")
  func colonsInValuesStayInTheValue() {
    let document = parser.parse("---\nurl: https://example.test/a:b\n---\n")
    #expect(document.frontMatter.first?.key == "url")
    #expect(document.frontMatter.first?.value == "https://example.test/a:b")
  }

  @Test("Comments and blank lines are not rows")
  func commentsAreSkipped() {
    let document = parser.parse("---\n# a comment\n\ntitle: A title\n---\n")
    #expect(document.frontMatter == [FrontMatterField(key: "title", value: "A title")])
  }

  @Test("An unclosed fence is a thematic break, not front matter")
  func anUnclosedFenceIsMarkdown() {
    let document = parser.parse("---\ntitle: A title\n\n# Heading\n")
    #expect(document.frontMatter.isEmpty)
    #expect(!document.blocks.isEmpty)
  }

  @Test("A README that opens with a thematic break keeps its heading and its words")
  func anOpeningThematicBreakIsMarkdown() {
    let markdown = "---\n# Title\n\nIntro text\n\n---\n\nMore\n"
    let document = parser.parse(markdown)
    #expect(document.frontMatter.isEmpty)
    #expect(
      document.blocks.map(\.kind) == [
        .thematicBreak, .heading, .paragraph, .thematicBreak, .paragraph,
      ])
  }

  @Test("A setext heading under a thematic break is a heading, not a field")
  func aSetextHeadingIsMarkdown() {
    let document = parser.parse("---\nText\n---\n")
    #expect(document.frontMatter.isEmpty)
    #expect(document.blocks.map(\.kind) == [.thematicBreak, .heading])
  }

  @Test("A file that does not open with a fence keeps all of its text")
  func textWithoutAFenceIsUntouched() {
    let markdown = "# Heading\n\ntext\n\n---\ntitle: not front matter\n"
    let document = parser.parse(markdown)
    #expect(document.frontMatter.isEmpty)
    #expect(document.blocks.count == 4)
  }

  @Test("The alternative closing fence is accepted")
  func theAlternateClosingFenceIsAccepted() {
    let document = parser.parse("---\ntitle: A title\n...\n\nBody\n")
    #expect(document.frontMatter.count == 1)
    #expect(document.blocks.count == 1)
  }

  @Test("A byte-order mark does not hide the fence")
  func aByteOrderMarkIsTolerated() {
    let document = parser.parse("\u{FEFF}---\ntitle: A title\n---\n")
    #expect(document.frontMatter == [FrontMatterField(key: "title", value: "A title")])
  }

  @Test("Windows line endings do not leave carriage returns in the keys")
  func carriageReturnsAreTrimmed() {
    let document = parser.parse("---\r\ntitle: A title\r\n---\r\nBody\r\n")
    #expect(document.frontMatter == [FrontMatterField(key: "title", value: "A title")])
  }
}
