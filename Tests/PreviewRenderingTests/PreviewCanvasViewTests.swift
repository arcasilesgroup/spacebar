import AppKit
import Foundation
import PreviewCore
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

  @Test("A canvas shows a code preview with its text laid out")
  func showsCodePreview() {
    let canvas = PreviewCanvasView(textInset: 28, signature: { nil })
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 900, height: 700), styleMask: [.titled],
      backing: .buffered, defer: true)
    window.contentView = canvas
    canvas.frame = NSRect(origin: .zero, size: window.contentLayoutRect.size)
    let preview = TextPreview(
      text: "const answer: number = 42\n", isTruncated: false,
      language: LanguageCatalog.typescript, secretLayout: nil)
    canvas.show(.code(preview), isTruncated: false)
    window.layoutIfNeeded()

    #expect(canvas.textView.string.contains("const answer"))
    #expect(canvas.textView.frame.height > 0, "text height \(canvas.textView.frame.height)")
    #expect(canvas.textView.frame.width > 0, "text width \(canvas.textView.frame.width)")
  }

  @Test("A document in a scroll view paints its glyphs, not only its decorations")
  func paintsGlyphsOnTheFirstDraw() throws {
    let document = PreviewDocumentView(textInset: 22, signature: { nil })
    let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 600, height: 200))
    scrollView.documentView = document
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 600, height: 200), styleMask: [.titled],
      backing: .buffered, defer: true)
    window.contentView = scrollView
    window.layoutIfNeeded()

    let whiteText = NSAttributedString(
      string: "Hello world",
      attributes: [
        .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
        .foregroundColor: NSColor.white,
      ])
    document.show(RenderedPreview(text: whiteText), width: 600, horizontalInset: 0)
    window.layoutIfNeeded()

    let textView = document.textView
    let bitmap = try #require(
      NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(textView.bounds.width),
        pixelsHigh: Int(textView.bounds.height), bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
        bitsPerPixel: 0))
    let context = try #require(NSGraphicsContext(bitmapImageRep: bitmap))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    textView.displayIgnoringOpacity(textView.bounds, in: context)
    NSGraphicsContext.restoreGraphicsState()

    var brightPixels = 0
    for row in 0..<bitmap.pixelsHigh {
      for column in 0..<bitmap.pixelsWide {
        if let colour = bitmap.colorAt(x: column, y: row), colour.brightnessComponent > 0.5 {
          brightPixels += 1
        }
      }
    }
    #expect(brightPixels > 100, "the first paint drew \(brightPixels) glyph pixels")
  }
}
