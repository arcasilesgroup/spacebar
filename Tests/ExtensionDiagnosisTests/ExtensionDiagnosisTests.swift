import Foundation
import Testing

@testable import ExtensionDiagnosis

@Suite("Extension diagnosis")
struct ExtensionDiagnosisTests {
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

  private static let appleNotes = InstalledExtension(
    bundleIdentifier: "com.apple.Notes.QuickLookExtension",
    path:
      "/System/Applications/Notes.app/Contents/PlugIns/com.apple.Notes.QuickLookExtension.appex",
    isEnabled: true,
    displayName: "Notes",
    contentTypes: ["net.daringfireball.markdown"])

  private static let diagnoser = ExtensionDiagnoser(
    claimedContentTypes: ["net.daringfireball.markdown", "public.toml", "public.data"])

  // MARK: - pluginkit

  @Test("A pluginkit line yields its identifier, version, path and switch state")
  func parsesEveryColumnOfAPluginkitLine() {
    let qlMarkdown =
      "+    org.sbarex.QLMarkdown.QLExtension(1.5.7)"
      + "\t010B6712-1978-453C-8A6F-C717342ABF45\t2026-12-11 16:45:32 +0000"
      + "\t/Applications/QLMarkdown.app/Contents/PlugIns/Markdown QL Extension.appex"
    let notes =
      "     com.apple.Notes.QuickLookExtension(4.13)"
      + "\tA183749A-B7C8-54FB-9FC1-17BF288814D6\t2026-08-28 16:01:32 +0000"
      + "\t/System/Applications/Notes.app/Contents/PlugIns/com.apple.Notes.QuickLookExtension.appex"
    let disabled =
      "-    com.example.Disabled(1.0)"
      + "\t00000000-0000-0000-0000-000000000000\t2026-11-01 10:00:00 +0000"
      + "\t/Applications/Disabled.app/Contents/PlugIns/Off.appex"
    let output = [qlMarkdown, notes, disabled, "(3 plug-ins)"].joined(separator: "\n")
    let entries = PluginKitOutput.parse(output)
    #expect(entries.count == 3)
    #expect(entries[0].bundleIdentifier == "org.sbarex.QLMarkdown.QLExtension")
    #expect(entries[0].version == "1.5.7")
    #expect(entries[0].isEnabled)
    #expect(
      entries[0].path == "/Applications/QLMarkdown.app/Contents/PlugIns/Markdown QL Extension.appex"
    )
    #expect(entries[1].bundleIdentifier == "com.apple.Notes.QuickLookExtension")
    #expect(entries[1].isEnabled)
    #expect(!entries[2].isEnabled)
  }

  @Test("A line without an extension, a count, is not an extension")
  func skipsNonExtensionLines() {
    #expect(PluginKitOutput.parse("(19 plug-ins)").isEmpty)
    #expect(PluginKitOutput.parse("").isEmpty)
  }

  // MARK: - Info.plist

  @Test("An extension bundle's own Info.plist says which types it claims and what it is called")
  func readsTypesAndNameFromAnExtensionBundle() throws {
    let extensionPath = try makeExtensionBundle(
      displayName: "QLMarkdown Preview Extension",
      contentTypes: ["net.daringfireball.markdown", "public.markdown"])
    defer { try? FileManager.default.removeItem(atPath: extensionPath) }

    #expect(
      ExtensionPlist.contentTypes(atExtensionPath: extensionPath) == [
        "net.daringfireball.markdown", "public.markdown",
      ])
    #expect(
      ExtensionPlist.displayName(atExtensionPath: extensionPath) == "QLMarkdown Preview Extension")
    #expect(ExtensionPlist.contentTypes(atExtensionPath: extensionPath + "-missing").isEmpty)
  }

  // MARK: - Diagnosis

  @Test("With our extension on and no other previewer, Quick Look is ready")
  func activeWhenOursIsEnabledAlone() {
    let diagnosis = Self.diagnoser.diagnose([Self.ours])
    #expect(diagnosis.status == .active)
    #expect(diagnosis.competitors.isEmpty)
  }

  @Test("An enabled previewer claiming the same type covers ours, and is named")
  func coveredByAnotherEnabledPreviewer() {
    let diagnosis = Self.diagnoser.diagnose([Self.ours, Self.qlMarkdown])
    guard case .covered(let covered) = diagnosis.status else {
      Issue.record("expected covered, got \(diagnosis.status)")
      return
    }
    #expect(covered == diagnosis.competitors)
    #expect(diagnosis.competitors.count == 1)
    #expect(diagnosis.competitors[0].bundleIdentifier == "org.sbarex.QLMarkdown.QLExtension")
    #expect(diagnosis.competitors[0].name == "QLMarkdown")
    #expect(diagnosis.competitors[0].overlappingContentTypes == ["net.daringfireball.markdown"])
  }

  @Test("Apple's own previewers are never reported as a choice to turn off")
  func applePreviewersAreNotCompetitors() {
    #expect(Self.diagnoser.diagnose([Self.ours, Self.appleNotes]).status == .active)
  }

  @Test("A disabled competitor lets our extension be the one that answers")
  func disabledCompetitorIsNotCovering() {
    let disabled = InstalledExtension(
      bundleIdentifier: Self.qlMarkdown.bundleIdentifier,
      path: Self.qlMarkdown.path,
      isEnabled: false,
      displayName: "QLMarkdown",
      contentTypes: Self.qlMarkdown.contentTypes)
    #expect(Self.diagnoser.diagnose([Self.ours, disabled]).status == .active)
  }

  @Test("A previewer claiming types we do not claim does not cover us")
  func unrelatedCompetitorIsNotCovering() {
    let other = InstalledExtension(
      bundleIdentifier: "com.example.Other",
      path: "/Applications/Other.app/Contents/PlugIns/Other.appex",
      isEnabled: true,
      displayName: "Other",
      contentTypes: ["public.audio"])
    #expect(Self.diagnoser.diagnose([Self.ours, other]).status == .active)
  }

  @Test("Our extension switched off is disabled, not missing")
  func disabledWhenOursIsRegisteredButOff() {
    let off = InstalledExtension(
      bundleIdentifier: Self.ours.bundleIdentifier,
      path: Self.ours.path,
      isEnabled: false,
      displayName: "Spacebar",
      contentTypes: Self.ours.contentTypes)
    let diagnosis = Self.diagnoser.diagnose([off])
    #expect(diagnosis.status == .disabled)
    #expect(diagnosis.extensionPath == Self.ours.path)
  }

  @Test("An extension the system has never seen is not registered")
  func notRegisteredWhenOursIsAbsent() {
    let diagnosis = Self.diagnoser.diagnose([Self.qlMarkdown])
    #expect(diagnosis.status == .notRegistered)
    #expect(diagnosis.extensionPath == nil)
  }

  // MARK: - Fixes

  @Test("Each fix is the one pluginkit invocation that changes that switch")
  func fixesAreTheCommandsThatChangeEachSwitch() {
    #expect(
      PluginKitAction.enable(bundleIdentifier: "com.arcasiles.spacebar.preview") == [
        "-e", "use", "-i", "com.arcasiles.spacebar.preview",
      ])
    #expect(
      PluginKitAction.disable(bundleIdentifier: "org.sbarex.QLMarkdown.QLExtension") == [
        "-e", "ignore", "-i", "org.sbarex.QLMarkdown.QLExtension",
      ])
    #expect(
      PluginKitAction.register(
        extensionPath: "/Applications/Spacebar.app/Contents/PlugIns/SpacebarPreview.appex") == [
          "-a", "/Applications/Spacebar.app/Contents/PlugIns/SpacebarPreview.appex",
        ])
    #expect(PluginKitAction.list == ["-m", "-p", "com.apple.quicklook.preview", "-v"])
  }

  @Test("A command that exits non-zero is a failure, and a successful one gives its output")
  func aNonZeroExitIsAFailure() {
    #expect(QuickLookExtensions.run([], executablePath: "/usr/bin/false") == nil)
    #expect(QuickLookExtensions.run(["applied"], executablePath: "/bin/echo") == "applied\n")
  }

  @Test("A previewer is named after its application, not its inner extension bundle")
  func competitorTakesItsHostApplicationsName() {
    #expect(
      InstalledExtension.hostAppName(
        fromExtensionPath:
          "/Applications/QLMarkdown.app/Contents/PlugIns/Markdown QL Extension.appex")
        == "QLMarkdown")
    #expect(InstalledExtension.hostAppName(fromExtensionPath: nil) == nil)
  }

  @Test("The claimed types are the extension's own list: code, Markdown and public.data")
  func claimsAreTheExtensionsOwnList() {
    #expect(QuickLookClaims.contentTypes.contains("net.daringfireball.markdown"))
    #expect(QuickLookClaims.contentTypes.contains("public.toml"))
    #expect(QuickLookClaims.contentTypes.contains("public.data"))
    #expect(QuickLookClaims.contentTypes.contains("com.microsoft.typescript"))
    #expect(!QuickLookClaims.contentTypes.contains("public.html"))
  }

  // MARK: - Install location and registration advice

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

  private func makeExtensionBundle(displayName: String, contentTypes: [String]) throws -> String {
    let root = FileManager.default.temporaryDirectory
      .appending(path: "extension-\(UUID().uuidString)")
      .appending(path: "Contents")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let plist: [String: Any] = [
      "CFBundleDisplayName": displayName,
      "NSExtension": [
        "NSExtensionPointIdentifier": "com.apple.quicklook.preview",
        "NSExtensionAttributes": ["QLSupportedContentTypes": contentTypes],
      ],
    ]
    let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
    try data.write(to: root.appending(path: "Info.plist"))
    return root.deletingLastPathComponent().path
  }
}
