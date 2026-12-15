import AppKit
import Foundation
import MarkdownParsing
import Testing

@testable import PreviewRendering

/// Plan §2.9's budget: everything the seal adds to a preview's first paint, the paint of the text
/// and the seal mounted after it, costs one millisecond at most.
///
/// Measured through `PreviewCanvasView`, the canvas the extension and the app's own window show,
/// on the TextKit 2 path a preview takes, with the seal and without it in the same test. Each
/// run builds the preview from nothing. The text's first paint runs the same code either way,
/// and the test holds that the seal is not even asked for until that paint is over, so the seal
/// adds nothing to it; timing it twice and subtracting would gate a shared runner's noise, which
/// was larger than the budget. What is timed is the seal's own work: the canvas's mount step,
/// which reads both PDFs into a new `SealArtwork` with no cached raster, and the seal's paint,
/// which rasterises the logo from that PDF. A production process caches its artwork; the bench
/// does not reuse it, so every gated sample pays the read and the rasterisation, and a slow read
/// or a slow `rasterise` fails the test. The mount is called where the deferral calls it, one
/// statement after the text's paint, so the seal's whole cost is timed and a shared runner's
/// scheduler is not: waiting for a turn of the main queue measured the machine's load, not this
/// product. The seal sits in its band below the scroll, so painting it is painting one small
/// view: no scroll frame touches it and no part of the budget is paid again while reading.
@MainActor
@Suite("Signature budget", .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
struct SignatureBudgetTests {
  private static let panelWidth: CGFloat = 760
  private static let panelHeight: CGFloat = 900
  private static let runs = 16

  @Test("The seal adds no more than a millisecond to the first paint, its own paint included")
  func theSealFitsThePaintBudget() async throws {
    let document = MarkdownParser().parse(Self.longDocument())
    let bench = PaintBench(width: Self.panelWidth, height: Self.panelHeight)
    _ = await bench.firstPaint(document, isSigned: false)
    _ = await bench.firstPaint(document, isSigned: true)

    var without: [PaintBench.Timing] = []
    var with: [PaintBench.Timing] = []
    for _ in 0..<Self.runs {
      without.append(await bench.firstPaint(document, isSigned: false))
      let signed = await bench.firstPaint(document, isSigned: true)
      with.append(signed)
      #expect(!signed.isAskedEarly, "the seal was asked for before the text was painted")
      #expect(bench.sealHeight == PreviewSeal.signature.height, "the seal was never mounted")
      #expect(bench.isOnTextKit2, "the bench measured a TextKit 1 view, not a preview's")
    }

    // A paint is only ever slowed down by the machine, never sped up: the fastest of each is
    // the work itself, and their distance is what the seal costs.
    let added = Self.fastest(with.map(\.seal)) - Self.fastest(without.map(\.seal))
    #expect(
      added <= 1.0,
      "the seal added \(Self.format(added)) ms after the text's paint, mounting and painting it")
  }

  private static func fastest(_ samples: [Double]) -> Double { samples.min() ?? 0 }

  private static func format(_ milliseconds: Double) -> String {
    String(format: "%.3f", milliseconds)
  }

  /// A document long enough that painting it costs what a real file costs, and free of
  /// formulas: a typeset formula is an image drawn once and measured here as noise.
  private static func longDocument() -> String {
    let paragraph = """
      A preview is drawn, not composed: the text arrives as characters and attributes, and the \
      panel paints them. This paragraph is repeated to reach a length a person actually reads.
      """
    var markdown = (1...30).map { "## Section \($0)\n\n\(paragraph)\n\n- one\n- two\n" }
    markdown.append("```swift\nlet answer = 42\nprint(answer)\n```\n")
    markdown.append("| column | another |\n|---|---|\n| 1 | 2 |\n")
    return markdown.joined(separator: "\n")
  }
}

/// One bitmap, reused, and a preview canvas built for each paint: what is measured is laying
/// out and painting a document and its seal, never allocating the surface they are painted on.
@MainActor
private final class PaintBench {
  private let context: NSGraphicsContext
  private let appearance = NSAppearance(named: .aqua) ?? .currentDrawing()
  private let width: CGFloat
  private let height: CGFloat
  private var lastCanvas: PreviewCanvasView?

  init(width: CGFloat, height: CGFloat) {
    self.width = width
    self.height = height
    let pixels = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: Int(width) * 2, pixelsHigh: Int(height) * 2,
      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    context = NSGraphicsContext(bitmapImageRep: pixels)!
    context.cgContext.scaleBy(x: 2, y: 2)
  }

  /// Whether the last preview's text view is still the TextKit 2 view a preview paints with.
  var isOnTextKit2: Bool { lastCanvas?.textView.textLayoutManager != nil }

  /// The room the last preview gave the seal: none until it is mounted.
  var sealHeight: CGFloat { lastCanvas?.sealView.frame.height ?? 0 }

  /// How long a preview's seal took, in milliseconds, from the end of the text's paint until it
  /// was mounted and painted.
  struct Timing {
    let seal: Double
    /// Whether the seal was asked for before the text's paint finished.
    let isAskedEarly: Bool
  }

  /// A preview's first paint: the canvas shows the document, the text is painted; then, where
  /// the deferral would run it, the mount step, which reads a new artwork with no cached
  /// raster, and the seal's paint, which rasterises it.
  func firstPaint(_ document: MarkdownDocument, isSigned: Bool) async -> Timing {
    var isAsked = false
    let canvas = PreviewCanvasView(
      textInset: 22,
      signature: {
        isAsked = true
        return isSigned
          ? PreviewSignature(artwork: SealArtwork(brandFolder: TestRepository.brandFolder)) : nil
      })
    canvas.appearance = appearance
    canvas.sealView.signatureScale = 2
    canvas.frame = NSRect(x: 0, y: 0, width: width, height: height)
    canvas.show(.markdown(document), isTruncated: false)
    canvas.layoutSubtreeIfNeeded()
    paint(canvas.textView)
    let textPainted = PaintingBudgetTests.milliseconds(PaintingBudgetTests.threadCPUTime())
    // The seal may not even be asked for before the text is painted: the deferral is the
    // product's promise, and calling the same step here is how its cost is measured without the
    // queue.
    let isAskedEarly = isAsked
    canvas.mountSignature()
    paint(canvas.sealView)
    let sealPainted = PaintingBudgetTests.milliseconds(PaintingBudgetTests.threadCPUTime())
    lastCanvas = canvas
    return Timing(seal: sealPainted - textPainted, isAskedEarly: isAskedEarly)
  }

  private func paint(_ view: NSView) {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    view.displayIgnoringOpacity(view.bounds, in: context)
    NSGraphicsContext.restoreGraphicsState()
  }
}
