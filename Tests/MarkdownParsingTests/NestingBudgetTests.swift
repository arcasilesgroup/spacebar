import Foundation
import Testing

@testable import MarkdownParsing

/// The bound that keeps a pathological file from spending the preview's stack (D-008).
@Suite("Nesting budget")
struct NestingBudgetTests {
  private let parser = MarkdownParser()
  private static let limit = MarkdownLimits.standard.maximumParsedNesting

  /// Every spelling of deep nesting the review found past the old line count, plus the inline
  /// one: each would take the preview down if it reached the recursive conversion.
  static let hostileNesting = [
    " " + String(repeating: ">", count: 2000) + "x",
    "x\r\n" + String(repeating: ">", count: 2000) + "x",
    String(repeating: "1. ", count: 2000) + "x",
    String(repeating: "-\t", count: 2000) + "x",
    String(repeating: "- > ", count: 1000) + "x",
    "x " + String(repeating: "*", count: 3000) + "a" + String(repeating: "*", count: 3000),
  ]

  @Test("Prose is measured exactly: bold text sits in its strong run, inside its paragraph")
  func proseIsMeasuredExactly() {
    let document = "# Title\n\nA paragraph with **bold** and a [link](x).\n"
    #expect(NestingBudget.allows(document, limit: 2))
    #expect(!NestingBudget.allows(document, limit: 1))
  }

  @Test("Indented code is one block, not a level per four spaces")
  func indentedCodeIsShallow() {
    #expect(NestingBudget.allows("        deeply indented code\n", limit: 1))
  }

  @Test("A long list of bold links is wide, not deep, and stays Markdown")
  func wideFilesAreNotDeep() {
    let awesomeList = String(repeating: "- **[name](https://example.test)**: words\n", count: 500)
    #expect(NestingBudget.allows(awesomeList, limit: 6))
    #expect(parser.parse(awesomeList).blocks.count == 500)
  }

  @Test("A list nested by indentation is as deep as its levels")
  func indentationCounts() {
    let deepList = (0..<50).map { level in
      String(repeating: "  ", count: level) + "- item"
    }.joined(separator: "\n")
    #expect(!NestingBudget.allows(deepList, limit: 50))
  }

  @Test(
    "Nesting in any spelling is measured, and the file falls back to its text",
    arguments: hostileNesting)
  func hostileNestingFallsBackToText(markdown: String) {
    #expect(!NestingBudget.allows(markdown, limit: Self.limit))
    let document = parser.parse(markdown)
    #expect(document.blocks.count == 1)
    #expect(document.blocks.first?.kind == .paragraph)
    #expect(document.blocks.first?.inlines.map(\.text).joined() == markdown)
  }

  @Test("A file under the limit is still Markdown")
  func ordinaryFilesKeepTheirShape() {
    let markdown = "# Title\n\n> a quote\n\n- an item\n"
    #expect(parser.parse(markdown).blocks.map(\.kind) == [.heading, .blockQuote, .listItem])
  }

  @Test("The same document parses the same way on a thread that is not the main one")
  func parsingDoesNotDependOnTheCaller() async {
    let markdown = String(repeating: "> ", count: 60) + "deep but allowed\n"
    let expected = parser.parse(markdown)
    let fromATask = await Task.detached { [parser] in parser.parse(markdown) }.value
    #expect(fromATask == expected)
  }

  @Test("A file at the limit is still Markdown, one level past it is text")
  func theLimitIsWhereItSays() {
    // A quote's text sits in a paragraph inside the innermost quote: that paragraph is the
    // last level, so one quote fewer than the limit reaches it exactly.
    let atLimit = String(repeating: "> ", count: Self.limit - 1)
    let pastLimit = String(repeating: "> ", count: Self.limit)
    #expect(parser.parse(atLimit + "text").blocks.first?.kind == .blockQuote)
    #expect(parser.parse(pastLimit + "text").blocks.first?.kind == .paragraph)
  }
}
