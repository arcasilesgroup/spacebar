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

  @Test("A span that sits inside another is kept, and comes after it")
  func keepsANestedSpanAfterItsContainer() {
    // A string that holds an interpolation, or a call that holds its argument: the outer span
    // is painted first and the inner one over it, which is what makes the expression inside a
    // string read as code. Dropping the inner span was the old behaviour and painted
    // `${counts.size}` as string text.
    let nested = [
      Token(kind: .string, range: 0..<20),
      Token(kind: .variable, range: 5..<9),
      Token(kind: .punctuation, range: 9..<10),
    ]
    let normalized = Token.normalized(nested)
    #expect(normalized.map(\.kind) == [.string, .variable, .punctuation])
    #expect(normalized.map(\.range) == [0..<20, 5..<9, 9..<10])
  }

  @Test("Two spans that start together paint the longer one first")
  func longerSpanComesFirstAtTheSameStart() {
    let sameStart = [
      Token(kind: .variable, range: 0..<4),
      Token(kind: .functionName, range: 0..<12),
    ]
    #expect(Token.normalized(sameStart).map(\.kind) == [.functionName, .variable])
  }

  @Test("Two captures of the same span resolve to the more specific role, whatever the order")
  func theSpecificRoleWinsOnTheSameSpan() {
    // A grammar captures a function's name with a specific pattern and with its catch-all
    // `(identifier) @variable`, and the query cursor decides which arrives first. The role must
    // not depend on that: `countWords` was painted as a variable because the catch-all came
    // last and won.
    let catchAllFirst = [
      Token(kind: .variable, range: 0..<10),
      Token(kind: .functionName, range: 0..<10),
    ]
    let catchAllLast = [
      Token(kind: .functionName, range: 0..<10),
      Token(kind: .variable, range: 0..<10),
    ]
    // Both spans are kept and the renderer applies them in order, so the specific role has to
    // be the last one written over those characters for it to be the one a reader sees.
    #expect(Token.normalized(catchAllFirst).last?.kind == .functionName)
    #expect(Token.normalized(catchAllLast).last?.kind == .functionName)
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
