import AppKit
import MarkdownParsing
import PreviewCore
import PreviewRendering
import QuickLookUI

/// The thin entry point for a Finder preview: read the file within the budget, parse it once,
/// and lay it out in a text view again whenever the width or the appearance changes.
///
/// The preview is view-based (`QLIsDataBasedPreview` is false), so this extension reads the file
/// itself and paints AppKit text. Nothing becomes HTML, no script runs, and previewing a file
/// requests nothing from a server.
final class PreviewViewController: NSViewController, QLPreviewingController {
  /// What the scroll view scrolls: the text, and the signature after it.
  private let documentView = PreviewDocumentView(
    textInset: 22, signature: { PreviewViewController.signature })
  private let scrollView = NSScrollView()
  private let renderer = PreviewRenderer()
  private var content: PreviewContent?
  private var isTruncated = false
  private var renderedWidth: CGFloat = 0

  /// The signature every preview ends with, read once per process and only after a first paint:
  /// a panel is opened for many files, and the logo does not change between them. Nil for a
  /// build that ships no `Brand/`.
  private static let signature = PreviewSignature(
    artwork: SealArtwork(brandFolder: Bundle.main.url(forResource: "Brand", withExtension: nil)))

  override func loadView() {
    let textView = documentView.textView
    textView.isEditable = false
    textView.isSelectable = true
    textView.drawsBackground = false
    textView.style = renderer.style
    // The text starts exactly at the container's edge, so a code block's band and the words
    // inside it line up to the point.
    textView.textContainer?.lineFragmentPadding = 0

    textView.onAppearanceChange = { [weak self] in
      // A formula is drawn into an image, and an image keeps the colour it was drawn with.
      self?.renderedWidth = 0
      self?.render()
    }

    scrollView.hasVerticalScroller = true
    scrollView.autohidesScrollers = true
    scrollView.drawsBackground = false
    scrollView.documentView = documentView
    scrollView.contentView.postsFrameChangedNotifications = true
    NotificationCenter.default.addObserver(
      self, selector: #selector(clipViewFrameDidChange),
      name: NSView.frameDidChangeNotification, object: scrollView.contentView)
    view = scrollView
  }

  func preparePreviewOfFile(at url: URL) async throws {
    let file = try PreviewFile.read(url)
    content =
      MarkdownFileType.isMarkdown(url)
      ? .markdown(MarkdownParser().parse(file.text)) : .plainText(file.text)
    isTruncated = file.isTruncated
    renderedWidth = 0
    render()
  }

  /// A preview is resized while it is open, and a table's columns and a band's width are
  /// measured in points, so the document is laid out again for the new width.
  override func viewDidLayout() {
    super.viewDidLayout()
    render()
  }

  private func render() {
    guard let content else { return }
    let width = scrollView.contentSize.width
    guard abs(width - renderedWidth) > 0.5 else { return }
    renderedWidth = width

    let inset = renderer.style.horizontalInset(forWidth: width)
    let availableWidth = max(width - 2 * inset, 0)
    documentView.show(
      renderer.render(
        content, availableWidth: availableWidth, isTruncated: isTruncated,
        appearance: view.effectiveAppearance),
      width: width, horizontalInset: inset)
  }

  @objc private func clipViewFrameDidChange(_ notification: Notification) {
    render()
  }
}

/// What the extension managed to read, and whether the file went on past it.
private struct PreviewFile {
  let text: String
  let isTruncated: Bool

  /// The file's text, cut at the reading limit: a preview that took the whole of a large file
  /// would spend the frame the person is waiting for.
  static func read(_ url: URL) throws -> PreviewFile {
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    let budget = ReadBudget.standard
    let bytes = try handle.read(upToCount: budget.maximumBytes + 1) ?? Data()
    let (text, isTruncated) = budget.visibleText(of: bytes)
    return PreviewFile(text: text, isTruncated: isTruncated)
  }
}
