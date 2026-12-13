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
  private let textView = PreviewTextView()
  private let sealView = PreviewSealView()
  /// What the scroll view scrolls: the text, and the signature's room after it.
  private let documentView = FlippedDocumentView()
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

  /// The inset that keeps the text off the panel's edges, and that a signature's air is
  /// measured from.
  private static let textInset: CGFloat = 22

  override func loadView() {
    textView.isEditable = false
    textView.isSelectable = true
    textView.drawsBackground = false
    textView.isVerticallyResizable = true
    textView.isHorizontallyResizable = false
    textView.autoresizingMask = .width
    textView.style = renderer.style
    textView.textContainer?.widthTracksTextView = true
    textView.textContainer?.containerSize = NSSize(
      width: 0, height: CGFloat.greatestFiniteMagnitude)
    // The text starts exactly at the container's edge, so a code block's band and the words
    // inside it line up to the point.
    textView.textContainer?.lineFragmentPadding = 0
    // TextKit 2 sizes the text view to its text, and refines that height as it lays out regions
    // it had only estimated, so the signature follows the text view's frame wherever it ends.
    textView.postsFrameChangedNotifications = true
    NotificationCenter.default.addObserver(
      self, selector: #selector(textFrameDidChange), name: NSView.frameDidChangeNotification,
      object: textView)

    textView.onAppearanceChange = { [weak self] in
      // A formula is drawn into an image, and an image keeps the colour it was drawn with.
      self?.renderedWidth = 0
      self?.render()
    }

    documentView.addSubview(textView)
    documentView.addSubview(sealView)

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
    textView.textContainerInset = NSSize(width: inset, height: Self.textInset)
    layoutDocument()
    textView.show(
      renderer.render(
        content, availableWidth: availableWidth, isTruncated: isTruncated,
        appearance: view.effectiveAppearance))
    if sealView.signature == nil {
      textView.afterNextDraw = { [weak self] in
        DispatchQueue.main.async { self?.mountSignature() }
      }
    }
  }

  /// The signature arrives after the text's first paint: reading and rasterising the brand's
  /// logo is work the person waiting for the document does not wait for.
  private func mountSignature() {
    guard sealView.signature == nil, let signature = Self.signature else { return }
    sealView.signature = signature
    layoutDocument()
  }

  @objc private func textFrameDidChange(_ notification: Notification) {
    layoutDocument()
  }

  @objc private func clipViewFrameDidChange(_ notification: Notification) {
    render()
  }

  /// The document laid out the one way: the text from the top, the signature's room right after
  /// the last line, and the scroll ending where the signature's margin ends.
  private func layoutDocument() {
    let layout = PreviewDocumentLayout(
      width: renderedWidth, inset: Self.textInset, textHeight: textView.frame.height,
      sealHeight: sealView.fittingHeight)
    documentView.frame = NSRect(
      x: 0, y: 0, width: renderedWidth, height: layout.contentHeight)
    textView.frame = layout.text
    sealView.frame = layout.seal
  }
}

/// The document is laid out from its top, the way text is: the signature's room follows the
/// text instead of hanging off the bottom of a scroll view that thinks in the other direction.
private final class FlippedDocumentView: NSView {
  override var isFlipped: Bool { true }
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
