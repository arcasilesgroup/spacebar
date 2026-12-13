import MarkdownParsing
import Testing

/// Rule 4 of the product's security section, as a test.
///
/// "Nothing in the file is interpreted" is only true if a file has no way to ask for anything
/// else, so this suite holds the model to it: there is no HTML kind, HTML arrives as text, no
/// destination is followed, and a document full of hostile markup still renders as characters.
@Suite("Markdown never becomes markup")
struct MarkdownSecurityTests {
  private let parser = MarkdownParser()

  @Test("The model has no case for raw HTML, so no renderer can be handed one")
  func thereIsNoRawHTMLKind() {
    let kinds = BlockKind.allCases.map(\.rawValue)
    for forbidden in ["html", "rawhtml", "htmlBlock", "script", "iframe"] {
      #expect(!kinds.contains(forbidden))
    }
  }

  @Test("A script tag arrives as the characters it was written with")
  func scriptStaysText() {
    let document = parser.parse("<script>alert('hello')</script>\n")
    let text = allText(in: document)
    #expect(text == "<script>alert('hello')</script>")
    #expect(document.blocks.allSatisfy { $0.kind.showsTextVerbatim || $0.kind == .paragraph })
  }

  @Test("An inline span is text inside the paragraph, not a style the file chose")
  func inlineHTMLStaysText() {
    let document = parser.parse("Before <span style=\"color:red\">after</span>\n")
    #expect(allText(in: document) == "Before <span style=\"color:red\">after</span>")
    // Styling comes from Markdown's own runs, never from an attribute written in the file.
    #expect(document.blocks.first?.inlines.allSatisfy { !$0.isStrong && !$0.isCode } == true)
  }

  @Test("An HTML block is shown as source and labelled as such")
  func htmlBlocksAreSource() {
    let document = parser.parse("<div class=\"x\">\n  <p>paragraph</p>\n</div>\n")
    guard case .codeBlock(let block) = document.blocks.first else {
      Issue.record("an HTML block did not arrive as a code block")
      return
    }
    #expect(block.language == "html")
    #expect(block.code.contains("<p>paragraph</p>"))
  }

  @Test("A remote image is never fetched, because it is only ever text")
  func remoteImagesAreText() {
    let document = parser.parse("![tracker](https://tracker.test/pixel.png)\n")
    let runs = document.blocks.first?.inlines ?? []
    #expect(runs.map(\.text) == ["tracker"])
    #expect(runs.allSatisfy { $0.target == .image(path: "https://tracker.test/pixel.png") })
  }

  @Test("A link destination is kept, never opened")
  func linkDestinationsAreKept() {
    let document = parser.parse("[x](javascript:alert(1))\n")
    let runs = document.blocks.first?.inlines ?? []
    #expect(runs.count == 1)
    #expect(runs.first?.text == "x")
    // The destination is data the renderer draws as text; nothing here can open it.
    #expect(runs.first?.target == .link(destination: "javascript:alert(1)"))
  }

  @Test("A document of nothing but hostile markup still becomes a document")
  func hostileDocumentsStillParse() {
    let markdown = """
      <iframe src="https://example.test"></iframe>
      <style>body { display: none }</style>
      <img src=x onerror="alert(1)">
      <a href="javascript:void(0)">click</a>
      <svg onload="alert(1)"></svg>
      """
    let document = parser.parse(markdown)
    #expect(!document.blocks.isEmpty)
    #expect(
      document.blocks.allSatisfy { block in
        block.kind == .codeBlock || block.kind == .paragraph
      })
  }

  private func allText(in document: MarkdownDocument) -> String {
    document.blocks.map { block in
      switch block {
      case .codeBlock(let code): code.code.trimmingCharacters(in: .whitespacesAndNewlines)
      case .heading(_, let inlines), .paragraph(let inlines): inlines.map(\.text).joined()
      case .listItem(let item): item.inlines.map(\.text).joined()
      case .blockQuote(let blocks): blocks.map(\.inlines).flatMap { $0 }.map(\.text).joined()
      case .table, .thematicBreak, .math: ""
      }
    }
    .joined(separator: "\n")
    .trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
