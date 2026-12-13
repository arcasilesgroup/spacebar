import AppKit
import PreviewCore
import PreviewRendering
import QuickLookUI

/// The thin entry point for a Finder preview: read the file within the budget, paint it as
/// native text, and show nothing else.
///
/// The preview is view-based (`QLIsDataBasedPreview` is false), so this extension reads the
/// file itself and hands AppKit a string. Nothing becomes HTML, so no script runs and no
/// remote image is requested by previewing a file.
final class PreviewViewController: NSViewController, QLPreviewingController {
  private let textView = NSTextView()
  private let theme = SemanticTheme()

  override func loadView() {
    textView.isEditable = false
    textView.isSelectable = true
    textView.drawsBackground = false
    textView.isVerticallyResizable = true
    textView.isHorizontallyResizable = false
    textView.autoresizingMask = .width
    textView.textContainerInset = NSSize(width: 16, height: 16)
    textView.textContainer?.widthTracksTextView = true
    textView.textContainer?.containerSize = NSSize(
      width: 0, height: CGFloat.greatestFiniteMagnitude)

    let scrollView = NSScrollView()
    scrollView.hasVerticalScroller = true
    scrollView.autohidesScrollers = true
    scrollView.drawsBackground = false
    scrollView.documentView = textView
    view = scrollView
  }

  func preparePreviewOfFile(at url: URL) async throws {
    textView.textStorage?.setAttributedString(attributedText(for: try Preview.read(url)))
  }

  /// One run of monospaced text in the label colour. F2 paints these same characters through
  /// `SemanticTheme` instead of one colour, and adds the truncation band.
  private func attributedText(for preview: Preview) -> NSAttributedString {
    NSAttributedString(
      string: preview.text + preview.truncationNotice,
      attributes: [
        .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
        .foregroundColor: theme.color(for: .variable),
      ]
    )
  }
}

/// What the extension managed to read, and whether the file went on past it.
private struct Preview {
  let text: String
  let isTruncated: Bool

  /// The file's text, cut at the reading limit: a preview that took the whole of a large file
  /// would spend the frame the person is waiting for.
  static func read(_ url: URL) throws -> Preview {
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    let budget = ReadBudget.standard
    // One byte past the limit is how a file that ends exactly at it is told apart from one
    // that continues.
    let bytes = try handle.read(upToCount: budget.maximumBytes + 1) ?? Data()
    let isTruncated = bytes.count > budget.maximumBytes
    var visible = bytes.prefix(budget.bytesToRead(fromFileOfSize: bytes.count))
    if isTruncated { visible = endingOnACharacterBoundary(visible) }
    return Preview(text: String(decoding: visible, as: UTF8.self), isTruncated: isTruncated)
  }

  /// A cut at the limit can land inside a multi-byte UTF-8 character, which would decode as a
  /// replacement character right before the notice; the incomplete character is dropped instead.
  private static func endingOnACharacterBoundary(_ bytes: Data) -> Data {
    let isContinuation = { (byte: UInt8) in byte & 0b1100_0000 == 0b1000_0000 }
    guard let leadIndex = bytes.suffix(4).lastIndex(where: { !isContinuation($0) }) else {
      return bytes
    }
    let lead = bytes[leadIndex]
    let length = lead < 0x80 ? 1 : lead >= 0xF0 ? 4 : lead >= 0xE0 ? 3 : 2
    let isComplete = bytes.distance(from: leadIndex, to: bytes.endIndex) >= length
    return isComplete ? bytes : bytes[..<leadIndex]
  }

  /// Said in the preview itself, because a file that stops mid-sentence otherwise reads as a
  /// broken file instead of a shortened one.
  var truncationNotice: String {
    guard isTruncated else { return "" }
    let limit = ReadBudget.standard.maximumBytes.formatted(.byteCount(style: .file))
    return "\n\nShowing the first \(limit)."
  }
}
