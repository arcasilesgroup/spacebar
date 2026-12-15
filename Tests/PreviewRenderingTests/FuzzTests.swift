import AppKit
import MarkdownFuzzing
import MarkdownParsing
import PreviewRendering
import Testing

/// Rule 6 of the product, at the speed a test suite can run it.
///
/// The long run is `swift run spacebar-fuzz --minutes 10`; this suite proves the same check
/// runs on every change, so the ten-minute run is the same code and not a second opinion.
@MainActor
@Suite("Fuzzing the parser and the renderer")
struct FuzzTests {
  @Test("No random document crashes the parser or breaks a rendering promise")
  func randomDocumentsHold() throws {
    // Enough input to reach every generator branch several times, and short enough that the
    // suite stays a test suite: the ten-minute run lives in the nightly workflow.
    try FuzzCheck.run(iterations: 600, seed: 0x5DAC_EBA2_1234_5678)
  }

  @Test("Hostile input of every shape still parses")
  func hostileShapesStillParse() {
    let inputs = [
      String(repeating: ">", count: 400) + " deep quote",
      String(repeating: "- ", count: 400) + "deep list",
      " " + String(repeating: ">", count: 2000) + " indented quote",
      "x\r\n" + String(repeating: ">", count: 2000) + " quote after a CRLF line",
      String(repeating: "1. ", count: 2000) + "deep ordered list",
      String(repeating: "-\t", count: 2000) + "list after tabs",
      String(repeating: "- > ", count: 1000) + "list and quote",
      "x " + String(repeating: "*", count: 3000) + "a" + String(repeating: "*", count: 3000),
      String(repeating: "[", count: 2000) + "unclosed",
      String(repeating: "|", count: 500),
      String(repeating: "*", count: 3000),
      String(repeating: "`", count: 1500),
      String(repeating: "---\n", count: 500),
      "\u{0}\u{1}\u{2}\u{FEFF}---\n\u{202E}reversed",
      "```\n" + String(repeating: "code\n", count: 4000),
      "| a |\n|---|\n" + String(repeating: "| 1 |\n", count: 2000),
    ]
    let parser = MarkdownParser()
    let renderer = PreviewRenderer()
    for input in inputs {
      let document = parser.parse(input)
      let preview = renderer.render(.markdown(document), availableWidth: 640)
      #expect(preview.text.length >= 0)
      for decoration in preview.decorations {
        #expect(decoration.range.location + decoration.range.length <= preview.text.length)
      }
      #expect(document.blocks.count < 200_000)
    }
  }
}
