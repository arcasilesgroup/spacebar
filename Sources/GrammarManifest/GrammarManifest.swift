import Foundation

/// `Grammars/grammars.json`, decoded: where every grammar comes from, what it is pinned to, and
/// where inside its sources the parser and the highlight query live.
///
/// This is a library rather than a detail of the tool that reads it because two things read it
/// — the tool that fetches the grammars, and the test that checks the Swift catalogue and the
/// manifest still name the same grammars — and a second copy of this model in the test is a
/// second definition of the same file.
public struct GrammarManifest: Decodable, Sendable {
  public let grammars: [Grammar]
  public let runtime: Runtime

  /// The tree-sitter runtime the grammars are compiled against. Its grammar-facing headers
  /// (`parser.h`, `alloc.h`, `array.h`) have to be the same version as the runtime the binary
  /// links, because a generated parser instantiates the runtime's own `TSLanguage`.
  public struct Runtime: Decodable, Sendable {
    public let repository: String
    public let revision: String
  }

  public static func load(at url: URL) throws -> GrammarManifest {
    try JSONDecoder().decode(GrammarManifest.self, from: Data(contentsOf: url))
  }
}

/// One grammar as the manifest describes it.
public struct Grammar: Decodable, Sendable {
  /// The name the Swift catalogue and the C registry both use: "rust", "c-sharp", "tsx".
  public let name: String
  /// What it highlights, for the provenance table the tool writes.
  public let summary: String
  public let repository: String
  /// The commit, never a branch. Nil when the sources come from a release asset.
  public let revision: String?
  /// The tag the revision came from, or "HEAD"; printed so a reader can compare with upstream.
  public let version: String
  /// SPDX identifier, copied into the provenance table.
  public let license: String
  /// The folder inside the sources holding `src/`; empty at the root.
  public let root: String
  /// The highlight query's path, or nil when the project owns the query.
  public let queries: String?
  /// Whether the query lives in this repository's `Grammars/queries/` instead.
  public let localQuery: Bool?
  /// Short names another grammar's query may use after `; inherits:`.
  public let aliases: [String]?
  /// Grammars whose highlight queries are merged in before this one's own, because the
  /// repository declares that relationship in `tree-sitter.json` rather than in a comment.
  public let inherits: [String]?
  /// A tarball of the generated parser, for a grammar that commits only `grammar.js`.
  public let asset: Asset?
  /// Whether the committed parser must be regenerated from `grammar.js` with the tree-sitter
  /// CLI: a grammar generated for an older runtime hands the compiler a header it no longer
  /// matches, and regenerating is the only way to compile it against this one.
  public let generate: Bool?
  /// The SHA-256 of each file the regeneration writes, by its path inside the sources. The CLI
  /// is pinned, but the parser it writes is what ships, so the output is pinned too: a
  /// different CLI or a different `grammar.js` fails the fetch instead of compiling in.
  public let generatedSHA256: [String: String]?

  public struct Asset: Decodable, Sendable {
    public let url: String
    public let sha256: String
  }

  /// The folder that holds the grammar's `src/`, relative to the source root.
  public var sourceDirectoryPath: String { root.isEmpty ? "src" : "\(root)/src" }

  /// The folder the sources are unpacked into. One per repository, so TypeScript and TSX — two
  /// grammars in one repository — cost one download.
  public var sourceSlug: String {
    let ownerAndName = repository.replacingOccurrences(of: "https://github.com/", with: "")
    return ownerAndName.replacingOccurrences(of: "/", with: "--")
  }

  /// The C function a compiled parser exposes, which the registry calls. tree-sitter's code
  /// generator turns every character that is not a letter or a digit into an underscore.
  public var entryPoint: String {
    "tree_sitter_" + name.map { $0.isLetter || $0.isNumber ? $0 : "_" }
  }

  /// The pin as one string, compared against the marker left in a checkout. A regenerated
  /// grammar's pin carries its output digests, so a checkout generated to other digests is
  /// regenerated rather than reused.
  public var pin: String {
    let source = revision ?? "asset:\(asset?.sha256 ?? "")"
    guard let generated = generatedSHA256 else { return source }
    let digests = generated.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }
    return ([source] + digests).joined(separator: " ")
  }
}
