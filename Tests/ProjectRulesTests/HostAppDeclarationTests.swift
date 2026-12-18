import Foundation
import Testing

/// What the host app promises macOS: its `Info.plist` opens the TypeScript files Quick Look
/// cannot hand to a preview extension and declares its Services entry, and its delegate quits
/// when the last window closes instead of lingering in the Dock.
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

  @Test("The Services entry names the preview service and takes files")
  func theServicesEntryDeclaresTheService() throws {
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
  }

  @Test("Closing the host app's last window quits the app")
  func closingTheLastWindowQuitsTheHostApp() throws {
    let source = try RepositoryRoot.contents(of: "HostApp/SpacebarApp.swift")
    let answer = try methodBody(
      in: source, named: "applicationShouldTerminateAfterLastWindowClosed")
    #expect(
      answer == "true",
      "AppDelegate must terminate after the last window closes instead of staying in the Dock")
  }

  @Test("The Services provider is ready before launch finishes, so a service can launch the app")
  func theServicesProviderIsReadyBeforeLaunchFinishes() throws {
    let source = try RepositoryRoot.contents(of: "HostApp/SpacebarApp.swift")
    let hook = try #require(
      source.range(of: "func applicationWillFinishLaunching("),
      "AppDelegate declares no applicationWillFinishLaunching")
    let launch = try #require(
      source.range(of: "func applicationDidFinishLaunching("),
      "AppDelegate declares no applicationDidFinishLaunching")
    let beforeLaunch = source[hook.lowerBound..<launch.lowerBound]
    #expect(beforeLaunch.contains("NSApp.servicesProvider = provider"))
  }

  /// The trimmed body of one method in the app delegate's source.
  private func methodBody(in source: String, named name: String) throws -> String {
    let signature = try #require(
      source.range(of: "func \(name)("), "AppDelegate does not implement \(name)")
    let afterSignature = source[signature.lowerBound...]
    let openBrace = try #require(afterSignature.firstIndex(of: "{"), "\(name) has no body")
    let closingBrace = try #require(
      afterSignature[openBrace...].firstIndex(of: "}"), "\(name) has no closing brace")
    return afterSignature[afterSignature.index(after: openBrace)..<closingBrace]
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
