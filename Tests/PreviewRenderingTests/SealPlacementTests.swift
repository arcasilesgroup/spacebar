import AppKit
import Foundation
import MarkdownParsing
import Testing

@testable import PreviewRendering

/// Where the seal goes in a preview: in a band at the bottom of the canvas, in view whenever the
/// canvas holds the band plus 120 points of text, with the scroll ending above it so no line
/// ever sits under the seal, and gone — band and all — when the person turned the setting off
/// or the canvas is too short for both.
@MainActor
@Suite("Seal placement")
struct SealPlacementTests {
  private static var light: NSAppearance { NSAppearance(named: .aqua) ?? .currentDrawing() }

  // MARK: - The layout arithmetic

  @Test("The scroll ends where the seal band begins, and the band keeps the bottom of the canvas")
  func theSealBandTakesTheBottomAndTheScrollTheRest() {
    let signed = PreviewCanvasLayout(size: NSSize(width: 600, height: 500), sealHeight: 99)
    #expect(signed.scroll == NSRect(x: 0, y: 0, width: 600, height: 401))
    #expect(signed.seal == NSRect(x: 0, y: 401, width: 600, height: 99))
    #expect(
      signed.scroll.maxY == signed.seal.minY, "nothing may sit between the scroll and the band")
    #expect(signed.seal.maxY == 500, "the band ends at the bottom of the canvas")

    let unsigned = PreviewCanvasLayout(size: NSSize(width: 600, height: 500), sealHeight: 0)
    #expect(unsigned.scroll == NSRect(x: 0, y: 0, width: 600, height: 500))
    #expect(unsigned.seal == NSRect(x: 0, y: 500, width: 600, height: 0))
  }

  @Test("A panel too short for the seal hides it and gives the text the whole canvas")
  func aTinyCanvasHidesTheSealAndGivesTheTextTheWholeCanvas() {
    let layout = PreviewCanvasLayout(size: NSSize(width: 320, height: 60), sealHeight: 99)
    #expect(layout.seal == NSRect(x: 0, y: 60, width: 320, height: 0))
    #expect(layout.scroll == NSRect(x: 0, y: 0, width: 320, height: 60))
    #expect(layout.scroll.height > 0, "the text keeps the canvas when the seal cannot fit")

    let exact = PreviewCanvasLayout(size: NSSize(width: 320, height: 99), sealHeight: 99)
    #expect(exact.seal.height == 0)
    #expect(exact.scroll == NSRect(x: 0, y: 0, width: 320, height: 99))
  }

  @Test("The seal shows only when the canvas keeps at least 120 points of text")
  func theSealThresholdKeepsAMinimumTextArea() {
    let hidden = PreviewCanvasLayout(size: NSSize(width: 320, height: 218), sealHeight: 99)
    #expect(hidden.seal == NSRect(x: 0, y: 218, width: 320, height: 0))
    #expect(hidden.scroll == NSRect(x: 0, y: 0, width: 320, height: 218))

    let shown = PreviewCanvasLayout(size: NSSize(width: 320, height: 219), sealHeight: 99)
    #expect(shown.seal == NSRect(x: 0, y: 120, width: 320, height: 99))
    #expect(shown.scroll == NSRect(x: 0, y: 0, width: 320, height: 120))
    #expect(shown.scroll.height >= 120, "the seal never leaves the scroll under 120 points")
  }

  // MARK: - Short and long documents

  @Test(
    "A short document keeps its text at the top and the seal at the bottom of the panel",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func aShortDocumentPutsTheSealAtTheBottom() throws {
    let signature = try TestRepository.brandSignature()
    let (canvas, window) = makeCanvas(width: 900, height: 700, signature: { signature })
    canvas.show(.plainText("one line"), isTruncated: false)
    window.layoutIfNeeded()
    canvas.mountSignature()

    let scrollView = try #require(canvas.textView.enclosingScrollView)
    let documentView = try #require(canvas.textView.superview)
    #expect(canvas.bounds.size == NSSize(width: 900, height: 700))
    #expect(canvas.textView.frame.height > 0, "the text was never laid out")
    #expect(scrollView.frame == NSRect(x: 0, y: 0, width: 900, height: 601))
    #expect(canvas.sealView.frame == NSRect(x: 0, y: 601, width: 900, height: 99))
    #expect(canvas.sealView.frame.midX == canvas.bounds.midX, "the seal is centred on the panel")

    // The text never fills the scroll: it starts at the top and the seal holds the bottom.
    #expect(documentView.frame.height < scrollView.contentSize.height)
    #expect(documentView.frame.minY == 0, "the text starts at the top of the document")
    #expect(scrollView.frame.maxY == canvas.sealView.frame.minY, "the seal never covers the text")
  }

  @Test(
    "A long document scrolls its last line above the seal, never under it",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func aLongDocumentScrollsItsLastLineAboveTheSeal() throws {
    let signature = try TestRepository.brandSignature()
    let (canvas, window) = makeCanvas(width: 900, height: 700, signature: { signature })
    canvas.show(.markdown(Self.longDocument()), isTruncated: false)
    window.layoutIfNeeded()
    canvas.mountSignature()

    let scrollView = try #require(canvas.textView.enclosingScrollView)
    let documentView = try #require(canvas.textView.superview)
    let clip = scrollView.contentView
    #expect(canvas.textView.frame.height > 0, "the text was never laid out")
    #expect(documentView.frame.height > clip.bounds.height, "the document must scroll")
    #expect(
      documentView.frame.height == canvas.textView.frame.height,
      "the document is exactly as tall as its text, with no seal room inside the scroll")

    // Scrolled to the end, the text's bottom — the last line plus its own inset — lands on the
    // top of the band, so the last line is above the seal and never under it.
    clip.scroll(to: NSPoint(x: 0, y: documentView.frame.height - clip.bounds.height))
    scrollView.reflectScrolledClipView(clip)
    let textBottomInCanvas =
      scrollView.frame.minY + documentView.frame.height - clip.bounds.origin.y
    #expect(
      abs(textBottomInCanvas - canvas.sealView.frame.minY) <= 0.5,
      "the last line ended at \(textBottomInCanvas), the seal starts at \(canvas.sealView.frame.minY)"
    )
    #expect(canvas.sealView.frame.intersection(canvas.bounds).height == 99)
  }

  @Test(
    "The seal stays at the bottom, centred, whatever size the panel is",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func theSealFollowsThePanelSize() throws {
    let signature = try TestRepository.brandSignature()
    let (canvas, window) = makeCanvas(width: 900, height: 700, signature: { signature })
    canvas.show(.plainText("one line"), isTruncated: false)
    window.layoutIfNeeded()
    canvas.mountSignature()

    for size in [NSSize(width: 360, height: 240), NSSize(width: 1600, height: 1200)] {
      window.setContentSize(size)
      window.layoutIfNeeded()
      let seal = canvas.sealView.frame
      #expect(seal.width == canvas.bounds.width, "the band spans the panel at \(size)")
      #expect(seal.maxY == canvas.bounds.height, "the band ends at the bottom at \(size)")
      #expect(seal.height == PreviewSeal.signature.height)
      #expect(seal.midX == canvas.bounds.midX, "the band stays centred at \(size)")
      #expect(
        canvas.textView.enclosingScrollView?.frame.maxY == seal.minY,
        "the scroll ends above the band at \(size)")
    }
  }

  // MARK: - Painting, TextKit and the click

  @Test(
    "Placing the seal leaves the text on TextKit 2, sized to its text by TextKit 2 itself",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func theTextStaysOnTextKit2() throws {
    let signature = try TestRepository.brandSignature()
    let (canvas, window) = makeCanvas(width: 400, height: 260, signature: { signature })
    let document = MarkdownParser().parse("# Title\n\nA line.\n\n```\nlet code = 1\n```\n")
    canvas.show(.markdown(document), isTruncated: false)
    window.layoutIfNeeded()
    canvas.mountSignature()

    let textLayout = try #require(
      canvas.textView.textLayoutManager, "the text view fell back to TextKit 1")
    let lastLine = textLayout.usageBoundsForTextContainer.maxY
    let documentView = try #require(canvas.textView.superview)
    #expect(abs(documentView.frame.height - canvas.textView.frame.height) <= 0.5)
    #expect(
      lastLine < documentView.frame.height,
      "the last line ends above the document's bottom inset, above the seal's band")
  }

  @Test("What waits for the text's first paint runs once, after the text was drawn")
  func theSealWaitsForTheTextsFirstPaint() throws {
    let textView = PreviewTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
    textView.show(RenderedPreview(text: NSAttributedString(string: "one line")))
    var calls = 0
    textView.afterNextDraw = { calls += 1 }
    #expect(calls == 0, "nothing was drawn yet")

    let pixels = try #require(
      NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: 300, pixelsHigh: 200, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0))
    let context = try #require(NSGraphicsContext(bitmapImageRep: pixels))
    textView.displayIgnoringOpacity(textView.bounds, in: context)
    textView.displayIgnoringOpacity(textView.bounds, in: context)
    #expect(calls == 1)
  }

  @Test(
    "A canvas asks for its signature only after its text has painted",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func theCanvasWaitsForTheTextsFirstPaintForTheSignature() async throws {
    let signature = try TestRepository.brandSignature()
    var asked = 0
    let (canvas, _) = makeCanvas(width: 400, height: 300) {
      asked += 1
      return signature
    }
    canvas.show(.plainText("one line"), isTruncated: false)
    #expect(asked == 0, "the signature was read before the text was painted")
    #expect(canvas.sealView.frame.height == 0, "the seal held room before it was ever asked for")

    paint(canvas.textView)
    await withCheckedContinuation { turns in DispatchQueue.main.async { turns.resume() } }
    #expect(asked == 1)
    #expect(canvas.sealView.frame.height == PreviewSeal.signature.height)
  }

  @Test(
    "The seal takes no click of its own: it is decoration, not part of the document",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func theSealTakesNoClick() throws {
    let signature = try TestRepository.brandSignature()
    let (canvas, _) = makeCanvas(width: 600, height: 500, signature: { signature })
    canvas.show(.plainText("one line"), isTruncated: false)
    canvas.mountSignature()

    #expect(canvas.sealView.hitTest(NSPoint(x: canvas.sealView.bounds.midX, y: 50)) == nil)
    let onTheSeal = NSPoint(x: canvas.sealView.frame.midX, y: canvas.sealView.frame.midY)
    let inSuperview = canvas.convert(onTheSeal, to: canvas.superview)
    #expect(canvas.hitTest(inSuperview) === canvas, "the seal band hit-tests to the canvas")
    #expect(canvas.hitTest(inSuperview) !== canvas.textView)
  }

  @Test(
    "Scrolling over the seal band still scrolls the document",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func theSealBandForwardsScrollWheelEvents() throws {
    let signature = try TestRepository.brandSignature()
    let (canvas, window) = makeCanvas(width: 600, height: 400, signature: { signature })
    canvas.show(.markdown(Self.longDocument()), isTruncated: false)
    window.layoutIfNeeded()
    canvas.mountSignature()

    let scrollView = try #require(canvas.textView.enclosingScrollView)
    let clip = scrollView.contentView
    let bandPoint = NSPoint(x: canvas.bounds.midX, y: canvas.sealView.frame.midY)
    let inSuperview = canvas.convert(bandPoint, to: canvas.superview)
    #expect(canvas.hitTest(inSuperview) === canvas, "the band is the canvas itself")
    #expect(canvas.hitTest(inSuperview) !== canvas.textView)
    window.displayIfNeeded()

    for wheel in [-40.0, 40.0] {
      let cgEvent = try #require(
        CGEvent(
          scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: Int32(wheel),
          wheel2: 0, wheel3: 0))
      let event = try #require(NSEvent(cgEvent: cgEvent))
      canvas.scrollWheel(with: event)
      if clip.bounds.origin.y != 0 { break }
    }
    #expect(clip.bounds.origin.y != 0, "wheel scrolling over the band did not move the document")
  }

  // MARK: - Helpers

  /// A canvas of `width` by `height` points in a window, the way both entry points show one.
  private func makeCanvas(
    width: CGFloat, height: CGFloat, signature: @escaping @MainActor () -> PreviewSignature?
  ) -> (canvas: PreviewCanvasView, window: NSWindow) {
    let canvas = PreviewCanvasView(textInset: 22, signature: signature)
    canvas.appearance = Self.light
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: width, height: height),
      styleMask: [.titled, .resizable], backing: .buffered, defer: true)
    window.contentView = canvas
    canvas.frame = NSRect(x: 0, y: 0, width: width, height: height)
    window.layoutIfNeeded()
    return (canvas, window)
  }

  /// Paints a view into a bitmap, the way a window's first display paints it.
  private func paint(_ view: NSView) {
    guard
      let pixels = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: max(Int(view.bounds.width), 1),
        pixelsHigh: max(Int(view.bounds.height), 1), bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
        bitsPerPixel: 0),
      let context = NSGraphicsContext(bitmapImageRep: pixels)
    else { return }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    view.displayIgnoringOpacity(view.bounds, in: context)
    NSGraphicsContext.restoreGraphicsState()
  }

  /// A document taller than any panel this test shows, with a last line a scroll can reach.
  private static func longDocument() -> MarkdownDocument {
    let paragraph = "A preview is drawn, not composed: the text arrives as characters."
    let markdown = (1...60).map { "## Section \($0)\n\n\(paragraph)\n\n- one\n- two\n" }
      .joined(separator: "\n")
    return MarkdownParser().parse(markdown + "\nThe last line.")
  }
}
