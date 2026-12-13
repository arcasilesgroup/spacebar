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
  private let renderer = PreviewRenderer()
  private var content: PreviewContent?
  private var isTruncated = false
  private var renderedWidth: CGFloat = 0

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

    textView.onAppearanceChange = { [weak self] in
      // A formula is drawn into an image, and an image keeps the colour it was drawn with.
      self?.renderedWidth = 0
      self?.render()
    }

    let scrollView = NSScrollView()
    scrollView.hasVerticalScroller = true
    scrollView.autohidesScrollers = true
    scrollView.drawsBackground = false
    scrollView.documentView = textView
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
    let width = view.bounds.width
    guard abs(width - renderedWidth) > 0.5 else { return }
    renderedWidth = width

    let inset = renderer.style.horizontalInset(forWidth: width)
    let availableWidth = max(width - 2 * inset, 0)
    textView.textContainerInset = NSSize(width: inset, height: 22)
    textView.appearance = view.effectiveAppearance
    textView.show(
      renderer.render(
        content, availableWidth: availableWidth, isTruncated: isTruncated,
        appearance: view.effectiveAppearance))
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
