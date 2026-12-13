import AppKit
import Foundation
import MarkdownParsing
import Testing

@testable import PreviewRendering

/// Plan §2.9's budget: everything the seal adds to a preview's first paint, the paint of the text
/// and the seal mounted after it, costs one millisecond at most.
///
/// Measured through `PreviewDocumentView`, the view the extension scrolls, on the TextKit 2 path
/// a preview takes, with the seal and without it in the same test. Each run builds the document
/// from nothing and times two things: the text's first paint, and then the seal's own work —
/// the view's mount step, which reads and rasterises the artwork it had not read yet, and the
/// seal's paint. The mount is called where the deferral calls it, one statement after the text's
/// paint, so the seal's whole cost is timed and a shared runner's scheduler is not: waiting for
/// a turn of the main queue measured the machine's load, not this product.
@MainActor
@Suite("Signature budget", .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
struct SignatureBudgetTests {
  private static let panelWidth: CGFloat = 760
  private static let runs = 16

  @Test("The seal adds no more than a millisecond to the first paint, its own paint included")
  func theSealFitsThePaintBudget() async throws {
    let document = MarkdownParser().parse(Self.longDocument())
    let bench = PaintBench(width: Self.panelWidth)
    _ = await bench.firstPaint(document, isSigned: false)

    var without: [PaintBench.Timing] = []
    var with: [PaintBench.Timing] = []
    for _ in 0..<Self.runs {
      without.append(await bench.firstPaint(document, isSigned: false))
      let signed = await bench.firstPaint(document, isSigned: true)
      with.append(signed)
      #expect(!signed.mountedEarly, "the seal was read before the text was painted")
      #expect(bench.sealHeight == PreviewSeal.signature.height, "the seal was never mounted")
      #expect(bench.isOnTextKit2, "the bench measured a TextKit 1 view, not a preview's")
    }

    // A paint is only ever slowed down by the machine, never sped up: the fastest of each is
    // the work itself, and their distance is what the seal costs. The first signed run is the
    // first time this process rasterises a PDF, a one-off cost D-012 records, after the text.
    let firstPaint = Self.fastest(with.map(\.text)) - Self.fastest(without.map(\.text))
    let afterIt = Self.fastest(with.dropFirst().map(\.seal)) - Self.fastest(without.map(\.seal))
    let added = max(firstPaint, 0) + afterIt
    let samples =
      "first signed run: text \(Self.format(with[0].text)) ms, seal \(Self.format(with[0].seal)) ms"
    #expect(
      added <= 1.0,
      Comment(
        rawValue: """
          the seal added \(Self.format(added)) ms: \(Self.format(firstPaint)) ms to the text's \
          paint and \(Self.format(afterIt)) ms mounting it; \(samples)
          """))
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
  /// The brand's artwork, read and rasterised once, exactly as a process caches it: a preview
  /// that shows a second file does not parse the PDF again, and neither does this bench.
  private let artwork = SealArtwork(brandFolder: TestRepository.brandFolder)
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
    /// Whether the seal's artwork was already there when the text's paint finished.
    let mountedEarly: Bool
  }

  /// A preview's first paint: the document is rendered, shown and painted; then, where the
  /// deferral would run it, the mount step, and the seal's paint.
  func firstPaint(_ document: MarkdownDocument, isSigned: Bool) async -> Timing {
    let started = CFAbsoluteTimeGetCurrent()
    let documentView = PreviewDocumentView(
      textInset: 22,
      signature: { [artwork] in isSigned ? PreviewSignature(artwork: artwork) : nil })
    documentView.appearance = appearance
    documentView.sealView.signatureScale = 2
    documentView.show(
      renderer.render(document, availableWidth: width, appearance: appearance), width: width,
      horizontalInset: 0)
    documentView.layoutSubtreeIfNeeded()
    paint(documentView)
    let textPainted = CFAbsoluteTimeGetCurrent()
    // Nothing of the seal may be read before the text is painted: the deferral is the product's
    // promise, and calling the same step here is how its cost is measured without the queue.
    let mountedEarly = documentView.sealView.signature != nil
    documentView.mountSignature()
    paint(documentView.sealView)
    let sealPainted = CFAbsoluteTimeGetCurrent()
    lastDocument = documentView
    return Timing(
      text: (textPainted - started) * 1000, seal: (sealPainted - textPainted) * 1000,
      mountedEarly: mountedEarly)
  }

  private func paint(_ view: NSView) {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    view.displayIgnoringOpacity(view.bounds, in: context)
    NSGraphicsContext.restoreGraphicsState()
  }
}
