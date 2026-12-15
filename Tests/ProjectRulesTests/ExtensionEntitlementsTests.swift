import Foundation
import PreviewPreferences
import Testing

/// Plan §2.7, rule 1, as F4 amends it: the extension is entitled to the app sandbox and to
/// read-only access to the one preference domain the host app writes. One extra key would hand a
/// previewed document a capability the product promises it never has, and no reviewer would see
/// it in the code.
@Suite("Bundle entitlements")
struct ExtensionEntitlementsTests {
  private static let path = "QuickLookExtension/QuickLookExtension.entitlements"

  @Test(
    "The extension declares the app sandbox, read-only access to one preference domain, and nothing else"
  )
  func onlyTheSandboxAndTheSharedPreference() throws {
    let entitlements = try declaredEntitlements()
    #expect(
      entitlements.keys.sorted() == [
        "com.apple.security.app-sandbox",
        "com.apple.security.temporary-exception.shared-preference.read-only",
      ])
    #expect(entitlements["com.apple.security.app-sandbox"] as? Bool == true)
    #expect(
      entitlements["com.apple.security.temporary-exception.shared-preference.read-only"]
        as? [String] == [PreviewPreferences.preferenceDomain])
  }

  @Test(
    "The host app owns its preference domain through its bundle identifier, with no entitlement file"
  )
  func theHostAppNeedsNoEntitlementsFile() {
    #expect(!RepositoryRoot.exists("HostApp/HostApp.entitlements"))
    #expect(
      (try? RepositoryRoot.contents(of: "project.yml"))?.contains(
        "PRODUCT_BUNDLE_IDENTIFIER: \(PreviewPreferences.preferenceDomain)") == true)
  }

  private func declaredEntitlements() throws -> [String: Any] {
    let data = try Data(contentsOf: RepositoryRoot.url.appending(path: Self.path))
    let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
    return try #require(plist as? [String: Any], "\(Self.path) is not an entitlement dictionary")
  }
}
