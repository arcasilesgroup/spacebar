import Testing

@testable import PreviewRendering

/// The bound that keeps a formula from spending the preview's stack inside the typesetter.
/// It is a pure function of the source, so it is tested where no typesetting fonts exist.
///
/// The depths expected here are read off SwiftMath's parser, `MTMathListBuilder.buildInternal`:
/// it calls itself once for a `{`, an argument, a `\sqrt[` degree, a `\left`, a `\begin`, an
/// `\over` and the cell of a table it opens around `&` or `\\` outside any other table, and
/// twice for `^{` and `_{` (the script, then its group).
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
      "\\sqrt[3]{x} + \\xrightarrow[below]{above} + \\bigl( \\hat{x} \\bigr)",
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

  @Test("A sum of two hundred fractions is wide, not deep, and is accepted")
  func wideFormulasAreAccepted() {
    let sum = String(repeating: "\\frac{a}{b}+", count: 200)
    #expect(MathTypesetter.isWithinTypesettingBudget(sum))
  }

  @Test("A 12 by 12 matrix is accepted")
  func largeMatricesAreAccepted() {
    let rows = (1...12).map { row in
      (1...12).map { column in "a_{\(row)\(column)}" }.joined(separator: " & ")
    }
    let matrix = "\\begin{pmatrix}" + rows.joined(separator: " \\\\ ") + "\\end{pmatrix}"
    #expect(MathTypesetter.isWithinTypesettingBudget(matrix))
  }

  @Test(
    "Every kind of nesting is counted exactly: up to the limit is accepted, one level more is not",
    arguments: [
      ("{", 1), ("{]", 1), ("\\frac", 1), ("\\frac a", 1), ("\\sqrt", 1), ("\\sqrt[", 1),
      ("\\hat", 1), ("\\left(", 1), ("\\begin{matrix}", 1), ("a\\over ", 1), ("x^{", 2),
      ("x_{", 2),
    ])
  func nestingIsMeasuredPerKind(opener: String, levelsPerOpener: Int) {
    let openersAtTheLimit = MathTypesetter.maximumNesting / levelsPerOpener
    let atTheLimit = String(repeating: opener, count: openersAtTheLimit) + "x"
    let pastTheLimit = String(repeating: opener, count: openersAtTheLimit + 1) + "x"
    #expect(MathTypesetter.isWithinTypesettingBudget(atTheLimit))
    #expect(!MathTypesetter.isWithinTypesettingBudget(pastTheLimit))
  }

  @Test(
    "Nesting the typesetter would recurse into is refused, whatever closes between the openers",
    arguments: [
      ("{]", 2048), ("\\frac{a}", 510), ("\\frac a", 585), ("\\sqrt", 255),
      ("\\left(\\right]{", 300), ("{", 300_000), ("\\frac", 300_000), ("\\left(", 300_000),
    ])
  func deepFormulasAreRefused(opener: String, count: Int) {
    #expect(!MathTypesetter.isWithinTypesettingBudget(String(repeating: opener, count: count)))
  }

  @Test(
    "A table opened around & keeps the calls under it open, whatever ] or \\right follows",
    arguments: [("\\sqrt[", "]", 120), ("\\left(", "\\right)", 60)])
  func implicitTablesDoNotHideNesting(opener: String, closer: String, closerCount: Int) {
    let opened = String(repeating: opener, count: 60)
    let latex = opened + "a&" + String(repeating: closer, count: closerCount) + opened + "x"
    #expect(latex.utf8.count <= MathTypesetter.maximumSourceBytes)
    #expect(!MathTypesetter.isWithinTypesettingBudget(latex))
  }

  @Test(
    "A formula split by & or \\\\ outside any environment is accepted",
    arguments: ["a &= b \\\\ c &= d", "x & y & z"])
  func implicitTablesAreAccepted(latex: String) {
    #expect(MathTypesetter.isWithinTypesettingBudget(latex))
  }

  @Test("The scan stops one level past the limit, so no formula makes it walk a deeper stack")
  func scanningStopsPastTheLimit() {
    let latex = String(repeating: "{", count: 8191) + String(repeating: "&", count: 8192)
    #expect(latex.utf8.count <= MathTypesetter.maximumSourceBytes)
    let level = FormulaNesting.deepestLevel(of: latex, upTo: MathTypesetter.maximumNesting)
    #expect(level == MathTypesetter.maximumNesting + 1)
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
