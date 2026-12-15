import Foundation

/// The settings the host app writes and every preview reads.
///
/// The app and the Quick Look extension are two processes. The host owns its own preference
/// domain (`com.arcasiles.spacebar`), and the extension is entitled to read that one domain
/// through the sandbox's shared-preference exception: sharing one domain does not need an App
/// Group, whose container needs a signing team this repository has no way to obtain before F7.
///
/// It is `@unchecked Sendable` because `UserDefaults` is documented thread-safe but does not
/// carry the concurrency annotation: a preview reads the setting on the main thread and the
/// tests read it from another, and no lock around an atomic boolean would add anything.
public struct PreviewPreferences: @unchecked Sendable {
  /// The host app's bundle identifier and preference domain. `QuickLookExtension.entitlements`
  /// names the same domain in its read-only exception.
  public static let preferenceDomain = "com.arcasiles.spacebar"

  /// The key the "Show the Arcasiles signature" checkbox writes.
  public static let showsSignatureKey = "showsSignature"

  private let defaults: UserDefaults

  /// - Parameter defaults: where the settings are stored. A process that cannot open the
  ///   shared domain passes nil and gets the standard defaults, where the signature stays on.
  public init(defaults: UserDefaults?) {
    self.defaults = defaults ?? .standard
  }

  /// The store the app writes and the extension reads.
  public static var shared: PreviewPreferences {
    PreviewPreferences(defaults: UserDefaults(suiteName: preferenceDomain))
  }

  /// Whether every preview shows the Arcasiles signature at its bottom. On until somebody turns
  /// it off.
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
