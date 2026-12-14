import Foundation
import MarkdownParsing
import Testing

/// The extension reaches a file only through the types its `Info.plist` claims, and the host
/// app's `Info.plist` is what gives the rarer Markdown extensions a type at all. Both are read
/// as the property lists LaunchServices reads, and held to `MarkdownFileType`, so a dropped or
/// misspelled type fails here instead of in Finder.
///
/// The lists are shared with the code catalogue now, so each suite holds its own half of them:
/// this one that every Markdown type is claimed and the import beside it is intact, and
/// `TypeClaimParityTests` the same for the code, config and extensionless types.
@Suite("Markdown type claims")
struct MarkdownTypeClaimTests {
  @Test("The extension claims every Markdown type, the system's first")
  func theExtensionClaimsEveryMarkdownType() throws {
    let plist = try RepositoryRoot.propertyList(at: "QuickLookExtension/Info.plist")
    let extensionPoint = try #require(plist["NSExtension"] as? [String: Any])
    let attributes = try #require(extensionPoint["NSExtensionAttributes"] as? [String: Any])
    let claimed = try #require(attributes["QLSupportedContentTypes"] as? [String])
    let unclaimed = Set(MarkdownFileType.contentTypes).subtracting(claimed)
    #expect(unclaimed.isEmpty, "the extension does not claim \(unclaimed.sorted())")
    // The system's own type comes first among the Markdown ones: it is the one that resolves
    // before anything else is registered, so a reader looking for the default finds it there.
    let markdown = claimed.filter { MarkdownFileType.contentTypes.contains($0) }
    #expect(markdown.first == MarkdownFileType.systemType)
    #expect(Set(markdown) == Set(MarkdownFileType.contentTypes))
  }

  @Test("The host app imports one Markdown type for the extensions macOS does not know")
  func theHostAppImportsTheMarkdownType() throws {
    let plist = try RepositoryRoot.propertyList(at: "HostApp/Info.plist")
    let declarations = try #require(plist["UTImportedTypeDeclarations"] as? [[String: Any]])
    let declaration = try #require(
      declarations.first { $0["UTTypeIdentifier"] as? String == MarkdownFileType.importedType },
      "the host app no longer imports \(MarkdownFileType.importedType)")
    #expect(declaration["UTTypeIdentifier"] as? String == MarkdownFileType.importedType)
    #expect(
      declaration["UTTypeConformsTo"] as? [String] == ["net.daringfireball.markdown"])
    let tags = try #require(declaration["UTTypeTagSpecification"] as? [String: Any])
    let extensions = try #require(tags["public.filename-extension"] as? [String])
    #expect(Set(extensions) == MarkdownFileType.importedExtensions)
  }
}
