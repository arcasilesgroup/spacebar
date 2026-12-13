import AppKit
import Foundation
import MarkdownParsing
import Testing

@testable import PreviewRendering

/// Plan §2.9's budget: the seal may add one millisecond at most to the first paint, and the seal
/// itself, mounted after that paint, must arrive with the next frame.
///
/// Measured through `PreviewDocumentView`, the view the extension scrolls, on the TextKit 2 path
/// a preview takes, with the seal and without it in the same test. Each run builds the document
/// from nothing and times two things: the text's first paint, and the turn of the main queue
/// after it, in which the view's own deferral mounts the seal from artwork read and rasterised
/// from nothing and the seal is painted. Nothing the seal does is left out of either clock.
@MainActor
@Suite("Signature budget", .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
struct SignatureBudgetTests {
  private static let panelWidth: CGFloat = 760
  private static let runs = 16
  /// One frame of a 60 Hz display: a seal mounted within it appears with the frame after the
  /// text, which is no motion a person can see.
  private static let frame: Double = 1000 / 60

  @Test("The seal adds no more than a millisecond to the first paint, and arrives a frame later")
  func theSealFitsThePaintBudget() async throws {
    let document = MarkdownParser().parse(Self.longDocument())
    let bench = PaintBench(width: Self.panelWidth)
    _ = await bench.firstPaint(document, isSigned: false)

    var without: [PaintBench.Timing] = []
    var with: [PaintBench.Timing] = []
    for _ in 0..<Self.runs {
      without.append(await bench.firstPaint(document, isSigned: false))
      with.append(await bench.firstPaint(document, isSigned: true))
      #expect(bench.sealHeight == PreviewSeal.signature.height, "the seal was never mounted")
      #expect(bench.isOnTextKit2, "the bench measured a TextKit 1 view, not a preview's")
    }

    // A paint is only ever slowed down by the machine, never sped up: the fastest of each is
    // the work itself, and their distance is what the seal costs. The first signed run is the
    // first time this process rasterises a PDF, a one-off cost D-012 records, after the text.
    let firstPaint = Self.fastest(with.map(\.text)) - Self.fastest(without.map(\.text))
    let afterIt = Self.fastest(with.dropFirst().map(\.seal)) - Self.fastest(without.map(\.seal))
    let samples =
      "first signed run: text \(Self.format(with[0].text)) ms, seal \(Self.format(with[0].seal)) ms"
    #expect(
      firstPaint <= 1.0,
      Comment(
        rawValue: "the seal added \(Self.format(firstPaint)) ms to the first paint; \(samples)"))
    #expect(
      afterIt <= Self.frame,
      Comment(
        rawValue: "mounting the seal cost \(Self.format(afterIt)) ms after the paint; \(samples)"))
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

/// One bitmap, reused, and a document view built for each paint: what is measured is laying
/// out and painting a document and its seal, never allocating the surface they are painted on.
@MainActor
private final class PaintBench {
  private let context: NSGraphicsContext
  private let appearance = NSAppearance(named: .aqua) ?? .currentDrawing()
  private let renderer = MarkdownRenderer()
  private let width: CGFloat
  private var lastDocument: PreviewDocumentView?

  init(width: CGFloat) {
    self.width = width
    let pixels = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: Int(width) * 2, pixelsHigh: 4000, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0)!
    context = NSGraphicsContext(bitmapImageRep: pixels)!
    context.cgContext.scaleBy(x: 2, y: 2)
  }

  /// Whether the last document's text view is still the TextKit 2 view a preview paints with.
  var isOnTextKit2: Bool { lastDocument?.textView.textLayoutManager != nil }

  /// The room the last paint gave the seal: none until it is mounted.
  var sealHeight: CGFloat { lastDocument?.sealView.frame.height ?? 0 }

  /// How long a preview took, in milliseconds: until its text was painted, and then until
  /// whatever the turn of the main queue after that paint mounted was painted too.
  struct Timing {
    let text: Double
    let seal: Double
  }

  /// A preview's first paint: the document is rendered, shown and painted, then the main queue
  /// turns once, which is when a signed document mounts its seal, and the seal view is painted.
  func firstPaint(_ document: MarkdownDocument, isSigned: Bool) async -> Timing {
    let started = CFAbsoluteTimeGetCurrent()
    let documentView = PreviewDocumentView(
      textInset: 22,
      signature: {
        isSigned
          ? PreviewSignature(artwork: SealArtwork(brandFolder: TestRepository.brandFolder)) : nil
      })
    documentView.appearance = appearance
    documentView.sealView.signatureScale = 2
    documentView.show(
      renderer.render(document, availableWidth: width, appearance: appearance), width: width,
      horizontalInset: 0)
    documentView.layoutSubtreeIfNeeded()
    paint(documentView)
    let textPainted = CFAbsoluteTimeGetCurrent()
    await withCheckedContinuation { turned in DispatchQueue.main.async { turned.resume() } }
    paint(documentView.sealView)
    let sealPainted = CFAbsoluteTimeGetCurrent()
    lastDocument = documentView
    return Timing(
      text: (textPainted - started) * 1000, seal: (sealPainted - textPainted) * 1000)
  }

  private func paint(_ view: NSView) {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    view.displayIgnoringOpacity(view.bounds, in: context)
    NSGraphicsContext.restoreGraphicsState()
  }
}
