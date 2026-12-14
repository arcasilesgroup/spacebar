import Foundation
import MarkdownParsing
import PreviewCore
import Testing

/// The content types a preview answers to live in three places that have to agree: the Swift
/// catalogue, the extension's `Info.plist` (what Quick Look may hand it) and the host app's
/// `Info.plist` (the types another application declares, imported so their names resolve).
///
/// They are three because Apple reads the plists and the tests read the catalogue, and there
/// is no build step between them. These tests are that step.
@Suite("Content type claims")
struct TypeClaimParityTests {
  private static let extensionInfoPlist = "QuickLookExtension/Info.plist"
  private static let hostInfoPlist = "HostApp/Info.plist"

  @Test("The extension claims exactly the types the catalogue claims")
  func extensionClaimsMatchTheCatalogue() throws {
    let plist = try RepositoryRoot.propertyList(at: Self.extensionInfoPlist)
    let nsextension = try #require(plist["NSExtension"] as? [String: Any])
    let attributes = try #require(nsextension["NSExtensionAttributes"] as? [String: Any])
    let claimed = try #require(
      attributes["QLSupportedContentTypes"] as? [String],
      "\(Self.extensionInfoPlist) lists no content types")

    // The list is the union of this catalogue and the Markdown one, each held to it by its own
    // suite. The Markdown types come first, in the order that puts the system's own type ahead
    // of the ones applications export, and the code catalogue follows, sorted.
    let expected = ContentTypeCatalogue.claimedIdentifiers
    let traceable = Set(expected).union(MarkdownFileType.contentTypes)
    let missing = traceable.subtracting(claimed)
    #expect(missing.isEmpty, "the plist does not claim: \(missing.sorted())")
    let untraced = Set(claimed).subtracting(traceable)
    #expect(untraced.isEmpty, "the plist claims what no catalogue lists: \(untraced.sorted())")
    let codeHalf = claimed.filter { expected.contains($0) }
    #expect(codeHalf == codeHalf.sorted(), "the code types are no longer sorted")
    #expect(Set(claimed).count == claimed.count, "the plist repeats a type")
  }

  @Test("The host app imports exactly the types another application declares")
  func importedTypesMatchTheCatalogue() throws {
    let plist = try RepositoryRoot.propertyList(at: Self.hostInfoPlist)
    let declarations = try #require(
      plist["UTImportedTypeDeclarations"] as? [[String: Any]],
      "\(Self.hostInfoPlist) imports no type")

    let declared = Set(declarations.compactMap { $0["UTTypeIdentifier"] as? String })
    let expected = ContentTypeCatalogue.importedIdentifiers.union([MarkdownFileType.importedType])
    let missing = expected.subtracting(declared)
    #expect(missing.isEmpty, "the host app no longer imports: \(missing.sorted())")
    let untraced = declared.subtracting(expected)
    #expect(untraced.isEmpty, "the host app imports what no catalogue lists: \(untraced.sorted())")
    #expect(declarations.count == declared.count, "a type is imported twice")
  }

  @Test("Each import declares the extensions the catalogue says it covers")
  func importsDeclareTheirExtensions() throws {
    let plist = try RepositoryRoot.propertyList(at: Self.hostInfoPlist)
    let declarations = try #require(plist["UTImportedTypeDeclarations"] as? [[String: Any]])

    for declaration in declarations {
      let identifier = try #require(declaration["UTTypeIdentifier"] as? String)
      let tags = try #require(declaration["UTTypeTagSpecification"] as? [String: Any])
      // The Markdown type carries its own extensions and its own test; every other import is
      // this catalogue's to declare.
      guard let expected = ContentTypeCatalogue.importedTypeExtensions[identifier] else { continue }
      let extensions = try #require(tags["public.filename-extension"] as? [String])
      #expect(Set(extensions) == Set(expected), "\(identifier) declares \(extensions)")
      #expect(!(declaration["UTTypeConformsTo"] as? [String] ?? []).isEmpty)
    }
  }

  @Test("The host app imports `public.toml` with the `cfg` tag, so a `.cfg` arrives without Xcode")
  func cfgIsImportedWithTOML() throws {
    // Only Xcode declares `public.toml` with a `cfg` tag. Without it a `setup.cfg` would get a
    // dynamic type that the extension does not claim, and Quick Look would never ask it.
    let plist = try RepositoryRoot.propertyList(at: Self.hostInfoPlist)
    let declarations = try #require(plist["UTImportedTypeDeclarations"] as? [[String: Any]])
    let toml = try #require(
      declarations.first { $0["UTTypeIdentifier"] as? String == "public.toml" })
    let tags = try #require(toml["UTTypeTagSpecification"] as? [String: Any])
    let extensions = try #require(tags["public.filename-extension"] as? [String])
    #expect(extensions.contains("cfg"))

    let extensionPlist = try RepositoryRoot.propertyList(at: Self.extensionInfoPlist)
    let nsextension = try #require(extensionPlist["NSExtension"] as? [String: Any])
    let attributes = try #require(nsextension["NSExtensionAttributes"] as? [String: Any])
    let claimed = try #require(attributes["QLSupportedContentTypes"] as? [String])
    #expect(claimed.contains("public.toml"), "the import would lead to a type nothing claims")
  }

  @Test("The product declares no type of its own, so removing it leaves no trace")
  func noExportedTypes() throws {
    // An exported type renames the file type of every matching file on the machine, and
    // LaunchServices keeps the declaration after the application is deleted. The measured
    // dynamic identifiers are what macOS already assigns, so a claim on those reaches the
    // same files without changing anything.
    let plist = try RepositoryRoot.propertyList(at: Self.hostInfoPlist)
    #expect(plist["UTExportedTypeDeclarations"] == nil)
  }
}
