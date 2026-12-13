/// What a run of source text means, never which colour it takes.
///
/// A highlighter produces these; a theme answers with a colour. Keeping the meaning and
/// the colour apart is what lets light, dark and Increase Contrast come from the system
/// instead of from a palette we would have to maintain twice.
public enum TokenKind: String, Sendable, CaseIterable {
  case keyword
  case type
  case functionName
  case variable
  case string
  case number
  case comment
  case punctuation
}

/// One run of a document that a renderer paints as a unit, in byte offsets from the start
/// of the text.
public struct Token: Sendable, Equatable {
  public let kind: TokenKind
  public let range: Range<Int>

  public init(kind: TokenKind, range: Range<Int>) {
    self.kind = kind
    self.range = range
  }

  /// Sorts by start and drops what a renderer cannot paint: empty spans, and every span
  /// that starts before the previously kept one ended.
  ///
  /// Two captures can nest or repeat in a grammar's query, and the same document must
  /// always paint the same way, so the earliest span wins and the rest is discarded in
  /// input order.
  public static func normalized(_ tokens: [Token]) -> [Token] {
    var kept: [Token] = []
    for token in tokens.sorted(by: { $0.range.lowerBound < $1.range.lowerBound }) {
      guard !token.range.isEmpty else { continue }
      guard token.range.lowerBound >= kept.last?.range.upperBound ?? 0 else { continue }
      kept.append(token)
    }
    return kept
  }
}
