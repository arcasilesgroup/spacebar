// vendor-grammars fetches the tree-sitter grammars `Grammars/grammars.json` pins, unpacks the C
// that compiles into the extension, merges each grammar's highlight query with the grammars it
// inherits from, and writes the registry that `Grammars/registry.c` looks for.
//
// Why the sources are fetched rather than committed: one generated `parser.c` is several
// megabytes of table code, so the thirty-seven grammars the product ships are far past what a
// repository or a review can carry. Why they are pinned to a commit rather than a branch: a
// branch moves, and a query and the parser it was written for have to travel together or the
// highlighting breaks in a way no test wrote down.
//
//     swift run vendor-grammars
//     swift run vendor-grammars --clean
//
// It is idempotent: a checkout already at the pinned revision is reused, so a second run copies
// files and prints a summary without touching the network. `--clean` deletes the checkout cache
// and the unpacked grammars first, which is how a stale tree is repaired.

import Foundation
import GrammarManifest

let isCleaning = CommandLine.arguments.contains("--clean")

let manifest = try GrammarManifest.load(at: workspace.manifestURL)

/// Every name a query may inherit: a grammar's own name and the aliases it answers to.
var aliases: [String: String] = [:]
for grammar in manifest.grammars {
  aliases[grammar.name] = grammar.name
  for alias in grammar.aliases ?? [] { aliases[alias] = grammar.name }
}
let grammarByName = Dictionary(uniqueKeysWithValues: manifest.grammars.map { ($0.name, $0) })

if isCleaning {
  try removeIfPresent(workspace.checkoutFolder)
  for grammar in manifest.grammars {
    try removeIfPresent(workspace.vendorFolder.appending(path: grammar.name))
  }
  for generated in [
    "include", "grammars.generated.c", "queries.generated.c",
  ] {
    try removeIfPresent(workspace.vendorFolder.appending(path: generated))
  }
}

try Workspace.fileManager.createDirectory(
  at: workspace.checkoutFolder, withIntermediateDirectories: true)

// A grammar dropped from the manifest must leave: the C target compiles whatever it finds in
// `vendor/`, so a stale folder would keep an unwanted parser in the binary.
let wantedFolders = Set(manifest.grammars.map(\.name)).union(["include"])
for entry in (try? Workspace.fileManager.contentsOfDirectory(atPath: workspace.vendorFolder.path))
  ?? []
{
  guard !wantedFolders.contains(entry) else { continue }
  let path = workspace.vendorFolder.appending(path: entry)
  var isDirectory: ObjCBool = false
  guard Workspace.fileManager.fileExists(atPath: path.path, isDirectory: &isDirectory),
    isDirectory.boolValue
  else { continue }
  try removeIfPresent(path)
}

try SourceFetcher.vendorRuntimeHeaders(manifest.runtime)

let mergedQueries = try HighlightQueries.mergeAll(
  manifest, aliases: aliases, byName: grammarByName)

var outcomes: [GrammarVendoring.Outcome] = []
var rows: [GeneratedSources.ProvenanceRow] = []

for grammar in manifest.grammars {
  guard let merged = mergedQueries[grammar.name] else { continue }
  let outcome = try GrammarVendoring.vendor(grammar, query: merged)
  outcomes.append(outcome)

  let pinned = grammar.revision ?? grammar.asset?.sha256 ?? grammar.version
  let commit =
    grammar.revision == nil
    ? "[asset \(pinned.prefix(12))](\(grammar.repository)/releases/tag/\(grammar.version))"
    : "[\(pinned.prefix(12))](\(grammar.repository)/tree/\(pinned))"
  rows.append(
    GeneratedSources.ProvenanceRow(
      grammar: grammar,
      commit: commit,
      inherits: merged.inheritedFrom.isEmpty ? "—" : merged.inheritedFrom.joined(separator: ", ")
    ))

  let inherited =
    merged.inheritedFrom.isEmpty ? "" : " ← \(merged.inheritedFrom.joined(separator: ", "))"
  print(
    "  \(grammar.name): \(outcome.sourceCount) source files, "
      + "\(outcome.byteCount.formatted(.byteCount(style: .file)))\(inherited)")
}

try GeneratedSources.writeRegistry(manifest.grammars)
try GeneratedSources.writeQueries(
  manifest.grammars, merged: mergedQueries,
  injections: try HighlightQueries.injectionQueries(manifest))
try GeneratedSources.writeProvenance(rows)
try GeneratedSources.writeLicences(rows)

let totalBytes = outcomes.reduce(0) { $0 + $1.byteCount }
print(
  """

  Vendored \(outcomes.count) grammars, \(totalBytes.formatted(.byteCount(style: .file))) of C, \
  into Grammars/vendor.
  Next: `swift build` compiles them, and the app scheme builds the extension they live in.
  """)
