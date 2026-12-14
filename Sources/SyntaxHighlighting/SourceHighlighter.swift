import Foundation
import PreviewCore

/// Colours source text: the language's grammar parses it, the grammar's highlight query walks
/// the tree, and the spans whose capture names this product has a role for become tokens.
///
/// Kept apart from the grammar itself so a caller never has to hold a tree: `tokens` is the
/// whole surface, and everything expensive behind it is cached in `GrammarLibrary`.
public struct SourceHighlighter: Sendable {
  private let library: GrammarLibrary

  public init(library: GrammarLibrary = .shared) {
    self.library = library
  }

  /// The coloured spans of `text`, or none when the language has no grammar in this build.
  ///
  /// A range the grammar's injection query hands to another language — the script and the
  /// style of a page or a component — is coloured by that language's grammar, and its spans
  /// paint over the page's. One level deep: an injected script's own injections are not
  /// followed. A language this build does not carry leaves the range in the page's colours.
  public func tokens(in text: String, language: PreviewCore.Language) -> [Token] {
    guard let grammarName = language.grammar, let grammar = library.grammar(named: grammarName)
    else {
      return []
    }
    let page = grammar.highlight(text)
    var tokens = page.tokens
    let characters = text as NSString
    for injection in page.injections {
      guard let embedded = library.grammar(named: injection.grammarName) else { continue }
      let offset = injection.range.location
      let embeddedText = characters.substring(with: injection.range)
      for token in embedded.highlight(embeddedText).tokens {
        let range = (token.range.lowerBound + offset)..<(token.range.upperBound + offset)
        tokens.append(Token(kind: token.kind, range: range))
      }
    }
    return Token.normalized(tokens)
  }
}
