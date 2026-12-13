import AppKit
import Foundation
import MarkdownParsing
import Testing

@testable import PreviewRendering

/// The seal plan §2.9 asks for: the brand at the end of a preview, in the room it reserves, in
/// the two colours the canon draws it in, and in no other way.
@MainActor
@Suite("Signature")
struct SignatureTests {
  private static var light: NSAppearance { NSAppearance(named: .aqua) ?? .currentDrawing() }
  private static var dark: NSAppearance { NSAppearance(named: .darkAqua) ?? .currentDrawing() }

  // MARK: - Anatomy

  @Test("The seal is the plan's anatomy: 99 points, a 24-point logo and a 24 by 3 line")
  func theSealIsThePlansAnatomy() {
    let seal = PreviewSeal.signature
    #expect(seal.airAbove == 40)
    #expect(seal.logoHeight == 24)
    #expect(seal.gap == 8)
    #expect(seal.accentLineWidth == 24)
    #expect(seal.accentLineHeight == 3)
    #expect(seal.marginBelow == 24)
    #expect(seal.height == 99)
    #expect(seal.logoWidth == 36)
  }

  @Test("The AccentLine is the brand's amber, as the canon writes it")
  func theAccentLineIsTheBrandsAmber() {
    #expect(PreviewSeal.signature.accentColor == BrandColor(hex: 0xF9BE_4A))
    #expect(PreviewSeal.signature.accentColor == .amber)
  }

  @Test("The logo follows the surface: the dark wordmark on light, the soft one on dark")
  func theLogoFollowsTheSurface() {
    #expect(SealLogoVariant.matching(Self.light) == .onLight)
    #expect(SealLogoVariant.matching(Self.dark) == .onDark)
  }

  // MARK: - Room, and the setting

  @Test(
    "A preview that shows the signature gives it exactly the room the seal needs",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func theSealViewTakesItsOwnRoom() throws {
    let shown = sealView(
      appearance: Self.light, signature: try brandSignature())
    #expect(shown.fittingHeight == PreviewSeal.signature.height)

    let hidden = sealView(appearance: Self.light, signature: nil)
    #expect(hidden.fittingHeight == 0)
  }

  @Test("A preview with no signature paints nothing at all")
  func aPreviewWithoutASignaturePaintsNothing() throws {
    let hidden = sealView(appearance: Self.light, signature: nil)
    #expect(try paintedPixels(of: hidden, scale: 1).isEmpty)
  }

  @Test(
    "VoiceOver skips the seal: neither the logo nor the line is an element it reads",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func theSealIsDecorative() throws {
    let shown = sealView(
      appearance: Self.light, signature: try brandSignature())
    #expect(!shown.isAccessibilityElement())
    #expect(shown.accessibilityChildren()?.isEmpty ?? true)
  }

  // MARK: - Artwork

  @Test(
    "The vector file becomes one raster per surface, and stays that raster",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func theArtworkIsRasterisedOncePerSurface() throws {
    let artwork = try brandArtwork()
    let light = try #require(
      artwork.logo(for: .onLight, height: 24, scale: 2), "the brand's light logo must rasterise")
    let dark = try #require(artwork.logo(for: .onDark, height: 24, scale: 2))

    #expect(light.size.height == 24)
    #expect(abs(light.size.width - 36) < 0.1)
    #expect(light !== dark)
    #expect(artwork.logo(for: .onLight, height: 24, scale: 2) === light, "a raster is a cache")
  }

  @Test(
    "A 2x display gets a 2x raster rather than a 1x logo enlarged",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func theRasterFollowsTheDisplay() throws {
    let artwork = try brandArtwork()
    let oneX = try #require(artwork.logo(for: .onLight, height: 24, scale: 1))
    let twoX = try #require(artwork.logo(for: .onLight, height: 24, scale: 2))
    #expect(pixels(of: oneX) == NSSize(width: 36, height: 24))
    #expect(pixels(of: twoX) == NSSize(width: 72, height: 48))
  }

  @Test("A build whose brand folder holds no artwork has no seal, and paints nothing")
  func aBuildWithoutTheBrandHasNoSeal() throws {
    let fork = FileManager.default.temporaryDirectory.appending(path: "Brand-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: fork, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: fork) }
    try Data("a fork's own licence".utf8).write(to: fork.appending(path: "LICENSE"))

    for folder in [fork, nil] {
      let artwork = SealArtwork(brandFolder: folder)
      #expect(artwork.isEmpty)
      #expect(artwork.logo(for: .onLight, height: 24, scale: 2) == nil)

      let view = sealView(appearance: Self.light, signature: PreviewSignature(artwork: artwork))
      #expect(view.signature == nil)
      #expect(view.fittingHeight == 0)
      #expect(try paintedPixels(of: view, scale: 1).isEmpty)
    }
  }

  @Test(
    "The repository's brand folder yields a logo for every surface a preview paints",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func theBrandFolderHoldsEveryVariant() {
    let artwork = SealArtwork(brandFolder: TestRepository.brandFolder)
    for variant in SealLogoVariant.allCases {
      #expect(
        artwork.logo(for: variant, height: 24, scale: 2) != nil,
        "Brand/ has no \(variant.rawValue).pdf")
    }
  }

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
    let signature = try brandSignature()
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

  // MARK: - The picture

  @Test(
    "On an odd width the AccentLine still lands on whole pixels, 24 by 3 and centred",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func theSealLandsOnWholePixels() throws {
    let seal = PreviewSeal.signature
    let shown = sealView(appearance: Self.light, signature: try brandSignature(), width: 161)
    let pixels = try paintedPixels(of: shown, scale: 1)
    let lineTop = Int(seal.airAbove + seal.logoHeight + seal.gap)

    var columns: [Int] = []
    var partial = 0
    for row in lineTop..<(lineTop + Int(seal.accentLineHeight)) {
      for column in 0..<pixels.pixelsWide {
        guard let alpha = pixels.colorAt(x: column, y: row)?.alphaComponent, alpha > 0 else {
          continue
        }
        if alpha < 1 { partial += 1 }
        columns.append(column)
      }
    }
    #expect(partial == 0, "the line's edges are blurred across \(partial) pixels")
    let covered = Set(columns).sorted()
    let middle = CGFloat((covered.first ?? 0) + (covered.last ?? 0) + 1) / 2
    #expect(covered.count == Int(seal.accentLineWidth), "the line covers columns \(covered)")
    #expect(abs(middle - shown.bounds.width / 2) <= 0.5, "the line is centred on \(middle)")
  }

  @Test(
    "The seal is where the plan says: 40 points of air, the logo, 8, the line",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand))
  func theSealSitsWhereThePlanSays() throws {
    for (appearance, name) in [(Self.light, "light"), (Self.dark, "dark")] {
      let shown = sealView(
        appearance: appearance, signature: try brandSignature())
      let rows = PixelRows(try paintedPixels(of: shown, scale: 1))
      let seal = PreviewSeal.signature
      let lineTop = Int(seal.airAbove + seal.logoHeight + seal.gap)
      #expect(
        rows.amber == lineTop..<(lineTop + Int(seal.accentLineHeight)),
        Comment(rawValue: "\(name): the AccentLine is at rows \(rows.amber), not \(lineTop)"))
      #expect(
        rows.mark == Int(seal.airAbove)..<Int(seal.airAbove + seal.logoHeight),
        Comment(rawValue: "\(name): the logo covers rows \(rows.mark)"))
    }
  }

  @Test(
    "The seal is painted the same way in light and dark, at 1x and 2x",
    .enabled(if: TestRepository.hasBrand, TestRepository.noBrand), arguments: [Scale.one, .two])
  func theSealIsRecordedAtEveryScale(scale: Scale) throws {
    for (appearance, name) in [(Self.light, "light"), (Self.dark, "dark")] {
      let recorded = try sealPixels(appearance: appearance, scale: scale.value)
      let snapshot = TestRepository.snapshots.appending(path: "seal-\(name)-\(scale.name).png")

      if ProcessInfo.processInfo.environment["SPACEBAR_UPDATE_SNAPSHOTS"] == "1" {
        try recorded.write(to: snapshot)
        continue
      }
      let existing = try Data(contentsOf: snapshot)
      #expect(
        existing == recorded,
        Comment(
          rawValue:
            "the seal painted differently in \(name) at \(scale.name). Review the picture, then "
            + "record it with SPACEBAR_UPDATE_SNAPSHOTS=1 swift test"
        ))
    }
  }

  /// How a display states its scale: as the snapshot names it, and as the view asks for it.
  enum Scale: String, CaseIterable, CustomTestStringConvertible {
    case one, two

    var value: CGFloat { self == .one ? 1 : 2 }
    var name: String { self == .one ? "1x" : "2x" }
    var testDescription: String { name }
  }

  // MARK: - Helpers

  private func brandArtwork() throws -> SealArtwork {
    SealArtwork(
      pdfs: [
        .onLight: try TestRepository.brandLogo(variant: .onLight),
        .onDark: try TestRepository.brandLogo(variant: .onDark),
      ])
  }

  private func brandSignature() throws -> PreviewSignature {
    try #require(PreviewSignature(artwork: brandArtwork()))
  }

  /// The signature's own view, as a preview gives it: as wide as a panel and as tall as the
  /// seal, because the preview gives it exactly that room.
  private func sealView(
    appearance: NSAppearance, signature: PreviewSignature?, scale: CGFloat = 1,
    width: CGFloat = 160
  ) -> PreviewSealView {
    let view = PreviewSealView(
      frame: NSRect(x: 0, y: 0, width: width, height: PreviewSeal.signature.height))
    view.appearance = appearance
    view.signatureScale = scale
    view.signature = signature
    return view
  }

  /// The seal as it is painted, as an image, at `scale` pixels per point.
  private func paintedPixels(of view: PreviewSealView, scale: CGFloat) throws -> NSBitmapImageRep {
    let pixels = try #require(
      NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(view.frame.width * scale),
        pixelsHigh: Int(view.frame.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
        bitsPerPixel: 0))
    let context = try #require(NSGraphicsContext(bitmapImageRep: pixels))
    context.cgContext.scaleBy(x: scale, y: scale)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    view.effectiveAppearance.performAsCurrentDrawingAppearance {
      view.displayIgnoringOpacity(view.bounds, in: context)
    }
    NSGraphicsContext.restoreGraphicsState()
    return pixels
  }

  private func sealPixels(appearance: NSAppearance, scale: CGFloat) throws -> Data {
    let view = sealView(
      appearance: appearance, signature: try brandSignature(),
      scale: scale)
    return try #require(
      try paintedPixels(of: view, scale: scale).representation(using: .png, properties: [:]))
  }

  /// How many pixels a raster actually carries, whatever it claims its size in points is.
  private func pixels(of image: NSImage) -> NSSize {
    var proposed = NSRect(origin: .zero, size: image.size)
    guard let raster = image.cgImage(forProposedRect: &proposed, context: nil, hints: nil) else {
      return .zero
    }
    return NSSize(width: raster.width, height: raster.height)
  }
}

/// Which rows of a painted seal hold the AccentLine's amber and the logo's ink, counted from the
/// top, and which pixels were painted at all. A picture is measured where it is drawn, not where
/// the code meant it to go.
private struct PixelRows {
  let amber: Range<Int>
  let mark: Range<Int>
  let painted: Int

  init(_ pixels: NSBitmapImageRep) {
    var amberRows: [Int] = []
    var markRows: [Int] = []
    var painted = 0
    for row in 0..<pixels.pixelsHigh {
      for column in 0..<pixels.pixelsWide {
        guard let colour = pixels.colorAt(x: column, y: row)?.usingColorSpace(.sRGB),
          colour.alphaComponent > 0.5
        else { continue }
        painted += 1
        if colour.redComponent > 0.85, colour.greenComponent > 0.55,
          colour.greenComponent < 0.9, colour.blueComponent < 0.55
        {
          amberRows.append(row)
        } else {
          markRows.append(row)
        }
      }
    }
    amber = PixelRows.span(amberRows)
    mark = PixelRows.span(markRows)
    self.painted = painted
  }

  private static func span(_ rows: [Int]) -> Range<Int> {
    guard let first = rows.min(), let last = rows.max() else { return 0..<0 }
    return first..<(last + 1)
  }
}

extension NSBitmapImageRep {
  /// Whether anything was painted into this image: a preview with no signature paints nothing.
  fileprivate var isEmpty: Bool { PixelRows(self).painted == 0 }
}
