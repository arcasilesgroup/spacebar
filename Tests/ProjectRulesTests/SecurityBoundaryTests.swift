import Foundation
import Testing

/// Plan §2.7, rules 2 and 3: previewing a file cannot reach anything.
///
/// The binary is where the promise is really kept, so the `app` workflow checks the built
/// extension's linked libraries with `otool -L` and its undefined symbols with `nm -u`, and
/// `ArchitectureRuleTests` keeps a web engine or a network stack out of every module's import
/// list. What is left for this suite is the part a compiler cannot see: a bundle can ask the
/// system for a capability through its plist, and an exception written there is granted without
/// any code importing anything.
@Suite("No web view, no network")
struct SecurityBoundaryTests {
  @Test("Neither bundle asks the system for a transport-security exception")
  func noTransportSecurityException() throws {
    for path in ["QuickLookExtension/Info.plist", "HostApp/Info.plist"] {
      let plist = try RepositoryRoot.propertyList(at: path)
      #expect(plist["NSAppTransportSecurity"] == nil, "\(path) asks for one")
      #expect(plist["NSAllowsArbitraryLoads"] == nil, "\(path) asks for one")
    }
  }

  @Test("The extension declares itself view-based, so Quick Look renders what it draws")
  func extensionIsViewBased() throws {
    // A data-based preview returns HTML, and Quick Look renders that in a web view with
    // JavaScript and network access enabled: the one thing this product exists not to do.
    let plist = try RepositoryRoot.propertyList(at: "QuickLookExtension/Info.plist")
    let nsextension = try #require(plist["NSExtension"] as? [String: Any])
    let attributes = try #require(nsextension["NSExtensionAttributes"] as? [String: Any])
    #expect(attributes["QLIsDataBasedPreview"] as? Bool == false)
  }
}
