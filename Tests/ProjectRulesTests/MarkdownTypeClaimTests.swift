import Foundation
import MarkdownParsing
import Testing

/// The extension reaches a file only through the types its `Info.plist` claims, and the host
/// app's `Info.plist` is what gives the rarer Markdown extensions a type at all. Both are read
/// as the property lists LaunchServices reads, and held to `MarkdownFileType`, so a dropped or
/// misspelled type fails here instead of in Finder.
@Suite("Markdown type claims")
struct MarkdownTypeClaimTests {
  @Test("The extension claims every Markdown type, the system's first")
  func theExtensionClaimsEveryMarkdownType() throws {
    let plist = try propertyList(at: "QuickLookExtension/Info.plist")
    let extensionPoint = try #require(plist["NSExtension"] as? [String: Any])
    let attributes = try #require(extensionPoint["NSExtensionAttributes"] as? [String: Any])
    let claimed = try #require(attributes["QLSupportedContentTypes"] as? [String])
    #expect(claimed.first == "net.daringfireball.markdown")
    let unclaimed = Set(MarkdownFileType.contentTypes).subtracting(claimed)
    #expect(unclaimed.isEmpty, "the extension does not claim \(unclaimed.sorted())")
  }

  @Test("The host app imports one Markdown type for the extensions macOS does not know")
  func theHostAppImportsTheMarkdownType() throws {
    let plist = try propertyList(at: "HostApp/Info.plist")
    let declarations = try #require(plist["UTImportedTypeDeclarations"] as? [[String: Any]])
    #expect(declarations.count == 1)
    let declaration = try #require(declarations.first)
    #expect(declaration["UTTypeIdentifier"] as? String == MarkdownFileType.importedType)
    #expect(
      declaration["UTTypeConformsTo"] as? [String] == ["net.daringfireball.markdown"])
    let tags = try #require(declaration["UTTypeTagSpecification"] as? [String: Any])
    let extensions = try #require(tags["public.filename-extension"] as? [String])
    #expect(Set(extensions) == MarkdownFileType.importedExtensions)
  }

  private func propertyList(at path: String) throws -> [String: Any] {
    let data = try Data(contentsOf: RepositoryRoot.url.appending(path: path))
    let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
    return try #require(plist as? [String: Any], "\(path) is not a dictionary")
  }
}
