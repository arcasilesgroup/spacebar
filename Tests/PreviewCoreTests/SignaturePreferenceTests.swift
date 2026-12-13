import Foundation
import Testing

@testable import PreviewCore

/// The one setting a preview obeys, and the answer an install gives before anybody touches it.
@Suite("Signature preference", .serialized)
struct SignaturePreferenceTests {
  /// A suite of the test's own, so a real App Group on this machine is never read or written.
  private static let suiteName = "com.arcasiles.spacebar.tests.signature"

  private func cleanSuite() throws -> UserDefaults {
    let suite = try #require(UserDefaults(suiteName: Self.suiteName))
    suite.removePersistentDomain(forName: Self.suiteName)
    return suite
  }

  @Test("An install nobody configured shows the signature")
  func untouchedMeansShown() throws {
    let suite = try cleanSuite()
    #expect(SignaturePreference(defaults: suite).isShown)
  }

  @Test("Turning it off is remembered, and turning it back on forgets nothing")
  func theAnswerIsRemembered() throws {
    let suite = try cleanSuite()
    let preference = SignaturePreference(defaults: suite)

    preference.setShown(false)
    #expect(!SignaturePreference(defaults: suite).isShown)

    preference.setShown(true)
    #expect(SignaturePreference(defaults: suite).isShown)
  }

  @Test("A process with no App Group reads the default instead of failing")
  func noGroupMeansTheDefault() {
    #expect(SignaturePreference(defaults: nil).isShown)
    SignaturePreference(defaults: nil).setShown(false)
  }

  @Test("The setting lives in the group both bundles are entitled to")
  func theSettingNamesItsGroup() {
    #expect(SignaturePreference.suiteName == "group.com.arcasiles.spacebar")
  }
}
