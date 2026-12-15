import Foundation
import PreviewPreferences
import Testing

/// Plan §2.7, rule 1, as F4 amends it: the extension is entitled to the app sandbox and to the
/// App Group that carries the one preference the host app writes. One extra key would hand a
/// previewed document a capability the product promises it never has, and no reviewer would see
/// it in the code.
@Suite("Bundle entitlements")
struct ExtensionEntitlementsTests {
  private static let extensionPath = "QuickLookExtension/QuickLookExtension.entitlements"
  private static let hostPath = "HostApp/HostApp.entitlements"

  @Test("The extension declares the app sandbox, the shared App Group, and nothing else")
  func onlyTheSandboxAndTheSharedGroup() throws {
    let entitlements = try declaredEntitlements(at: Self.extensionPath)
    #expect(
      entitlements.keys.sorted() == [
        "com.apple.security.app-sandbox", "com.apple.security.application-groups",
      ])
    #expect(entitlements["com.apple.security.app-sandbox"] as? Bool == true)
    #expect(
      entitlements["com.apple.security.application-groups"] as? [String] == [
        PreviewPreferences.appGroupIdentifier
      ])
  }

  @Test("The host app declares the same App Group, so both processes read one store")
  func hostAppSharesTheSameGroup() throws {
    let entitlements = try declaredEntitlements(at: Self.hostPath)
    #expect(entitlements.keys.sorted() == ["com.apple.security.application-groups"])
    #expect(
      entitlements["com.apple.security.application-groups"] as? [String] == [
        PreviewPreferences.appGroupIdentifier
      ])
  }

  private func declaredEntitlements(at path: String) throws -> [String: Any] {
    let data = try Data(contentsOf: RepositoryRoot.url.appending(path: path))
    let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
    return try #require(plist as? [String: Any], "\(path) is not an entitlement dictionary")
  }
}
