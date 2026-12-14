/// What a run of source text means, never which colour it takes.
///
/// A highlighter produces these; a theme answers with a colour. Keeping the meaning and the
/// colour apart is what lets light, dark and Increase Contrast come from the system instead
/// of from a palette we would have to maintain twice.
///
/// The set is deliberately small. Every kind here is a role a reader distinguishes while
/// scanning: this is a name the language reserved, this is a name I defined, this is text
/// that is not code. A language that wants a distinction this vocabulary does not have gets
/// the nearest role, because a preview read at a glance is placed faster with a few colours
/// than with a palette that grows a meaning at a time.
public enum TokenKind: String, Sendable, CaseIterable {
  /// `func`, `let`, `if`, `return`: what the language reserved for itself.
  case keyword
  /// A type or a constructor: `String`, `NSView`, `Result`.
  case typeName
  /// A function or method, declared or called.
  case functionName
  /// A local or parameter: a name the file itself defines.
  case variable
  /// A member reached through a dot, or a key: `name`, `title`, `user_id`.
  case property
  /// A literal that is neither a number nor a string: `true`, `nil`, `NULL`.
  case constant
  case number
  case string
  case comment
  /// Brackets, delimiters and operators: the code's punctuation, not its words.
  case punctuation
  /// A decorator, an annotation, a label: `@MainActor`, `#[derive]`, `public:`.
  case attribute
  /// A markup tag: `<div`, `</plist>`.
  case tag
}

extension TokenKind {
  /// How much a role says about a run of characters, for two captures that cover exactly the
  /// same span.
  ///
  /// Every grammar has a catch-all — `(identifier) @variable` — and the roles above it are the
  /// ones a reader actually looks for. When both capture the same characters the specific one
  /// is the one to trust; the order the query cursor happened to return them in is an accident
  /// of the parser, not a statement about the language. A key outranks a literal for the same
  /// reason: a YAML query captures every scalar as a string and then names the keys among them.
  var specificity: Int {
    switch self {
    case .variable: 0
    case .punctuation: 1
    case .string, .number, .constant: 2
    case .property: 3
    case .functionName: 4
    case .keyword: 5
    case .typeName: 6
    case .attribute: 7
    case .tag: 8
    case .comment: 9
    }
  }
}

/// One run of a document that a renderer paints as a unit.
///
/// The range is in **UTF-16 code units**, which is the unit an `NSAttributedString` is
/// indexed in, so the renderer can apply a token without converting anything. It is also the
/// unit tree-sitter reports when it parses UTF-16, which is how the highlighter feeds it
/// text: one coordinate system from parser to attribute, and no place for an off-by-one.
public struct Token: Sendable, Equatable {
  public let kind: TokenKind
  public let range: Range<Int>

  public init(kind: TokenKind, range: Range<Int>) {
    self.kind = kind
    self.range = range
  }

  /// Orders spans the way a renderer has to apply them: by start, and at the same start the
  /// longer span first, so an inner span comes after the outer one that contains it and paints
  /// over it.
  ///
  /// Nothing is dropped but an empty span. Two captures very often nest — the string that
  /// contains an interpolation, the call that contains its argument — and discarding the inner
  /// one paints a `${counts.size}` as string text instead of as code. The renderer applies the
  /// spans in this order, and an attribute written later wins over an earlier one for the
  /// characters the two share.
  public static func normalized(_ tokens: [Token]) -> [Token] {
    tokens
      .filter { !$0.range.isEmpty }
      .enumerated()
      .sorted { left, right in
        if left.element.range.lowerBound != right.element.range.lowerBound {
          return left.element.range.lowerBound < right.element.range.lowerBound
        }
        if left.element.range.count != right.element.range.count {
          return left.element.range.count > right.element.range.count
        }
        // Exactly the same characters from two captures: the more specific role is written
        // last so that it is the one left on screen, because a grammar says
        // `(identifier) @variable` for everything it has no better name for and the cursor's
        // arrival order says nothing about which capture is the better one.
        if left.element.kind.specificity != right.element.kind.specificity {
          return left.element.kind.specificity < right.element.kind.specificity
        }
        return left.offset < right.offset
      }
      .map(\.element)
  }
}
