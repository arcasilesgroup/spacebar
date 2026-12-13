import Foundation

/// Whether a preview ends with the product's signature.
///
/// The answer is written by the app and read by the Quick Look extension, which are two
/// processes: it lives in the App Group both bundles are entitled to (`project.yml`), so the
/// extension answers with what its own user chose instead of a guess. Nothing is stored when
/// the setting is untouched, and "no answer" means shown, so a fresh install already carries
/// the signature.
public struct SignaturePreference {
  /// The App Group the app and its extension share.
  public static let suiteName = "group.com.arcasiles.spacebar"
  /// The setting's name in that group.
  public static let key = "showsSignature"

  /// The shared defaults, or nil where the group is unavailable: a test runner, a SwiftPM
  /// build, or a fork that never declared the group.
  private let defaults: UserDefaults?

  public init(defaults: UserDefaults? = UserDefaults(suiteName: SignaturePreference.suiteName)) {
    self.defaults = defaults
  }

  /// Whether a preview draws the signature. Absent means yes.
  public var isShown: Bool {
    guard let defaults, defaults.object(forKey: Self.key) != nil else { return true }
    return defaults.bool(forKey: Self.key)
  }

  /// Records the person's answer.
  public func setShown(_ isShown: Bool) {
    defaults?.set(isShown, forKey: Self.key)
  }
}
