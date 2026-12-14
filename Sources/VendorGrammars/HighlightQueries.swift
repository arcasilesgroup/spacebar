import Foundation
import GrammarManifest

/// Reads a grammar's highlight query and merges in the queries it inherits.
///
/// A language that is a superset of another — TypeScript of JavaScript, C++ of C — keeps only
/// its own patterns in `queries/highlights.scm` and declares the shared half somewhere else:
/// in `tree-sitter.json` for the repositories that use it, which the runtime does not read, or
/// in a `; inherits: js` comment, which it does not read either. Both are resolved here, into
/// one query per grammar, parents first so that the child's own patterns come last and win.
enum HighlightQueries {
  /// One grammar's query, ready to compile, and what it was assembled from.
  struct Merged {
    let text: String
    let inheritedFrom: [String]
  }

  /// Every grammar's merged query by name, so a query that inherits from one that also
  /// inherits is assembled once and a grammar that two children share is not read twice.
  static func mergeAll(
    _ manifest: GrammarManifest, aliases: [String: String], byName: [String: Grammar]
  ) throws -> [String: Merged] {
    var resolved: [String: Merged] = [:]
    for grammar in manifest.grammars {
      _ = try merge(
        grammar, aliases: aliases, byName: byName, resolved: &resolved, inProgress: [])
    }
    return resolved
  }

  /// The query a grammar compiles, with everything it inherits spliced in ahead of it.
  ///
  /// `inProgress` is the cycle guard: a query that (directly or through a chain) inherited
  /// itself would otherwise recurse until the stack ends the run. A grammar already in
  /// `resolved` is reused rather than skipped, which is what keeps a parent that some earlier
  /// grammar already needed from silently disappearing out of a later child's query.
  private static func merge(
    _ grammar: Grammar, aliases: [String: String], byName: [String: Grammar],
    resolved: inout [String: Merged], inProgress: Set<String>
  ) throws -> Merged {
    if let already = resolved[grammar.name] { return already }
    guard !inProgress.contains(grammar.name) else { return Merged(text: "", inheritedFrom: []) }

    let own = try ownQuery(of: grammar)
    var merged = ""
    var inherited: [String] = []
    var seen: Set<String> = []

    for name in parentNames(of: grammar, own: own, aliases: aliases)
    where seen.insert(name).inserted {
      guard name != grammar.name, let parent = byName[name] else { continue }
      let fromParent = try merge(
        parent, aliases: aliases, byName: byName, resolved: &resolved,
        inProgress: inProgress.union([grammar.name]))
      merged += fromParent.text + "\n"
      inherited += fromParent.inheritedFrom
      inherited.append(name)
    }

    let complete = Merged(text: merged + own, inheritedFrom: inherited)
    resolved[grammar.name] = complete
    return complete
  }

  /// The grammars a grammar's query is written on top of: the manifest's `inherits` list, then
  /// whatever the query's own `; inherits:` comment names.
  private static func parentNames(
    of grammar: Grammar, own: String, aliases: [String: String]
  ) -> [String] {
    var names: [String] = (grammar.inherits ?? []).compactMap { aliases[$0] ?? $0 }
    for line in own.split(separator: "\n", omittingEmptySubsequences: false) {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      guard trimmed.hasPrefix(";"), let range = trimmed.range(of: "inherits:") else { continue }
      for alias in trimmed[range.upperBound...].split(separator: ",") {
        let name = alias.trimmingCharacters(in: .whitespaces)
        if let resolvedName = aliases[name] { names.append(resolvedName) }
      }
      break
    }
    return names
  }

  /// The project's injection queries by grammar name, for the grammars that have one.
  static func injectionQueries(_ manifest: GrammarManifest) throws -> [String: String] {
    var queries: [String: String] = [:]
    for grammar in manifest.grammars {
      let url = workspace.grammarsFolder.appending(path: "queries/injections/\(grammar.name).scm")
      guard Workspace.fileManager.fileExists(atPath: url.path) else { continue }
      queries[grammar.name] = try String(contentsOf: url, encoding: .utf8)
    }
    return queries
  }

  /// The query as the grammar ships it, or the project's own when the grammar ships none.
  private static func ownQuery(of grammar: Grammar) throws -> String {
    if grammar.localQuery == true {
      let local = workspace.grammarsFolder.appending(path: "queries/\(grammar.name).scm")
      guard Workspace.fileManager.fileExists(atPath: local.path) else {
        throw ToolFailure(
          description:
            "\(grammar.name): grammars.json asks for Grammars/queries/\(grammar.name).scm, which does not exist"
        )
      }
      return try String(contentsOf: local, encoding: .utf8)
    }

    let source = try SourceFetcher.materializeSources(for: grammar)
    guard let queries = grammar.queries else {
      throw ToolFailure(description: "\(grammar.name): a grammar needs a query or localQuery")
    }
    let path = source.appending(path: queries)
    guard Workspace.fileManager.fileExists(atPath: path.path) else {
      throw ToolFailure(description: "\(grammar.name): \(queries) is not in the sources")
    }
    return try String(contentsOf: path, encoding: .utf8)
  }
}
