import AppKit
import PreviewPreferences
import PreviewRendering

/// The signature the app's own preview windows show at their bottom: the brand artwork the
/// app bundle carries, read once per process and drawn only while the person's preference asks
/// for it.
@MainActor
enum HostSignature {
  private static let source = PreviewSignatureSource(
    brandFolder: Bundle.main.url(forResource: "Brand", withExtension: nil))

  static func current() -> PreviewSignature? {
    source.signature(shown: PreviewPreferences.shared.showsSignature)
  }
}
