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

  /// Every previewer that overlaps, empty when the status is not `.covered`.
  public var competitors: [CompetingExtension] {
    guard case .covered(let competitors) = status else { return [] }
    return competitors
  }

  public init(status: Status, extensionPath: String? = nil) {
    self.status = status
    self.extensionPath = extensionPath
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

  public func diagnose(_ installed: [InstalledExtension]) -> ExtensionDiagnosis {
    let ours = installed.first { $0.bundleIdentifier == ourBundleIdentifier }
    guard let ours else {
      return ExtensionDiagnosis(status: .notRegistered)
    }
    guard ours.isEnabled else {
      return ExtensionDiagnosis(status: .disabled, extensionPath: ours.path)
    }
    let competitors = competingExtensions(in: installed)
    guard competitors.isEmpty else {
      return ExtensionDiagnosis(status: .covered(competitors), extensionPath: ours.path)
    }
    return ExtensionDiagnosis(status: .active, extensionPath: ours.path)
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
