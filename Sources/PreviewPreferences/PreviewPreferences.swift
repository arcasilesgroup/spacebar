import Foundation

/// The settings the host app writes and every preview reads.
///
/// The app and the Quick Look extension are two processes, so the settings live in the App Group
/// both bundles are entitled to. A preview that runs without that store falls back to the
/// standard defaults, where the signature stays on as the shipped default.
///
/// It is `@unchecked Sendable` because `UserDefaults` is documented thread-safe but does not
/// carry the concurrency annotation: a preview reads the setting on the main thread and the
/// tests read it from another, and no lock around an atomic boolean would add anything.
public struct PreviewPreferences: @unchecked Sendable {
  /// The App Group both bundles declare in their entitlements.
  public static let appGroupIdentifier = "group.com.arcasiles.spacebar"

  /// The key the "Show the Arcasiles signature" checkbox writes.
  public static let showsSignatureKey = "showsSignature"

  private let defaults: UserDefaults

  /// - Parameter defaults: where the settings are stored. A preview that cannot reach the App
  ///   Group passes nil and gets the standard defaults.
  public init(defaults: UserDefaults?) {
    self.defaults = defaults ?? .standard
  }

  /// The store shared by the app and the extension.
  public static var shared: PreviewPreferences {
    PreviewPreferences(defaults: UserDefaults(suiteName: appGroupIdentifier))
  }

  /// Whether every preview ends with the Arcasiles signature. On until somebody turns it off.
  public var showsSignature: Bool {
    get { defaults.object(forKey: Self.showsSignatureKey) as? Bool ?? true }
    nonmutating set {
      defaults.set(newValue, forKey: Self.showsSignatureKey)
      // Preferences are read by another process the next time a preview opens; flush now so
      // the checkbox takes effect without waiting for the app to quit.
      defaults.synchronize()
    }
  }
}
