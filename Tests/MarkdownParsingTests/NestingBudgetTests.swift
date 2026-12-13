import Foundation
import Testing

@testable import MarkdownParsing

/// The bound that keeps a pathological file from spending the preview's stack (D-008).
@Suite("Nesting budget")
struct NestingBudgetTests {
  private let parser = MarkdownParser()

  @Test("Prose has almost no nesting")
  func proseHasAlmostNoNesting() {
    let document = "# Title\n\nA paragraph with **bold** and a [link](x).\n"
    #expect(NestingBudget.estimate(of: document) <= 2)
  }

  @Test("Quote markers count as nesting, however many share a line")
  func quoteMarkersCount() {
    let deepQuotes = String(repeating: "> ", count: 400) + "quoted"
    #expect(NestingBudget.estimate(of: deepQuotes) >= 400)
  }

  @Test("A list nested by indentation counts")
  func indentationCounts() {
    let deepList = (0..<50).map { level in
      String(repeating: "  ", count: level) + "- item"
    }.joined(separator: "\n")
    #expect(NestingBudget.estimate(of: deepList) >= 50)
  }

  @Test("The estimate is an over-estimate, never an under-estimate")
  func theEstimateIsGenerous() {
    // Four spaces of indentation are counted as two levels even when they open a code block,
    // because being wrong in this direction costs formatting and never a stack.
    #expect(NestingBudget.estimate(of: "    indented code\n") >= 2)
    #expect(NestingBudget.estimate(of: "- - - deeply packed markers\n") >= 3)
  }

  @Test("A file past the limit is previewed as its own text, with every word kept")
  func deepFilesFallBackToText() {
    let markdown = String(repeating: "> ", count: 400) + "the words\n"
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
    let atLimit = String(repeating: "> ", count: MarkdownLimits.standard.maximumParsedNesting)
    let pastLimit = String(repeating: "> ", count: MarkdownLimits.standard.maximumParsedNesting + 1)
    #expect(parser.parse(atLimit + "text").blocks.first?.kind == .blockQuote)
    #expect(parser.parse(pastLimit + "text").blocks.first?.kind == .paragraph)
  }
}
