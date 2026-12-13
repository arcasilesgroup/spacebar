import AppKit
import Foundation
import MarkdownParsing
import Testing

@testable import PreviewRendering

/// Plan §2.9's budget: the seal may add one millisecond at most to the first paint.
///
/// Measured on the path a preview really takes — render, lay out and paint the text, then give
/// the seal its room and paint it — and for both paints a person waits for: the first of a
/// process, whose artwork the preview prepared when it made its view, and every later one.
@MainActor
@Suite("Signature budget", .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
struct SignatureBudgetTests {
  private static let panelWidth: CGFloat = 760
  private static let runs = 12

  @Test("The seal adds no more than a millisecond to the first paint, warm or cold")
  func theSealFitsThePaintBudget() throws {
    let document = MarkdownParser().parse(Self.longDocument())
    let bench = PaintBench(width: Self.panelWidth)
    let warmSignature = try brandSignature()
    _ = bench.paint(document, signature: warmSignature)

    var warm: [Double] = []
    var cold: [Double] = []
    for _ in 0..<Self.runs {
      warm.append(bench.paint(document, signature: warmSignature))
      let fresh = try brandSignature()
      fresh.prepare(scale: PaintBench.scale)
      cold.append(bench.paint(document, signature: fresh))
    }

    #expect(bench.isOnTextKit2, "the bench measured a TextKit 1 view, not a preview's")
    for (samples, name) in [(warm, "warm"), (cold, "cold")] {
      let median = samples.sorted()[samples.count / 2]
      #expect(
        median <= 1.0,
        Comment(
          rawValue:
            "the seal added \(String(format: "%.3f", median)) ms to a \(name) first paint "
            + "(budget 1 ms; samples: "
            + "\(samples.map { String(format: "%.3f", $0) }.joined(separator: ", ")))"
        ))
    }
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

  /// A signature whose artwork has never been rasterised: what a process holds before it makes
  /// its first preview's view.
  private func brandSignature() throws -> PreviewSignature {
    try #require(PreviewSignature(artwork: SealArtwork(brandFolder: TestRepository.brandFolder)))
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
  /// The display the bench paints for, and the one the preview prepares its artwork at.
  static let scale: CGFloat = 2

  init(width: CGFloat) {
    self.width = width
    textView = PreviewTextView(frame: NSRect(x: 0, y: 0, width: width, height: 0))
    textView.isVerticallyResizable = true
    textView.textContainer?.containerSize = NSSize(
      width: width, height: CGFloat.greatestFiniteMagnitude)
    textView.appearance = appearance
    sealView.appearance = appearance
    sealView.signatureScale = Self.scale
    let pixels = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: Int(width) * 2, pixelsHigh: 4000, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0)!
    context = NSGraphicsContext(bitmapImageRep: pixels)!
    context.cgContext.scaleBy(x: 2, y: 2)
  }

  /// Whether the text view is still the TextKit 2 view a preview paints with.
  var isOnTextKit2: Bool { textView.textLayoutManager != nil }

  /// What the seal adds to a first paint, in milliseconds: the document is rendered, laid out
  /// and painted the way a preview does it, and the clock runs over everything the signature
  /// adds to that, its room in the layout and its own paint. The text paints the same with or
  /// without a seal, so timing it would only add its noise to a one-millisecond budget.
  func paint(_ document: MarkdownDocument, signature: PreviewSignature) -> Double {
    let preview = renderer.render(document, availableWidth: width, appearance: appearance)
    textView.show(preview)
    textView.layoutSubtreeIfNeeded()
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    textView.displayIgnoringOpacity(textView.bounds, in: context)

    let started = CFAbsoluteTimeGetCurrent()
    sealView.signature = signature
    let layout = PreviewDocumentLayout(
      width: width, inset: textView.textContainerInset.height,
      textHeight: textView.frame.height, sealHeight: sealView.fittingHeight)
    textView.frame = layout.text
    sealView.frame = layout.seal
    sealView.displayIgnoringOpacity(sealView.bounds, in: context)
    let elapsed = CFAbsoluteTimeGetCurrent() - started

    NSGraphicsContext.restoreGraphicsState()
    return elapsed * 1000
  }
}
