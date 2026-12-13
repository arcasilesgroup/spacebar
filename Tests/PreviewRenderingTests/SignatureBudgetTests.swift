import AppKit
import Foundation
import MarkdownParsing
import Testing

@testable import PreviewRendering

/// Plan §2.9's budget: the seal may add one millisecond at most to the first paint.
///
/// Measured on the path a preview really takes, with the seal and without it in the same test:
/// render, lay out and paint the text, and, with the seal, everything the preview does for it
/// before the text's first paint. The brand's artwork is read and rasterised from nothing every
/// time, after that paint, the way the first preview of a process does it.
@MainActor
@Suite("Signature budget", .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
struct SignatureBudgetTests {
  private static let panelWidth: CGFloat = 760
  private static let runs = 12

  @Test("The seal adds no more than a millisecond to the first paint")
  func theSealFitsThePaintBudget() throws {
    let document = MarkdownParser().parse(Self.longDocument())
    let bench = PaintBench(width: Self.panelWidth)
    _ = bench.firstPaint(document, isSigned: false)

    var without: [Double] = []
    var with: [Double] = []
    for _ in 0..<Self.runs {
      without.append(bench.firstPaint(document, isSigned: false))
      with.append(bench.firstPaint(document, isSigned: true))
      #expect(bench.sealHeight == PreviewSeal.signature.height, "the seal was never mounted")
    }

    #expect(bench.isOnTextKit2, "the bench measured a TextKit 1 view, not a preview's")
    // A paint is only ever slowed down by the machine, never sped up: the fastest of each is
    // the paint itself, and their distance is what the seal costs.
    let added = (with.min() ?? 0) - (without.min() ?? 0)
    #expect(
      added <= 1.0,
      Comment(
        rawValue:
          "the seal added \(String(format: "%.3f", added)) ms to the first paint (budget 1 ms; "
          + "with: \(with.map { String(format: "%.2f", $0) }.joined(separator: ", ")); "
          + "without: \(without.map { String(format: "%.2f", $0) }.joined(separator: ", ")))"
      ))
  }

  /// A document long enough that painting it costs what a real file costs, and free of
  /// formulas: a typeset formula is an image drawn once and measured here as noise.
  private static func longDocument() -> String {
    let paragraph = """
      A preview is drawn, not composed: the text arrives as characters and attributes, and the \
      panel paints them. This paragraph is repeated to reach a length a person actually reads.
      """
    var markdown = (1...120).map { "## Section \($0)\n\n\(paragraph)\n\n- one\n- two\n" }
    markdown.append("```swift\nlet answer = 42\nprint(answer)\n```\n")
    markdown.append("| column | another |\n|---|---|\n| 1 | 2 |\n")
    return markdown.joined(separator: "\n")
  }
}

/// One text view, one seal view and one bitmap, reused: what is measured is laying out and
/// painting a document, never allocating the surface it is painted on.
@MainActor
private final class PaintBench {
  private let textView: PreviewTextView
  private let sealView = PreviewSealView()
  private let context: NSGraphicsContext
  private let appearance = NSAppearance(named: .aqua) ?? .currentDrawing()
  private let renderer = MarkdownRenderer()
  private let width: CGFloat
  private var isMountPending = false

  init(width: CGFloat) {
    self.width = width
    textView = PreviewTextView(frame: NSRect(x: 0, y: 0, width: width, height: 0))
    textView.isVerticallyResizable = true
    textView.textContainer?.containerSize = NSSize(
      width: width, height: CGFloat.greatestFiniteMagnitude)
    textView.appearance = appearance
    sealView.appearance = appearance
    sealView.signatureScale = 2
    let pixels = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: Int(width) * 2, pixelsHigh: 4000, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0)!
    context = NSGraphicsContext(bitmapImageRep: pixels)!
    context.cgContext.scaleBy(x: 2, y: 2)
  }

  /// Whether the text view is still the TextKit 2 view a preview paints with.
  var isOnTextKit2: Bool { textView.textLayoutManager != nil }

  /// The room the seal was given by the last paint: none until it is mounted.
  var sealHeight: CGFloat { sealView.frame.height }

  /// A preview's first paint, in milliseconds, from rendering the document to the text on
  /// screen. A signed preview asks for its seal the way the extension does, once the text has
  /// been drawn; the seal is then mounted from artwork read and rasterised from nothing.
  func firstPaint(_ document: MarkdownDocument, isSigned: Bool) -> Double {
    sealView.signature = nil
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    defer { NSGraphicsContext.restoreGraphicsState() }

    let started = CFAbsoluteTimeGetCurrent()
    let preview = renderer.render(document, availableWidth: width, appearance: appearance)
    textView.show(preview)
    if isSigned {
      textView.afterNextDraw = { [unowned self] in isMountPending = true }
    }
    textView.layoutSubtreeIfNeeded()
    layOut()
    textView.displayIgnoringOpacity(textView.bounds, in: context)
    let elapsed = CFAbsoluteTimeGetCurrent() - started

    if isMountPending {
      isMountPending = false
      sealView.signature = PreviewSignature(
        artwork: SealArtwork(brandFolder: TestRepository.brandFolder))
      layOut()
      sealView.displayIgnoringOpacity(sealView.bounds, in: context)
    }
    return elapsed * 1000
  }

  private func layOut() {
    let layout = PreviewDocumentLayout(
      width: width, inset: textView.textContainerInset.height,
      textHeight: textView.frame.height, sealHeight: sealView.fittingHeight)
    textView.frame = layout.text
    sealView.frame = layout.seal
  }
}
