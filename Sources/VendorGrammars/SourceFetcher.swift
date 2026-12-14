import Foundation
import GrammarManifest

/// Fetches each grammar's sources once per repository, and unpacks the C the build needs.
///
/// A pin is honoured in one of two ways: a commit, checked out shallowly — git verifies the
/// content it hands back, which a branch name never can — or a release asset, whose SHA-256 is
/// checked before anything is unpacked because a release asset can be replaced under its tag.
enum SourceFetcher {
  /// Where a grammar's parser and queries come from, unpacked once and reused by every grammar
  /// that shares the repository.
  static func materializeSources(for grammar: Grammar) throws -> URL {
    let destination = workspace.checkoutFolder.appending(path: grammar.sourceSlug)
    let marker = destination.appending(path: ".vendored-pin")

    if let vendored = try? String(contentsOf: marker, encoding: .utf8),
      vendored.trimmingCharacters(in: .whitespacesAndNewlines) == grammar.pin
    {
      return destination
    }

    try removeIfPresent(destination)
    try Workspace.fileManager.createDirectory(at: destination, withIntermediateDirectories: true)

    if let asset = grammar.asset {
      try unpackAsset(asset, into: destination)
    } else if grammar.generate == true {
      try checkoutThenGenerate(grammar, into: destination)
    } else {
      guard let revision = grammar.revision else {
        throw ToolFailure(description: "\(grammar.name): a grammar needs a revision or an asset")
      }
      try checkout(revision: revision, of: grammar.repository, into: destination)
    }

    try write("\(grammar.pin)\n", to: marker)
    return destination
  }

  /// The grammar-facing headers of the runtime the parsers are compiled against.
  ///
  /// A generated parser includes `tree_sitter/parser.h` with quotes, so a grammar that ships its
  /// own copy in `src/tree_sitter/` compiles with that one: it is the header its `parser.c` was
  /// generated against. The pinned runtime's copy is the fallback, for a grammar that ships none.
  static func vendorRuntimeHeaders(_ runtime: GrammarManifest.Runtime) throws {
    let destination = workspace.vendorFolder.appending(path: "include/tree_sitter")
    let checkoutFolder = workspace.checkoutFolder.appending(path: "tree-sitter--tree-sitter")
    let marker = checkoutFolder.appending(path: ".vendored-pin")

    if (try? String(contentsOf: marker, encoding: .utf8))?
      .trimmingCharacters(in: .whitespacesAndNewlines) != runtime.revision
    {
      try removeIfPresent(checkoutFolder)
      try Workspace.fileManager.createDirectory(
        at: checkoutFolder, withIntermediateDirectories: true)
      try checkout(revision: runtime.revision, of: runtime.repository, into: checkoutFolder)
      try write("\(runtime.revision)\n", to: marker)
    }

    // `parser.h` stands alone; `alloc.h` and `array.h` include `ts_assert.h` from beside them.
    for header in ["parser.h", "alloc.h", "array.h", "ts_assert.h"] {
      let source = checkoutFolder.appending(path: "lib/src/\(header)")
      guard Workspace.fileManager.fileExists(atPath: source.path) else {
        throw ToolFailure(description: "the tree-sitter runtime no longer ships lib/src/\(header)")
      }
      let target = destination.appending(path: header)
      try removeIfPresent(target)
      try Workspace.fileManager.createDirectory(
        at: destination, withIntermediateDirectories: true)
      try Workspace.fileManager.copyItem(at: source, to: target)
    }
  }

  /// Every C or C++ source or header under a grammar's `src/`, at whatever depth: a scanner
  /// sometimes includes a header from beside it, and the xml grammar's scanner reaches two
  /// folders up. A grammar's Node binding is skipped — it registers the grammar with a
  /// JavaScript runtime this product does not have.
  static func compileSources(in sourceDirectory: URL) throws -> [URL] {
    let compilable: Set<String> = ["c", "cc", "cpp", "h", "hh", "hpp"]
    guard
      let walker = Workspace.fileManager.enumerator(
        at: sourceDirectory, includingPropertiesForKeys: nil)
    else { return [] }

    var sources: [URL] = []
    for case let file as URL in walker {
      let name = file.lastPathComponent
      guard compilable.contains(file.pathExtension) else { continue }
      guard !name.hasPrefix("binding.") else { continue }
      guard name != "lib.c" else { continue }  // some grammars ship the runtime's amalgamation
      // Everything else is copied, including a grammar's own `src/tree_sitter/` header: the
      // header its `parser.c` was generated against is the one its `parser.c` compiles with,
      // because the field-map types were renamed in the runtime's header after most of these
      // grammars were generated while the struct they describe stayed the same.
      sources.append(file)
    }
    return sources.sorted { $0.path < $1.path }
  }

  /// Copies a folder's headers into a destination, keeping the shape they were checked out in
  /// so a relative `#include` means downstream what it meant upstream. Only what a compiler
  /// reads: the shared folders of a grammar also hold its build scripts, which are not input.
  static func copyWholeFolder(_ source: URL, to destination: URL) throws {
    let compilable: Set<String> = ["c", "cc", "cpp", "h", "hh", "hpp"]
    guard
      let walker = Workspace.fileManager.enumerator(at: source, includingPropertiesForKeys: nil)
    else { return }
    for case let file as URL in walker {
      guard compilable.contains(file.pathExtension) else { continue }
      let target = destination.appending(
        path: file.path.replacingOccurrences(of: source.path, with: ""))
      try Workspace.fileManager.createDirectory(
        at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
      try? removeIfPresent(target)
      try Workspace.fileManager.copyItem(at: file, to: target)
    }
  }

  /// The `#include` paths in a source that climb out of its own folder.
  static func escapingIncludes(in file: URL) throws -> [String] {
    guard let text = try? String(contentsOf: file, encoding: .utf8) else { return [] }
    var includes: [String] = []
    for line in text.split(separator: "\n") {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      guard trimmed.hasPrefix("#include"), let opening = trimmed.firstIndex(of: "\""),
        let closing = trimmed.lastIndex(of: "\""), opening < closing
      else { continue }
      let path = String(trimmed[trimmed.index(after: opening)..<closing])
      guard path.hasPrefix("..") else { continue }
      includes.append(path)
    }
    return includes
  }

  /// The tree-sitter CLI the regeneration uses. Pinned: a parser generated by a different CLI
  /// is a different parser, and the ABI it writes is the CLI's decision.
  static let treeSitterCLI = "0.25.10"

  /// Checks the grammar out and regenerates its parser from `grammar.js`.
  ///
  /// A grammar generated for an older runtime ships a `parser.c` that its own header no longer
  /// matches — the Protocol Buffers grammar does — so nothing compiles it against this runtime.
  /// The grammar's own `grammar.js` is still the source of truth, so the parser is rebuilt from
  /// it by the pinned CLI rather than patched or guessed.
  private static func checkoutThenGenerate(_ grammar: Grammar, into destination: URL) throws {
    guard let revision = grammar.revision else {
      throw ToolFailure(description: "\(grammar.name): a generated grammar needs a revision")
    }
    guard let expected = grammar.generatedSHA256, !expected.isEmpty else {
      throw ToolFailure(
        description: "\(grammar.name): a generated grammar needs the SHA-256 of what it generates")
    }
    try checkout(revision: revision, of: grammar.repository, into: destination)
    try run("npx", ["--yes", "tree-sitter-cli@\(treeSitterCLI)", "generate"], in: destination)
    for (path, digest) in expected.sorted(by: { $0.key < $1.key }) {
      let generated = try sha256(of: destination.appending(path: path))
      guard generated == digest else {
        throw ToolFailure(
          description: "\(grammar.name): \(path) has SHA-256 \(generated), and grammars.json "
            + "expects \(digest). A different tree-sitter CLI than \(treeSitterCLI) or a "
            + "different grammar.js produced it.")
      }
    }
  }

  /// The SHA-256 of a file, in lowercase hex.
  private static func sha256(of file: URL) throws -> String {
    try run("shasum", ["-a", "256", file.path]).split(separator: " ").first.map(String.init) ?? ""
  }

  /// A tarball of a generated parser, for a grammar whose repository commits only `grammar.js`.
  private static func unpackAsset(_ asset: Grammar.Asset, into destination: URL) throws {
    let download = workspace.checkoutFolder.appending(path: ".download")
    try Workspace.fileManager.createDirectory(at: download, withIntermediateDirectories: true)
    let archive = download.appending(path: "asset.tar.gz")
    try run("curl", ["--fail", "--silent", "--location", "--output", archive.path, asset.url])

    let digest = try sha256(of: archive)
    guard digest == asset.sha256 else {
      throw ToolFailure(
        description: "\(asset.url): expected SHA-256 \(asset.sha256), downloaded \(digest)")
    }

    try run("tar", ["-xzf", archive.path, "-C", destination.path])
    try removeIfPresent(download)
  }

  /// The shallow checkout of one commit.
  private static func checkout(revision: String, of repository: String, into destination: URL)
    throws
  {
    try run("git", ["init", "--quiet"], in: destination)
    try run("git", ["remote", "add", "origin", repository], in: destination)
    do {
      // GitHub serves any commit a ref reaches, so one shallow fetch is enough.
      try run("git", ["fetch", "--quiet", "--depth", "1", "origin", revision], in: destination)
    } catch {
      // A commit no branch or tag reaches needs its history; rare, slow, and the only way to
      // honour a pin exactly.
      try run("git", ["fetch", "--quiet", "origin", revision], in: destination)
    }
    try run("git", ["checkout", "--quiet", "--detach", "FETCH_HEAD"], in: destination)
  }
}
