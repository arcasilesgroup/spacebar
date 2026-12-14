import Foundation

/// Turns a capture name from a highlight query into one of the product's token kinds.
///
/// Every tree-sitter grammar names its captures after the same rough vocabulary —
/// `@keyword`, `@string.special`, `@function.method` — because editors converged on it
/// before tree-sitter existed. The root of the name (everything before the first dot) picks
/// the kind, so a grammar that invents `@keyword.conditional` or `@string.escape` needs no
/// new code here: it lands on the colour its family already earned.
public enum TokenKindMapping {
  /// The kind a capture paints as, or nil when the capture carries no colour.
  public static func kind(forCapture capture: String) -> TokenKind? {
    guard let root = capture.split(separator: ".").first else { return nil }
    return kindByCaptureRoot[String(root)]
  }

  /// The families the shared capture vocabulary is divided into. Several roots map to one role
  /// on purpose: `constructor` is a type at a glance, `field` is a property, and a directive is
  /// a keyword the compiler acts on before the language reads it.
  private static let kindByCaptureRoot: [String: TokenKind] = [
    "keyword": .keyword,
    "type": .typeName,
    "constructor": .typeName,
    // A module name reads as the type it stands for: `Foundation.Date`.
    "namespace": .typeName,
    "module": .typeName,
    "package": .typeName,
    "function": .functionName,
    "method": .functionName,
    "macro": .functionName,
    "variable": .variable,
    "parameter": .variable,
    "property": .property,
    "field": .property,
    "constant": .constant,
    "boolean": .constant,
    "number": .number,
    "float": .number,
    "string": .string,
    "character": .string,
    "escape": .string,
    "comment": .comment,
    "documentation": .comment,
    "todo": .comment,
    "punctuation": .punctuation,
    "operator": .punctuation,
    "delimiter": .punctuation,
    "bracket": .punctuation,
    "attribute": .attribute,
    "decorator": .attribute,
    "label": .attribute,
    "tag": .tag,
    "preproc": .keyword,
    "preprocessor": .keyword,
    "define": .keyword,
    "include": .keyword,
    "directive": .keyword,
  ]
}
