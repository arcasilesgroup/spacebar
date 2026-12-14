import Foundation
import GrammarManifest

/// Copies one grammar's sources where the build expects them.
enum GrammarVendoring {
  struct Outcome {
    let grammar: Grammar
    let byteCount: Int
    let sourceCount: Int
  }

  /// Unpacks one grammar into `Grammars/vendor/<name>/`, keeping the shape the sources were
  /// checked out in — `vendor/<name>/<root>/src/…` — so a relative `#include` means here what
  /// it meant upstream. The merged highlight query is written beside them so a reader can see
  /// what the build actually says.
  static func vendor(_ grammar: Grammar, query: HighlightQueries.Merged) throws -> Outcome {
    let source = try SourceFetcher.materializeSources(for: grammar)
    let destination = workspace.vendorFolder.appending(path: grammar.name)
    try removeIfPresent(destination)
    try Workspace.fileManager.createDirectory(at: destination, withIntermediateDirectories: true)

    let sources = try SourceFetcher.compileSources(
      in: source.appending(path: grammar.sourceDirectoryPath))
    guard sources.contains(where: { $0.lastPathComponent == "parser.c" }) else {
      throw ToolFailure(
        description: "\(grammar.name): no parser.c under \(grammar.sourceDirectoryPath)")
    }

    var byteCount = 0
    var copiedFolders: Set<String> = []
    for file in sources {
      let relativePath = file.path.replacingOccurrences(of: source.path + "/", with: "")
      let target = destination.appending(path: relativePath)
      try Workspace.fileManager.createDirectory(
        at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
      try Workspace.fileManager.copyItem(at: file, to: target)
      byteCount +=
        (try Workspace.fileManager.attributesOfItem(atPath: file.path)[.size] as? Int) ?? 0

      // Several grammars keep a scanner shared between two generated parsers in a folder
      // beside them and reach it with `#include "../../common/scanner.h"`. The include is
      // resolved where the source sits, and the folder it lands in is copied to the same place
      // here, so the path keeps working without the manifest listing it.
      for include in try SourceFetcher.escapingIncludes(in: file) {
        let resolved = file.deletingLastPathComponent().appending(path: include).standardizedFileURL
        guard resolved.path.hasPrefix(source.path + "/") else { continue }
        let folder = resolved.deletingLastPathComponent().path
          .replacingOccurrences(of: source.path + "/", with: "")
        guard copiedFolders.insert(folder).inserted else { continue }
        try SourceFetcher.copyWholeFolder(
          source.appending(path: folder), to: destination.appending(path: folder))
      }
    }

    try write(query.text, to: workspace.queryFolder.appending(path: "\(grammar.name).scm"))

    // The licence travels with the code it covers, in a folder of its own so the C target
    // holds nothing but C.
    for candidate in ["LICENSE", "LICENSE.md", "LICENSE.txt", "COPYING"] {
      let licence = source.appending(path: candidate)
      guard Workspace.fileManager.fileExists(atPath: licence.path) else { continue }
      let target = workspace.licenceFolder.appending(path: "\(grammar.name)/LICENSE.txt")
      try Workspace.fileManager.createDirectory(
        at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
      try removeIfPresent(target)
      try Workspace.fileManager.copyItem(at: licence, to: target)
      break
    }

    return Outcome(grammar: grammar, byteCount: byteCount, sourceCount: sources.count)
  }
}
