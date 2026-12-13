import Foundation
import Testing

/// Plan §2.7, rule 1: the extension is entitled to the app sandbox and to nothing else.
/// One extra key would hand a previewed document a capability the product promises it never
/// has, and no reviewer would see it in the code.
@Suite("Extension entitlements")
struct ExtensionEntitlementsTests {
  private static let path = "QuickLookExtension/QuickLookExtension.entitlements"

  @Test("The extension declares the app sandbox and no other entitlement")
  func onlyTheSandbox() throws {
    let entitlements = try declaredEntitlements()
    #expect(entitlements.keys.sorted() == ["com.apple.security.app-sandbox"])
    #expect(entitlements["com.apple.security.app-sandbox"] as? Bool == true)
  }

  @Test("No entitlement grants the network or file access outside the previewed file")
  func noNetworkOrExtraFileAccess() throws {
    let keys = try declaredEntitlements().keys
    let forbidden = keys.filter {
      $0.contains("network") || $0.contains("files.user-selected")
        || $0.contains("temporary-exception")
    }
    #expect(
      forbidden.isEmpty, "the extension asked for \(forbidden.sorted().joined(separator: ", "))")
  }

  private func declaredEntitlements() throws -> [String: Any] {
    let data = try Data(contentsOf: RepositoryRoot.url.appending(path: Self.path))
    let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
    return try #require(plist as? [String: Any], "\(Self.path) is not an entitlement dictionary")
  }
}
