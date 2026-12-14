import CryptoKit
import Foundation
import GrammarManifest
import PreviewCore
import Testing

/// The grammars are data: a manifest pins them, a script fetches them, and the Swift
/// catalogue names them. Three lists that must agree, and no mechanism other than these tests
/// makes them.
@Suite("Grammar manifest")
struct GrammarManifestTests {
  private static let manifest: GrammarManifest = {
    do {
      return try GrammarManifest.load(
        at: RepositoryRoot.url.appending(path: "Grammars/grammars.json"))
    } catch {
      fatalError("Grammars/grammars.json does not decode: \(error)")
    }
  }()

  @Test("Every grammar a language names is pinned in the manifest")
  func everyNamedGrammarIsPinned() {
    let pinned = Set(Self.manifest.grammars.map(\.name))
    for language in LanguageCatalog.languages {
      guard let grammar = language.grammar else { continue }
      #expect(pinned.contains(grammar), "\(language.id) names \(grammar), which is not pinned")
    }
  }

  @Test("Every pinned grammar colours a language")
  func everyPinnedGrammarIsUsed() {
    let named = Set(LanguageCatalog.languages.compactMap(\.grammar))
    for grammar in Self.manifest.grammars {
      #expect(named.contains(grammar.name), "\(grammar.name) is pinned but no language names it")
    }
  }

  @Test("Each grammar is pinned to one commit, or to one asset whose digest is recorded")
  func eachPinIsUnambiguous() {
    for grammar in Self.manifest.grammars {
      switch (grammar.revision, grammar.asset) {
      case (let revision?, let asset?):
        Issue.record(
          "\(grammar.name) has both a revision (\(revision)) and an asset (\(asset.url))")
      case (nil, nil):
        Issue.record("\(grammar.name) has neither a revision nor an asset")
      case (let revision?, nil):
        #expect(
          revision.count == 40 && revision.allSatisfy(\.isHexDigit),
          "\(grammar.name) pins \(revision), which is not a full commit hash")
      case (nil, let asset?):
        #expect(
          asset.sha256.count == 64 && asset.sha256.allSatisfy(\.isHexDigit),
          "\(grammar.name) carries no usable SHA-256")
        #expect(asset.url.hasPrefix("https://"), "\(grammar.name) fetches over plain HTTP")
      }
      #expect(grammar.repository.hasPrefix("https://github.com/"))
      #expect(!grammar.license.isEmpty)
    }
  }

  @Test("Each grammar says where its query lives: in its sources, or in this repository")
  func eachGrammarSaysWhereItsQueryIs() {
    for grammar in Self.manifest.grammars {
      let hasShippedQuery = grammar.queries?.isEmpty == false
      let hasLocalQuery = grammar.localQuery == true
      #expect(
        hasShippedQuery != hasLocalQuery,
        "\(grammar.name) must have exactly one query source, and has \(hasShippedQuery ? "both" : "neither")"
      )
    }
  }

  @Test("A grammar whose query this repository owns has the file it names")
  func localQueriesExist() {
    for grammar in Self.manifest.grammars where grammar.localQuery == true {
      #expect(
        RepositoryRoot.exists("Grammars/queries/\(grammar.name).scm"),
        "Grammars/queries/\(grammar.name).scm is missing")
    }
  }

  @Test("The runtime the grammars compile against is the one the package links")
  func runtimeMatchesTheLinkedPackage() throws {
    // A generated parser instantiates the runtime's own `TSLanguage`. Two versions of that
    // struct is not a warning the compiler gives, so the two pins are compared here.
    let resolved = try RepositoryRoot.contents(of: "Package.resolved")
    let pinnedTreeSitterVersion = try #require(
      Self.version(of: "tree-sitter", in: resolved),
      "Package.resolved pins no tree-sitter")
    let pinnedTreeSitterRevision = try #require(
      Self.revision(of: "tree-sitter", in: resolved), "Package.resolved pins no revision")

    #expect(Self.manifest.runtime.revision == pinnedTreeSitterRevision)
    #expect(Self.manifest.runtime.repository == "https://github.com/tree-sitter/tree-sitter")
    #expect(!pinnedTreeSitterVersion.isEmpty)
  }

  @Test(
    "A regenerated parser in the fetched tree is the one the manifest pins",
    .enabled(
      if: RepositoryRoot.exists("Grammars/vendor/proto"),
      "No grammars are vendored: run `swift run vendor-grammars`"))
  func regeneratedParsersMatchTheirDigests() throws {
    let generated = Self.manifest.grammars.filter { $0.generate == true }
    #expect(!generated.isEmpty)
    for grammar in generated {
      let digests = try #require(grammar.generatedSHA256, "\(grammar.name) pins no digests")
      for (path, expected) in digests {
        let file = RepositoryRoot.url.appending(path: "Grammars/vendor/\(grammar.name)/\(path)")
        let digest = SHA256.hash(data: try Data(contentsOf: file))
          .map { String(format: "%02x", $0) }.joined()
        #expect(digest == expected, "\(grammar.name)/\(path) is not the parser the manifest pins")
      }
    }
  }

  // MARK: - Package.resolved reading

  private static func revision(of package: String, in resolved: String) -> String? {
    pin(in: resolved, named: package).flatMap { $0["revision"] as? String }
  }

  static func version(of package: String, in resolved: String) -> String? {
    pin(in: resolved, named: package).flatMap { $0["version"] as? String }
  }

  private static func pin(in resolved: String, named name: String) -> [String: Any]? {
    guard let data = resolved.data(using: .utf8),
      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let pins = root["pins"] as? [[String: Any]]
    else {
      return nil
    }
    for pin in pins {
      guard let identity = pin["identity"] as? String, identity == name else { continue }
      return pin["state"] as? [String: Any]
    }
    return nil
  }
}
