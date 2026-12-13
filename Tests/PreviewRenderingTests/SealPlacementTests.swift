import AppKit
import Foundation
import MarkdownParsing
import Testing

@testable import PreviewRendering

/// Where the seal goes in a preview: below the last line, on a whole point, after the text's
/// first paint, and out of the way of a click.
@MainActor
@Suite("Seal placement")
struct SealPlacementTests {
  private static var light: NSAppearance { NSAppearance(named: .aqua) ?? .currentDrawing() }

  @Test("The signature starts where the last line ends, and the scroll ends with its margin")
  func theDocumentIsLaidOutBelowTheText() {
    let withSeal = PreviewDocumentLayout(
      width: 600, inset: 22, textHeight: 344, sealHeight: PreviewSeal.signature.height)
    #expect(withSeal.text == NSRect(x: 0, y: 0, width: 600, height: 344))
    #expect(withSeal.seal == NSRect(x: 0, y: 322, width: 600, height: 99))
    #expect(withSeal.contentHeight == 421)

    let withoutSeal = PreviewDocumentLayout(
      width: 600, inset: 22, textHeight: 344, sealHeight: 0)
    #expect(withoutSeal.contentHeight == 344)
  }

  @Test("Placing the seal leaves the text on TextKit 2, sized to its text by TextKit 2 itself")
  func theTextStaysOnTextKit2() throws {
    let inset: CGFloat = 22
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 400, height: 300), styleMask: [.titled],
      backing: .buffered, defer: true)
    let documentView = PreviewDocumentView(textInset: inset, signature: { nil })
    window.contentView?.addSubview(documentView)
    let document = MarkdownParser().parse("# Title\n\nA line.\n\n```\nlet code = 1\n```\n")
    documentView.show(
      MarkdownRenderer().render(document, availableWidth: 400, appearance: Self.light),
      width: 400, horizontalInset: 0)
    window.contentView?.layoutSubtreeIfNeeded()

    let textLayout = try #require(
      documentView.textView.textLayoutManager, "the text view fell back to TextKit 1")
    let lastLine = textLayout.usageBoundsForTextContainer.maxY
    #expect(abs(documentView.sealView.frame.minY - (inset + lastLine)) <= 0.5)
  }

  @Test("A text that ends between pixels still gets a seal that starts on a whole point")
  func theSealStartsOnAWholePixel() {
    let documentView = PreviewDocumentView(textInset: 22, signature: { nil })
    documentView.show(
      RenderedPreview(text: NSAttributedString(string: "one line")), width: 601,
      horizontalInset: 0)
    documentView.textView.setFrameSize(NSSize(width: 601, height: 344.72))

    let seal = documentView.sealView.frame
    #expect(seal.minY == 323, "the seal starts at \(seal.minY), not on the point nearest 322.72")
    #expect(seal.width == 601)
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
    "A click on the seal reaches the text under it, so a drag below the last line selects",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func theSealTakesNoClick() async throws {
    let signature = try TestRepository.brandSignature()
    let documentView = PreviewDocumentView(textInset: 22, signature: { signature })
    documentView.show(
      RenderedPreview(text: NSAttributedString(string: "one line")), width: 300,
      horizontalInset: 0)
    documentView.layoutSubtreeIfNeeded()
    let pixels = try #require(
      NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: 300, pixelsHigh: 200, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0))
    let context = try #require(NSGraphicsContext(bitmapImageRep: pixels))
    documentView.displayIgnoringOpacity(documentView.bounds, in: context)
    await withCheckedContinuation { turned in DispatchQueue.main.async { turned.resume() } }

    let seal = documentView.sealView.frame
    #expect(seal.height == PreviewSeal.signature.height, "the seal was never mounted")
    let belowTheLastLine = NSPoint(x: seal.midX, y: seal.minY + 10)
    #expect(documentView.textView.frame.contains(belowTheLastLine))
    #expect(
      documentView.hitTest(documentView.convert(belowTheLastLine, to: nil))
        === documentView.textView)
    let onTheLogo = NSPoint(x: seal.midX, y: seal.minY + 50)
    #expect(documentView.hitTest(documentView.convert(onTheLogo, to: nil)) === documentView)
  }
}
