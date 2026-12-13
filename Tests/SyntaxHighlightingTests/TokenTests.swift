import SyntaxHighlighting
import Testing

@Suite("Tokens")
struct TokenTests {
  @Test("Normalising sorts spans by start")
  func sortsByStart() {
    let unsorted = [
      Token(kind: .comment, range: 10..<20),
      Token(kind: .keyword, range: 0..<7),
    ]
    #expect(Token.normalized(unsorted).map(\.kind) == [.keyword, .comment])
  }

  @Test("Normalising keeps the first of two overlapping spans")
  func keepsTheFirstOfOverlappingSpans() {
    let overlapping = [
      Token(kind: .keyword, range: 0..<7),
      Token(kind: .functionName, range: 3..<9),
      Token(kind: .variable, range: 20..<24),
    ]
    #expect(Token.normalized(overlapping).map(\.range) == [0..<7, 20..<24])
  }

  @Test("Normalising drops empty spans")
  func dropsEmptySpans() {
    let withEmpty = [
      Token(kind: .punctuation, range: 4..<4),
      Token(kind: .keyword, range: 0..<3),
    ]
    #expect(Token.normalized(withEmpty).map(\.kind) == [.keyword])
  }

  @Test("Normalising leaves an already ordered document untouched")
  func keepsAnOrderedDocumentAsItIs() {
    let ordered = [
      Token(kind: .keyword, range: 0..<3),
      Token(kind: .string, range: 4..<9),
      Token(kind: .comment, range: 10..<15),
    ]
    #expect(Token.normalized(ordered) == ordered)
  }
}
