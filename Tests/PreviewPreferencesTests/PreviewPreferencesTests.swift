import Foundation
import PreviewPreferences
import Testing

@Suite("Preview preferences")
struct PreviewPreferencesTests {
  private let suiteName = "group.com.arcasiles.spacebar.tests.\(UUID().uuidString)"

  private func suite() -> UserDefaults {
    guard let defaults = UserDefaults(suiteName: suiteName) else {
      fatalError("could not open the test suite \(suiteName)")
    }
    return defaults
  }

  private func emptySuite() -> UserDefaults {
    let defaults = suite()
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
  }

  @Test("The signature is shown until somebody turns it off")
  func signatureDefaultsToOn() {
    let preferences = PreviewPreferences(defaults: emptySuite())
    #expect(preferences.showsSignature)
  }

  @Test("Turning the signature off outlives the object that wrote it")
  func turningTheSignatureOffPersists() {
    let preferences = PreviewPreferences(defaults: emptySuite())
    preferences.showsSignature = false

    let reopened = PreviewPreferences(defaults: suite())
    #expect(!reopened.showsSignature)
  }

  @Test("Turning it back on is stored the same way")
  func turningTheSignatureBackOnPersists() {
    let defaults = emptySuite()
    PreviewPreferences(defaults: defaults).showsSignature = false
    PreviewPreferences(defaults: defaults).showsSignature = true

    let reopened = PreviewPreferences(defaults: suite())
    #expect(reopened.showsSignature)
  }

  @Test("Both bundles name the same App Group, the one the entitlements declare")
  func theAppGroupIsOneName() {
    #expect(PreviewPreferences.appGroupIdentifier == "group.com.arcasiles.spacebar")
  }

  @Test("A store that cannot reach the App Group still answers, with the shipping default")
  func aStoreWithoutTheGroupStillAnswers() {
    let fallback = PreviewPreferences(defaults: nil)
    #expect(fallback.showsSignature)
  }
}
