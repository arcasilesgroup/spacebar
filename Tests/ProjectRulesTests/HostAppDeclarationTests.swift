import Foundation
import Testing

/// What the host app's `Info.plist` promises macOS: it opens the TypeScript files Quick Look
/// cannot hand to a preview extension, and its Services entry exists under the selector the app
/// registers.
@Suite("Host app declarations")
struct HostAppDeclarationTests {
  private static let hostPlist = "HostApp/Info.plist"

  @Test("The app opens the two video types macOS gives `.ts` and `.mts`, as an alternate")
  func theAppOpensTypeScriptAsAnAlternate() throws {
    let plist = try RepositoryRoot.propertyList(at: Self.hostPlist)
    let documentTypes = try #require(plist["CFBundleDocumentTypes"] as? [[String: Any]])
    let typeScript = try #require(
      documentTypes.first {
        ($0["LSItemContentTypes"] as? [String] ?? []).contains("public.mpeg-2-transport-stream")
      },
      "no document type claims .ts")
    #expect(typeScript["LSHandlerRank"] as? String == "Alternate")
    #expect(typeScript["CFBundleTypeRole"] as? String == "Viewer")
    let types = try #require(typeScript["LSItemContentTypes"] as? [String])
    #expect(types.contains("public.avchd-mpeg-2-transport-stream"), ".mts is not opened")
  }

  @Test("The Services entry names the selector the app registers, and takes files")
  func theServicesEntryMatchesTheProvider() throws {
    let plist = try RepositoryRoot.propertyList(at: Self.hostPlist)
    let services = try #require(plist["NSServices"] as? [[String: Any]])
    let service = try #require(services.first)
    let message = try #require(service["NSMessage"] as? String)
    let menuItem = try #require(service["NSMenuItem"] as? [String: Any])
    let title = try #require(menuItem["default"] as? String)
    #expect(message == "previewWithArcasiles")
    #expect(title == "Preview with Arcasiles…")
    #expect(service["NSPortName"] as? String == "Spacebar")
    #expect(service["NSSendFileTypes"] as? [String] == ["public.item"])

    let provider = try RepositoryRoot.contents(of: "HostApp/PreviewServiceProvider.swift")
    #expect(
      provider.contains("func \(message)("),
      "Info.plist names \(message) but the provider does not implement it")
  }
}
