import PreviewRendering
import Testing

/// The bound that keeps a formula from spending the preview's stack inside the typesetter.
/// It is a pure function of the source, so it is tested where no typesetting fonts exist.
@Suite("Formula budget")
struct MathTypesetterTests {
  @Test(
    "Formulas people write are within the budget",
    arguments: [
      "e^{i\\pi}+1=0",
      "\\frac{-b \\pm \\sqrt{b^2-4ac}}{2a}",
      "\\sum_{i=1}^{n} x_i^2",
      "\\left( \\int_0^1 x\\,dx \\right)",
      "\\begin{pmatrix}a_{11}&a_{12}\\\\a_{21}&a_{22}\\end{pmatrix}",
    ])
  func ordinaryFormulasAreAccepted(latex: String) {
    #expect(MathTypesetter.isWithinTypesettingBudget(latex))
  }

  @Test("A long but shallow formula of a hundred commands is accepted")
  func longShallowFormulasAreAccepted() {
    let symbols = ["\\alpha", "\\beta", "\\gamma", "\\delta"]
    let sum = (0..<100).map { symbols[$0 % symbols.count] }.joined(separator: " + ")
    #expect(MathTypesetter.isWithinTypesettingBudget(sum))
  }

  @Test(
    "Nesting the typesetter would recurse into is refused, whatever closes between the openers",
    arguments: [
      ("{]", 2048), ("\\frac{a}", 510), ("\\frac a", 585), ("{", 300_000), ("\\frac", 300_000),
      ("\\left(", 300_000),
    ])
  func deepFormulasAreRefused(opener: String, count: Int) {
    #expect(!MathTypesetter.isWithinTypesettingBudget(String(repeating: opener, count: count)))
  }

  @Test("Nesting refused under the byte cap is refused for its depth, not its length")
  func depthIsRefusedBeforeLength() {
    let deep = String(repeating: "{", count: 300) + "x" + String(repeating: "}", count: 300)
    #expect(deep.utf8.count <= MathTypesetter.maximumSourceBytes)
    #expect(!MathTypesetter.isWithinTypesettingBudget(deep))
  }

  @Test("A formula longer than the byte cap is refused even when it is flat")
  func longFormulasAreRefused() {
    let flat = String(repeating: "x+", count: MathTypesetter.maximumSourceBytes)
    #expect(!MathTypesetter.isWithinTypesettingBudget(flat))
  }
}
