import SyntaxHighlighting
import Testing

/// A grammar's query names its captures after a shared vocabulary, and this is the one place
/// that vocabulary becomes the product's roles. The mapping is what makes a new grammar work
/// without a new colour.
@Suite("Capture names")
struct TokenKindMappingTests {
  @Test(
    "A capture's root decides its kind",
    arguments: [
      ("keyword", TokenKind.keyword), ("keyword.function", .keyword), ("keyword.return", .keyword),
      ("type", .typeName), ("type.builtin", .typeName), ("constructor", .typeName),
      ("function", .functionName), ("function.call", .functionName),
      ("function.method", .functionName),
      ("variable", .variable), ("variable.parameter", .variable), ("parameter", .variable),
      ("property", .property), ("field", .property),
      ("string", .string), ("string.escape", .string), ("character", .string),
      ("number", .number), ("float", .number),
      ("constant", .constant), ("boolean", .constant),
      ("comment", .comment), ("comment.documentation", .comment), ("todo", .comment),
      ("punctuation.bracket", .punctuation), ("operator", .punctuation),
      ("delimiter", .punctuation),
      ("attribute", .attribute), ("decorator", .attribute), ("label", .attribute),
      ("tag", .tag), ("tag.delimiter", .tag),
    ]
  )
  func mapsTheSharedVocabulary(capture: String, kind: TokenKind) {
    #expect(TokenKindMapping.kind(forCapture: capture) == kind)
  }

  @Test("A directive is a keyword the compiler acts on first")
  func directivesAreKeywords() {
    #expect(TokenKindMapping.kind(forCapture: "preproc") == .keyword)
    #expect(TokenKindMapping.kind(forCapture: "include") == .keyword)
    #expect(TokenKindMapping.kind(forCapture: "define") == .keyword)
  }

  @Test("A capture with no role gets no colour rather than a guess")
  func leavesUnknownCapturesUncoloured() {
    #expect(TokenKindMapping.kind(forCapture: "none") == nil)
    #expect(TokenKindMapping.kind(forCapture: "embedded") == nil)
    #expect(TokenKindMapping.kind(forCapture: "error") == nil)
    #expect(TokenKindMapping.kind(forCapture: "spell") == nil)
  }

  @Test("Every kind has a role a grammar can reach")
  func everyKindIsReachable() {
    let vocabulary = [
      "keyword", "type", "function", "variable", "property", "constant", "number", "string",
      "comment", "punctuation", "attribute", "tag",
    ]
    let reached = Set(vocabulary.compactMap { TokenKindMapping.kind(forCapture: $0) })
    #expect(reached == Set(TokenKind.allCases))
  }
}
