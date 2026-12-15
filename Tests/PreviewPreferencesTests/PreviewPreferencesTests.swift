import Foundation
import PreviewPreferences
import Testing

@Suite("Preview preferences")
struct PreviewPreferencesTests {
  private let suiteName = "com.arcasiles.spacebar.tests.\(UUID().uuidString)"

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

  @Test("The shared domain is the host app's own bundle identifier")
  func thePreferenceDomainIsTheHostAppsOwn() {
    #expect(PreviewPreferences.preferenceDomain == "com.arcasiles.spacebar")
  }

  @Test("A store without the shared domain still answers, with the shipping default")
  func aStoreWithoutTheDomainStillAnswers() {
    let fallback = PreviewPreferences(defaults: nil)
    #expect(fallback.showsSignature)
  }
}
