import AppKit
import Foundation
import Testing

@testable import PreviewRendering

/// The canvas both entry points show a file in: the Quick Look panel and the app's own window.
@MainActor
@Suite("Preview canvas")
struct PreviewCanvasViewTests {
  @Test("A canvas shows the rendered text in a focusable, read-only text view")
  func showsRenderedContentInAReadOnlyTextView() {
    let canvas = PreviewCanvasView(textInset: 22, signature: { nil })
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled],
      backing: .buffered, defer: true)
    window.contentView = canvas
    canvas.frame = NSRect(x: 0, y: 0, width: 600, height: 400)

    canvas.show(.plainText("A line of text"), isTruncated: false)
    window.layoutIfNeeded()

    #expect(canvas.textView.string == "A line of text")
    #expect(!canvas.textView.isEditable)
    #expect(canvas.textView.isSelectable)
    #expect(canvas.textView.textLayoutManager != nil)
    #expect(window.makeFirstResponder(canvas.textView))
    canvas.scrollPage(down: true)
    canvas.scrollPage(down: false)
  }
}
