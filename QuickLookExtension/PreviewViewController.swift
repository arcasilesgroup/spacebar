import AppKit
import PreviewCore
import PreviewPreferences
import PreviewRendering
import QuickLookUI

/// The thin entry point for a Finder preview: read the file within the budget, parse it once,
/// and lay it out in a text view again whenever the width or the appearance changes.
///
/// The preview is view-based (`QLIsDataBasedPreview` is false), so this extension reads the file
/// itself and paints AppKit text. Nothing becomes HTML, no script runs, and previewing a file
/// requests nothing from a server.
final class PreviewViewController: NSViewController, QLPreviewingController {
  private let canvas = PreviewCanvasView(
    textInset: 22, signature: PreviewViewController.signature)
  private let loader = PreviewContentLoader()

  /// Starts compiling the highlight queries once per extension process, as soon as the
  /// extension loads, so a preview that arrives later finds them cached. The work runs off
  /// the main thread and a preview asking for a grammar still compiling waits for that one.
  private static let preparation: Void = {
    DispatchQueue.global(qos: .userInitiated).async {
      PreviewRenderer.prepareForPreviews()
    }
  }()

  /// The brand artwork a preview can draw, read once per process and only after a first paint:
  /// a panel is opened for many files, and the logo does not change between them. Nil for a
  /// build that ships no `Brand/`.
  private static let signatureSource = PreviewSignatureSource(
    brandFolder: Bundle.main.url(forResource: "Brand", withExtension: nil))

  /// The signature a preview shows at its bottom now: the brand's artwork while the person's
  /// setting asks for it, and nothing when they turned it off.
  private static func signature() -> PreviewSignature? {
    signatureSource.signature(shown: PreviewPreferences.shared.showsSignature)
  }

  override init(nibName nibNameOrNil: NSNib.Name?, bundle nibBundleOrNil: Bundle?) {
    super.init(nibName: nibNameOrNil, bundle: nibBundleOrNil)
    _ = Self.preparation
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    _ = Self.preparation
  }

  override func loadView() {
    view = canvas
  }

  func preparePreviewOfFile(at url: URL) async throws {
    _ = Self.preparation
    switch try loader.resolve(fileAt: url) {
    case .decline(let reason):
      // Saying "not mine after all" is a throw: Quick Look then shows what it would have shown
      // without this extension, which is the right answer for a disk image or a library.
      throw reason
    case .show(let resolved):
      canvas.show(resolved.content, isTruncated: resolved.isTruncated)
    }
  }
}
