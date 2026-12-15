import AppKit
import PreviewRendering
import SyntaxHighlighting
import Testing

@MainActor
@Suite("Semantic theme")
struct SemanticThemeTests {
  @Test("Every token kind gets a colour no other kind uses")
  func everyKindGetsItsOwnColour() {
    let theme = SemanticTheme()
    let colours = TokenKind.allCases.map { theme.color(for: $0) }
    for (index, colour) in colours.enumerated() {
      let sharingKinds = TokenKind.allCases.enumerated()
        .filter { $0.offset > index && colours[$0.offset].isEqual(colour) }
        .map(\.element)
      #expect(
        sharingKinds.isEmpty, "\(TokenKind.allCases[index]) shares its colour with \(sharingKinds)")
    }
  }

  @Test("Code is painted in the label colour and comments recede behind it")
  func codeLeadsAndCommentsRecede() {
    let theme = SemanticTheme()
    #expect(theme.color(for: .variable).isEqual(NSColor.labelColor))
    #expect(theme.color(for: .comment).isEqual(NSColor.secondaryLabelColor))
  }
}
