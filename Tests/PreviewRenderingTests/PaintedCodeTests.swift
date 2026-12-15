import AppKit
import PreviewCore
import PreviewRendering
import Testing

/// The first-paint budget is paid once per file, not once per resize: for code, neither the
/// width nor the appearance changes a character or an attribute, so a panel that is laid out
/// again is handed the string that was already painted instead of colouring the file again.
///
/// The oracle is the painted string's identity. A renderer that parses and queries the file
/// again has to build a new string, so reuse is exactly what an expectation on identity reads.
/// The reused string is also compared with one a renderer that has painted nothing produces, so
/// "cheaper" can never mean "different".
@MainActor
@Suite("A code preview is painted once")
struct PaintedCodeTests {
  private static func preview(
    _ text: String, language: Language? = LanguageCatalog.rust
  ) -> TextPreview {
    TextPreview(text: text, isTruncated: false, language: language, secretLayout: nil)
  }

  @Test("Two widths and two appearances all come back as the one string that was painted")
  func theSameContentComesBackAgain() {
    let renderer = PreviewRenderer()
    let preview = Self.preview("fn main() {\n    let answer = 42;\n}\n")
    let painted = renderer.render(.code(preview), availableWidth: 600)

    for width in [600.0, 980.0] {
      for appearance in Appearance.allCases {
        let laidOutAgain = renderer.render(
          .code(preview), availableWidth: width, appearance: appearance.nsAppearance)
        #expect(
          laidOutAgain.text === painted.text,
          "\(width) points in \(appearance.rawValue) painted the file again")
        #expect(laidOutAgain.decorations == painted.decorations)
      }
    }
  }

  @Test("What is handed back is what a renderer that has painted nothing paints")
  func reuseChangesNothing() {
    let renderer = PreviewRenderer()
    let preview = Self.preview("fn main() { let answer = 42; }\n")
    _ = renderer.render(.code(preview), availableWidth: 600)
    _ = renderer.render(
      .code(preview), availableWidth: 320, appearance: Appearance.dark.nsAppearance)
    let reused = renderer.render(.code(preview), availableWidth: 900).text

    let painted = PreviewRenderer().render(.code(preview), availableWidth: 900).text
    #expect(reused.isEqual(to: painted))
  }

  @Test("Another file, another budget or another truncation is painted for itself")
  func aDifferentPreviewIsPaintedAgain() {
    let renderer = PreviewRenderer()
    let preview = Self.preview("fn main() {}\n")
    let painted = renderer.render(.code(preview), availableWidth: 600)

    let edited = renderer.render(
      .code(Self.preview("fn main() { let answer = 42; }\n")), availableWidth: 600)
    #expect(edited.text !== painted.text, "an edit was served the previous file's string")
    #expect(edited.text.string == "fn main() { let answer = 42; }")

    let monospacedBudget = ReadBudget(maximumBytes: 1_024, highlightedBytes: 1)
    let monospaced = renderer.render(
      .code(preview), availableWidth: 600, budget: monospacedBudget)
    #expect(monospaced.text !== painted.text)

    let truncatedBudget = ReadBudget(maximumBytes: 9, highlightedBytes: 9)
    let truncated = renderer.render(
      .code(preview), availableWidth: 600, isTruncated: true, budget: truncatedBudget)
    #expect(
      truncated.text.string.hasSuffix(" of this file."),
      "the truncation note went missing on a cache hit")

    let truncatedAgain = renderer.render(
      .code(preview), availableWidth: 300, isTruncated: true, budget: truncatedBudget)
    #expect(truncatedAgain.text === truncated.text)
  }
}
