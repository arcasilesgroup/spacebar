import Foundation
import GrammarManifest
import Testing

/// MIT and Apache-2.0 both require the notice to travel with the copy, and the copy here is an
/// app. The bundle's notices are generated from the manifest by `swift run vendor-grammars`, so
/// this suite holds the file to the grammars that are actually compiled in: a grammar added
/// later cannot ship without its licence, and the file cannot claim one that is not shipped.
@Suite("Third-party notices")
struct ThirdPartyNoticeTests {
  private static let manifest: GrammarManifest = {
    do {
      return try GrammarManifest.load(
        at: RepositoryRoot.url.appending(path: "Grammars/grammars.json"))
    } catch {
      fatalError("Grammars/grammars.json does not decode: \(error)")
    }
  }()

  private static let notices =
    (try? RepositoryRoot.contents(of: "Grammars/THIRD_PARTY_LICENSES"))
    ?? ""

  @Test("Every vendored grammar is named in the notices with its commit and licence")
  func everyGrammarIsNamed() {
    for grammar in Self.manifest.grammars {
      #expect(
        Self.notices.contains("(\(grammar.name)) \(grammar.version),"),
        "\(grammar.name) is not listed in THIRD_PARTY_LICENSES")
      #expect(
        Self.notices.contains(", \(grammar.license)\n"),
        "\(grammar.name) is listed without its licence identifier")
    }
  }

  @Test("The notices carry the text of each licence, not only its name")
  func everyLicenceTextIsIncluded() {
    // A header line names the grammar, its licence and its repository; each must have one, and
    // the file must be long enough to hold the texts rather than a list of names.
    for grammar in Self.manifest.grammars {
      #expect(
        Self.notices.contains("\(grammar.name) — \(grammar.license) — \(grammar.repository)"),
        "\(grammar.name) has no licence text in the notices")
    }
    #expect(Self.notices.count > 20_000, "the notices hold \(Self.notices.count) characters")
  }

  @Test(
    "The runtime and the binding the grammars run on carry their notices at the pinned versions",
    arguments: [("tree-sitter", "MIT"), ("swift-tree-sitter", "BSD-3-Clause")])
  func runtimePackagesAreNamed(identity: String, licence: String) throws {
    let resolved = try RepositoryRoot.contents(of: "Package.resolved")
    let version = GrammarManifestTests.version(of: identity, in: resolved) ?? "HEAD"
    let revision = try #require(GrammarManifestTests.revision(of: identity, in: resolved))
    #expect(
      Self.notices.contains("(\(identity)) \(version),"),
      "\(identity) \(version) is not listed in THIRD_PARTY_LICENSES")
    #expect(
      Self.notices.contains("[\(revision.prefix(12))]("),
      "\(identity) is listed without the commit it is pinned to")
    #expect(
      Self.notices.contains("\n\(identity) — \(licence) — "),
      "\(identity) has no \(licence) text in the notices")
  }
}
