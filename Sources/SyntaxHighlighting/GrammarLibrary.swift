import Foundation
import Grammars
import PreviewCore
import SwiftTreeSitter

/// A grammar with the query that colours it: the expensive half of highlighting, compiled
/// once and kept.
///
/// Only this file knows tree-sitter's own types, so the name `Language` means this product's
/// `PreviewCore.Language` everywhere else in the module and `SwiftTreeSitter.Language` here,
/// spelled out.
public final class CompiledGrammar: @unchecked Sendable {
  /// How long one file may take to parse. A hundred kilobytes of ordinary code parses in about
  /// twenty milliseconds; a second is two orders of magnitude past that, and anything slower is
  /// a shape the grammar cannot handle rather than a file somebody is waiting for.
  public static let maximumParseSeconds: TimeInterval = 1

  private let language: SwiftTreeSitter.Language
  private let query: Query
  private let injectionQuery: Query?

  init(language: SwiftTreeSitter.Language, query: Query, injectionQuery: Query?) {
    self.language = language
    self.query = query
    self.injectionQuery = injectionQuery
  }

  /// A range of a document written in another language: the inside of a `<script>` or a
  /// `<style>`. `grammarName` is the grammar the injection query names for it.
  struct Injection {
    let grammarName: String
    let range: NSRange
  }

  /// The spans of `text` in UTF-16 code units, not yet normalized, and the ranges another
  /// grammar has to colour.
  ///
  /// A preview is a glance, not an edit, so this is a one-shot path with no incremental
  /// reparse: the whole text arrives at once, the tree is thrown away after its tokens are
  /// taken, and the next file starts clean.
  func highlight(_ text: String) -> (tokens: [Token], injections: [Injection]) {
    let parser = Parser()
    guard (try? parser.setLanguage(language)) != nil else { return ([], []) }
    // Some grammars parse certain repeated shapes quadratically: a generated file, a templated
    // document, a dump. Size alone does not bound the time that takes, so the parse gets a
    // deadline and a file that misses it is painted monospaced — the same fallback the colouring
    // budget gives an oversized file, and never a preview that makes Quick Look wait.
    parser.timeout = Self.maximumParseSeconds
    guard let tree = parser.parse(text) else { return ([], []) }

    // Predicates such as `#match?` are resolved, because a query without them paints
    // letters at random: half the grammars decide "this identifier is a constant" with a
    // regular expression over the text.
    //
    // The text provider is built on an `NSString` rather than on the `String` itself. Asking
    // a `String` for the characters at an `NSRange` converts an offset into a
    // `String.Index`, and that conversion walks the string from its start: per capture, over
    // a hundred kilobytes, it is quadratic, and it cost a real file sixty milliseconds
    // instead of the twenty this takes.
    let characters = text as NSString
    let context = Predicate.Context(textProvider: { range, _ in
      characters.substring(with: range)
    })
    // A query without predicates needs no resolution pass at all, and half of these grammars
    // have none.
    let matches =
      query.hasPredicates
      ? AnySequence(query.execute(in: tree).resolve(with: context))
      : AnySequence(query.execute(in: tree))
    var tokens: [Token] = []
    tokens.reserveCapacity(characters.length / 4)
    for match in matches {
      for capture in match.captures {
        guard let name = capture.name, let kind = TokenKindMapping.kind(forCapture: name) else {
          continue
        }
        tokens.append(
          Token(kind: kind, range: capture.node.range.lowerBound..<capture.node.range.upperBound))
      }
    }

    var injections: [Injection] = []
    if let injectionQuery {
      for match in injectionQuery.execute(in: tree).resolve(with: context) {
        guard let grammarName = match.metadata["injection.language"],
          let content = match.captures(named: "injection.content").first
        else { continue }
        injections.append(Injection(grammarName: grammarName, range: content.node.range))
      }
    }
    return (tokens, injections)
  }
}

/// Where the grammars compiled into this binary are found, and where their queries are
/// compiled once and kept.
///
/// Two facts shape this: compiling a query is the expensive part of highlighting — parsing a
/// `.scm` of tens of kilobytes — so it happens once per grammar per process and never on a
/// document again; and the grammars live in C, behind `Grammars/registry.c`, which is why
/// they are asked for by name and can be absent. A build that never ran
/// `swift run vendor-grammars` has no grammars at all, and then every language paints as
/// monospaced text rather than failing.
public final class GrammarLibrary: @unchecked Sendable {
  public static let shared = GrammarLibrary()

  /// The grammars this build carries. Empty in a clone that has not vendored any.
  public let vendoredNames: Set<String>

  // The compile-once cache. The lock is the whole of the concurrency story: a preview may be
  // asked for on more than one thread, and compiling the same query twice would cost a frame.
  // Everything stored under it is immutable afterwards, so a reader never blocks on more than
  // a dictionary lookup.
  private let lock = NSLock()
  private var cache: [String: CompiledGrammar] = [:]
  private var failureReasons: [String: String] = [:]

  public init(grammarNames: Set<String>? = nil) {
    self.vendoredNames = grammarNames ?? Self.namesFromRegistry()
  }

  /// Whether this build carries the grammar a language names.
  public func hasGrammar(named name: String) -> Bool {
    vendoredNames.contains(name)
  }

  /// The grammar and its compiled query, or nil when this build does not carry it.
  public func grammar(named name: String) -> CompiledGrammar? {
    // A library serves what it says it carries: with `grammarNames: []` it is the state of a
    // clone that has not fetched anything, even if the binary happens to link the parsers.
    guard vendoredNames.contains(name) else { return nil }
    lock.lock()
    defer { lock.unlock() }
    if let cached = cache[name] { return cached }
    guard let compiled = compile(named: name) else { return nil }
    cache[name] = compiled
    return compiled
  }

  /// Why a grammar could not be loaded, for a failing test to say out loud. Nil when it
  /// loaded, and nil when it was never asked for.
  public func failureReason(named name: String) -> String? {
    // Asking compiles the grammar on first use, which is what records the reason.
    _ = grammar(named: name)
    lock.lock()
    defer { lock.unlock() }
    return failureReasons[name]
  }

  private func compile(named name: String) -> CompiledGrammar? {
    let reason: String
    guard let rawLanguage = spacebar_grammar(name) else {
      failureReasons[name] = "the registry has no grammar called \(name)"
      return nil
    }
    guard let querySource = spacebar_highlight_query(name) else {
      failureReasons[name] = "the build carries no highlight query for \(name)"
      return nil
    }
    let language = SwiftTreeSitter.Language(rawLanguage)
    guard
      language.ABIVersion >= SwiftTreeSitter.Language.minimumCompatibleVersion,
      language.ABIVersion <= SwiftTreeSitter.Language.version
    else {
      let supported = SwiftTreeSitter.Language.minimumCompatibleVersion
      let newest = SwiftTreeSitter.Language.version
      reason = "ABI \(language.ABIVersion) is outside the runtime's \(supported)...\(newest)"
      failureReasons[name] = reason
      return nil
    }
    let query: Query
    do {
      query = try Query(language: language, data: Data(String(cString: querySource).utf8))
    } catch {
      failureReasons[name] = "its highlight query does not compile: \(error)"
      return nil
    }
    var injectionQuery: Query?
    if let injectionSource = spacebar_injection_query(name) {
      do {
        injectionQuery = try Query(
          language: language, data: Data(String(cString: injectionSource).utf8))
      } catch {
        failureReasons[name] = "its injection query does not compile: \(error)"
        return nil
      }
    }
    return CompiledGrammar(language: language, query: query, injectionQuery: injectionQuery)
  }

  private static func namesFromRegistry() -> Set<String> {
    var count = 0
    guard let names = spacebar_grammar_names(&count), count > 0 else { return [] }
    return Set((0..<count).compactMap { names[$0].map(String.init(cString:)) })
  }
}
