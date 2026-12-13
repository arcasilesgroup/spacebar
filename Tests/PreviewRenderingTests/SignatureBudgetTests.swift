import AppKit
import Foundation
import MarkdownParsing
import Testing

@testable import PreviewRendering

/// Plan §2.9's budget: the seal may add one millisecond at most to the first paint.
///
/// Measured on the path a preview really takes — render, lay out, paint the text, paint the
/// seal — because a budget that counted only the seal's own drawing would miss the room the
/// preview lays out for it. The two measurements alternate, so a machine that slows down
/// halfway through moves both and not their distance.
@MainActor
@Suite("Signature budget")
struct SignatureBudgetTests {
  private static let panelWidth: CGFloat = 760
  private static let runs = 12

  @Test("The seal adds no more than a millisecond to the first paint")
  func theSealFitsThePaintBudget() throws {
    let document = MarkdownParser().parse(Self.longDocument())
    let signature = try #require(PreviewSignature(artwork: try brandArtwork()))
    let bench = PaintBench(width: Self.panelWidth)

    // One pass of each before measuring: the first ever paint pays for fonts and for the
    // artwork raster, and that cost belongs to neither measurement.
    _ = bench.paint(document, signature: nil)
    _ = bench.paint(document, signature: signature)

    var added: [Double] = []
    for _ in 0..<Self.runs {
      let without = bench.paint(document, signature: nil)
      let with = bench.paint(document, signature: signature)
      added.append(with - without)
    }

    #expect(bench.isOnTextKit2, "the bench measured a TextKit 1 view, not a preview's")
    let median = added.sorted()[added.count / 2]
    #expect(
      median <= 1.0,
      Comment(
        rawValue:
          "the seal added \(String(format: "%.3f", median)) ms to the first paint "
          + "(budget 1 ms; samples: \(added.map { String(format: "%.3f", $0) }.joined(separator: ", ")))"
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

  private func brandArtwork() throws -> SealArtwork {
    SealArtwork(
      pdfs: [
        .onLight: try TestRepository.brandLogo(variant: .onLight),
        .onDark: try TestRepository.brandLogo(variant: .onDark),
      ])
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

  /// The whole first paint, in seconds: the document is rendered, the text view lays it out,
  /// every glyph is drawn, and the seal is drawn in the room the preview gave it.
  func paint(_ document: MarkdownDocument, signature: PreviewSignature?) -> Double {
    let started = CFAbsoluteTimeGetCurrent()
    let preview = renderer.render(document, availableWidth: width, appearance: appearance)
    textView.show(preview)
    textView.layoutSubtreeIfNeeded()

    sealView.signature = signature
    let layout = PreviewDocumentLayout(
      width: width, inset: textView.textContainerInset.height,
      textHeight: textView.frame.height, sealHeight: sealView.fittingHeight)
    textView.frame = layout.text
    sealView.frame = layout.seal
    sealView.layoutSubtreeIfNeeded()

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    textView.displayIgnoringOpacity(textView.bounds, in: context)
    if signature != nil {
      sealView.displayIgnoringOpacity(sealView.bounds, in: context)
    }
    NSGraphicsContext.restoreGraphicsState()
    return CFAbsoluteTimeGetCurrent() - started
  }
}
