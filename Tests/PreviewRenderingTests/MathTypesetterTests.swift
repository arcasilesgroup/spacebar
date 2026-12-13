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

  @Test(
    "A formula repeated far past any real one is refused, however it nests",
    arguments: ["{", "\\frac", "\\left(", "\\sqrt", "^", "[", "\\begin{matrix}"])
  func deepFormulasAreRefused(opener: String) {
    let underTheByteCap = String(repeating: opener, count: 100)
    #expect(underTheByteCap.utf8.count <= MathTypesetter.maximumSourceBytes)
    #expect(!MathTypesetter.isWithinTypesettingBudget(underTheByteCap))
    #expect(!MathTypesetter.isWithinTypesettingBudget(String(repeating: opener, count: 300_000)))
  }

  @Test("Depth closes as groups close: many shallow groups in a row are accepted")
  func wideFormulasAreAccepted() {
    let wide = String(repeating: "\\frac{a}{b}+", count: 200)
    #expect(wide.utf8.count <= MathTypesetter.maximumSourceBytes)
    #expect(MathTypesetter.isWithinTypesettingBudget(wide))
  }

  @Test("A formula longer than the byte cap is refused even when it is flat")
  func longFormulasAreRefused() {
    let flat = String(repeating: "x+", count: MathTypesetter.maximumSourceBytes)
    #expect(!MathTypesetter.isWithinTypesettingBudget(flat))
  }
}
