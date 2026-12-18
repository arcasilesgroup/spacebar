import Foundation
import MarkdownParsing
import PreviewCore

/// The types this product's extension answers to, the union the extension's `Info.plist` is
/// held to: every claimed code and configuration type, and every Markdown type.
public enum QuickLookClaims {
  public static let contentTypes: Set<String> = Set(ContentTypeCatalogue.claimedIdentifiers)
    .union(MarkdownFileType.contentTypes)
}

/// Another previewer that answers to a file this product also previews.
public struct CompetingExtension: Sendable, Equatable, Identifiable {
  public let bundleIdentifier: String
  public let name: String
  public let overlappingContentTypes: [String]

  public var id: String { bundleIdentifier }

  public init(bundleIdentifier: String, name: String, overlappingContentTypes: [String]) {
    self.bundleIdentifier = bundleIdentifier
    self.name = name
    self.overlappingContentTypes = overlappingContentTypes
  }
}

/// Where the running host app lives, and what macOS does with the preview extension inside it.
///
/// PlugInKit registers the extension of the app bundle LaunchServices has opened, not of every
/// copy that happens to sit on disk: a copy in `/Applications` is the stable install a person
/// keeps, a Homebrew prefix is a symlink into a versioned Cellar folder that each upgrade
/// replaces, and any other folder is a build or a download the person has yet to copy.
public struct AppInstallLocation: Sendable, Equatable {
  public enum Kind: Sendable, Equatable {
    /// `/Applications`, `/System/Applications` or `~/Applications`, where a person keeps the app.
    case applications
    /// A Homebrew prefix (`/opt/homebrew/...` or `/usr/local/Cellar/...`), replaced on upgrade.
    case homebrewPrefix
    /// A build folder, a download folder, a mounted disk image or a temporary directory.
    case elsewhere
    /// The caller did not say where the running app lives.
    case unknown
  }

  public let path: String?
  public let kind: Kind

  public init(path: String?) {
    self.path = path
    self.kind = Self.kind(for: path)
  }

  private static func kind(for path: String?) -> Kind {
    guard let path, !path.isEmpty else { return .unknown }
    if isUnderApplications(URL(filePath: path).pathComponents) { return .applications }
    if isUnderHomebrew(path) { return .homebrewPrefix }
    return .elsewhere
  }

  /// The three Applications folders macOS gives a person: `/Applications`, the system's own
  /// `/System/Applications` and `~/Applications`. A folder that merely shares the name is not.
  private static func isUnderApplications(_ components: [String]) -> Bool {
    guard let index = components.firstIndex(of: "Applications") else { return false }
    switch index {
    case 1: return true
    case 2: return components[1] == "System"
    case 3: return components[1] == "Users"
    default: return false
    }
  }

  private static func isUnderHomebrew(_ path: String) -> Bool {
    if path.contains("/Cellar/") || path.contains("/Caskroom/") { return true }
    return path.hasPrefix("/opt/homebrew/") || path.hasPrefix("/usr/local/opt/")
      || path.hasPrefix("/usr/local/Homebrew/")
  }
}

/// The next step the host app gives a person whose preview extension macOS does not list yet.
public struct RegistrationAdvice: Sendable, Equatable {
  public let title: String
  public let detail: String
  /// True when the running copy's location is the obstacle, so copying it to `/Applications`
  /// and opening it there is the durable fix; the onboarding also offers to show it in Finder.
  public let suggestsCopyToApplications: Bool

  public init(title: String, detail: String, suggestsCopyToApplications: Bool) {
    self.title = title
    self.detail = detail
    self.suggestsCopyToApplications = suggestsCopyToApplications
  }
}

/// What the host app's onboarding tells a person about their previewer.
public struct ExtensionDiagnosis: Sendable, Equatable {
  public enum Status: Sendable, Equatable {
    /// The extension is registered, enabled, and no other previewer covers its files.
    case active
    /// The extension is registered but switched off.
    case disabled
    /// The system does not know the extension yet: the app has not registered it.
    case notRegistered
    /// Another enabled previewer claims some of the same content types.
    case covered([CompetingExtension])
  }

  public let status: Status
  public let extensionPath: String?
  public let appLocation: AppInstallLocation

  /// Every previewer that overlaps, empty when the status is not `.covered`.
  public var competitors: [CompetingExtension] {
    guard case .covered(let competitors) = status else { return [] }
    return competitors
  }

  /// What to tell a person to get the extension registered; nil when a missing registration is
  /// not what stands in the way.
  public var registrationAdvice: RegistrationAdvice? {
    guard status == .notRegistered else { return nil }
    switch appLocation.kind {
    case .applications:
      return RegistrationAdvice(
        title: "The preview extension is not registered yet",
        detail:
          "Click Register Extension to register the extension built into this app, then check "
          + "again. If it still does not appear, turn Spacebar on in Extension Settings.",
        suggestsCopyToApplications: false)
    case .homebrewPrefix:
      let location = appLocation.path ?? "a Homebrew prefix"
      return RegistrationAdvice(
        title: "The preview extension is not registered from Homebrew's folder",
        detail:
          "This copy runs from \(location), a Homebrew prefix that each upgrade replaces. "
          + "Copy Spacebar.app to /Applications and open it once there, leaving this copy in "
          + "place, then check again; or click Register Extension to register this copy as it "
          + "stands.",
        suggestsCopyToApplications: true)
    case .elsewhere:
      let location = appLocation.path ?? "another folder"
      return RegistrationAdvice(
        title: "The preview extension is not registered yet",
        detail:
          "This copy runs from \(location), where macOS does not scan for a Quick Look "
          + "extension automatically, so this copy is not registered yet. Copy Spacebar.app "
          + "to /Applications and open it once there, leaving this copy in place, then check "
          + "again; or click Register Extension to register this copy as it stands.",
        suggestsCopyToApplications: true)
    case .unknown:
      return RegistrationAdvice(
        title: "The preview extension is not registered yet",
        detail:
          "Click Register Extension to register the extension built into this app, then check "
          + "again. If Spacebar runs from a build folder, a Homebrew prefix or a download "
          + "folder, copy it to /Applications and open it once there, leaving the original in "
          + "place.",
        suggestsCopyToApplications: false)
    }
  }

  public init(
    status: Status,
    extensionPath: String? = nil,
    appLocation: AppInstallLocation = AppInstallLocation(path: nil)
  ) {
    self.status = status
    self.extensionPath = extensionPath
    self.appLocation = appLocation
  }
}

/// Decides whether Quick Look will preview with this product, and, when it will not, what is in
/// the way. It reads only data so a fixture can exercise every state without touching the system.
public struct ExtensionDiagnoser: Sendable {
  /// The preview extension embedded in the host app.
  public static let ourBundleIdentifier = "com.arcasiles.spacebar.preview"

  public let ourBundleIdentifier: String
  public let claimedContentTypes: Set<String>

  public init(
    ourBundleIdentifier: String = ExtensionDiagnoser.ourBundleIdentifier,
    claimedContentTypes: Set<String> = QuickLookClaims.contentTypes
  ) {
    self.ourBundleIdentifier = ourBundleIdentifier
    self.claimedContentTypes = claimedContentTypes
  }

  public func diagnose(_ installed: [InstalledExtension], appPath: String? = nil)
    -> ExtensionDiagnosis
  {
    let appLocation = AppInstallLocation(path: appPath)
    let ours = installed.first { $0.bundleIdentifier == ourBundleIdentifier }
    guard let ours else {
      return ExtensionDiagnosis(status: .notRegistered, appLocation: appLocation)
    }
    guard ours.isEnabled else {
      return ExtensionDiagnosis(
        status: .disabled, extensionPath: ours.path, appLocation: appLocation)
    }
    let competitors = competingExtensions(in: installed)
    guard competitors.isEmpty else {
      return ExtensionDiagnosis(
        status: .covered(competitors), extensionPath: ours.path, appLocation: appLocation)
    }
    return ExtensionDiagnosis(status: .active, extensionPath: ours.path, appLocation: appLocation)
  }

  /// Third-party previewers that are switched on and answer to a type this product claims.
  /// Apple's own extensions are not a person's choice to turn off and are never reported.
  private func competingExtensions(in installed: [InstalledExtension]) -> [CompetingExtension] {
    installed.compactMap { candidate in
      guard candidate.bundleIdentifier != ourBundleIdentifier,
        candidate.isEnabled,
        !candidate.bundleIdentifier.hasPrefix("com.apple."),
        !(candidate.path?.hasPrefix("/System/") ?? false)
      else { return nil }
      let overlap = claimedContentTypes.intersection(candidate.contentTypes)
      guard !overlap.isEmpty else { return nil }
      return CompetingExtension(
        bundleIdentifier: candidate.bundleIdentifier,
        name: candidate.displayName,
        overlappingContentTypes: overlap.sorted())
    }
    .sorted { first, second in
      first.name == second.name
        ? first.bundleIdentifier < second.bundleIdentifier : first.name < second.name
    }
  }
}
