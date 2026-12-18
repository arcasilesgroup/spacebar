import Foundation
import Testing

@testable import ExtensionDiagnosis

@Suite("Install location and registration advice")
struct InstallLocationAdviceTests {
  private static let ours = InstalledExtension(
    bundleIdentifier: "com.arcasiles.spacebar.preview",
    version: "0.1.0",
    path: "/Applications/Spacebar.app/Contents/PlugIns/SpacebarPreview.appex",
    isEnabled: true,
    displayName: "Spacebar",
    contentTypes: ["net.daringfireball.markdown", "public.toml", "public.data"])

  private static let qlMarkdown = InstalledExtension(
    bundleIdentifier: "org.sbarex.QLMarkdown.QLExtension",
    version: "1.5.7",
    path: "/Applications/QLMarkdown.app/Contents/PlugIns/Markdown QL Extension.appex",
    isEnabled: true,
    displayName: "QLMarkdown",
    contentTypes: ["net.daringfireball.markdown", "public.markdown"])

  private static let diagnoser = ExtensionDiagnoser(
    claimedContentTypes: ["net.daringfireball.markdown", "public.toml", "public.data"])

  @Test("An app in an Applications folder is installed where a person keeps it")
  func applicationsFoldersAreTheInstalledLocation() {
    #expect(AppInstallLocation(path: "/Applications/Spacebar.app").kind == .applications)
    #expect(
      AppInstallLocation(path: "/Users/someone/Applications/Spacebar.app").kind == .applications)
    #expect(AppInstallLocation(path: "/System/Applications/Notes.app").kind == .applications)
  }

  @Test("A Homebrew prefix is recognised by its opt, Cellar and Caskroom paths")
  func homebrewPrefixesAreRecognised() {
    for path in [
      "/opt/homebrew/opt/spacebar/Spacebar.app",
      "/opt/homebrew/Cellar/spacebar/0.1.1/Spacebar.app",
      "/usr/local/Cellar/spacebar/0.1.0/Spacebar.app",
      "/usr/local/opt/spacebar/Spacebar.app",
    ] {
      let location = AppInstallLocation(path: path)
      #expect(location.kind == .homebrewPrefix, "\(path) was \(location.kind)")
    }
  }

  @Test("A build folder, download or temporary copy is elsewhere, and no path is unknown")
  func otherLocationsAreElsewhere() {
    #expect(
      AppInstallLocation(path: "/tmp/build/Build/Products/Release/Spacebar.app").kind
        == .elsewhere)
    #expect(AppInstallLocation(path: "/Users/someone/Downloads/Spacebar.app").kind == .elsewhere)
    #expect(AppInstallLocation(path: nil).kind == .unknown)
    #expect(AppInstallLocation(path: "").kind == .unknown)
  }

  @Test("Not registered from a Homebrew prefix names that path and the copy to Applications")
  func homebrewNotRegisteredGivesTheApplicationsFix() throws {
    let path = "/opt/homebrew/Cellar/spacebar/0.1.0/Spacebar.app"
    let diagnosis = Self.diagnoser.diagnose([Self.qlMarkdown], appPath: path)
    #expect(diagnosis.status == .notRegistered)
    #expect(diagnosis.appLocation.kind == .homebrewPrefix)
    let advice = try #require(diagnosis.registrationAdvice)
    #expect(advice.suggestsCopyToApplications)
    #expect(advice.detail.contains(path))
    #expect(advice.detail.contains("/Applications"))
    #expect(advice.detail.contains("Register Extension"))
  }

  @Test("Not registered from a build folder names the folder and the same copy")
  func elsewhereNotRegisteredGivesTheApplicationsFix() throws {
    let path =
      "/Users/someone/Library/Developer/Xcode/DerivedData/Spacebar/Build/Products/Debug/Spacebar.app"
    let diagnosis = Self.diagnoser.diagnose([], appPath: path)
    let advice = try #require(diagnosis.registrationAdvice)
    #expect(advice.suggestsCopyToApplications)
    #expect(advice.detail.contains(path))
    #expect(advice.detail.contains("/Applications"))
    #expect(advice.detail.contains("Register Extension"))
  }

  @Test("Not registered without a location still asks for registration and names Applications")
  func unknownNotRegisteredGivesRegistrationAdvice() throws {
    let diagnosis = Self.diagnoser.diagnose([])
    let advice = try #require(diagnosis.registrationAdvice)
    #expect(!advice.suggestsCopyToApplications)
    #expect(advice.detail.contains("/Applications"))
    #expect(advice.detail.contains("Register Extension"))
  }

  @Test("Not registered from Applications asks only for the registration step")
  func applicationsNotRegisteredAsksToRegister() throws {
    let diagnosis = Self.diagnoser.diagnose([], appPath: "/Applications/Spacebar.app")
    #expect(diagnosis.status == .notRegistered)
    let advice = try #require(diagnosis.registrationAdvice)
    #expect(!advice.suggestsCopyToApplications)
    #expect(advice.detail.contains("Register Extension"))
    #expect(!advice.detail.contains("/opt/homebrew"))
  }

  @Test("An active, disabled or covered diagnosis gives no registration advice")
  func workingOrDifferentStatesHaveNoRegistrationAdvice() {
    let homebrew = "/opt/homebrew/opt/spacebar/Spacebar.app"
    #expect(Self.diagnoser.diagnose([Self.ours], appPath: homebrew).registrationAdvice == nil)
    let off = InstalledExtension(
      bundleIdentifier: Self.ours.bundleIdentifier, path: Self.ours.path, isEnabled: false,
      displayName: "Spacebar", contentTypes: Self.ours.contentTypes)
    #expect(Self.diagnoser.diagnose([off], appPath: homebrew).registrationAdvice == nil)
    #expect(
      Self.diagnoser.diagnose([Self.ours, Self.qlMarkdown], appPath: homebrew).registrationAdvice
        == nil)
  }
}
