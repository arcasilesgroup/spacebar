import AppKit

/// A colour the brand owns, kept as components rather than as an `NSColor`.
///
/// A brand colour is a constant: it does not follow the appearance, Increase Contrast or an
/// accent somebody picked in System Settings, and it is the same amber on every machine. The
/// components are what let the value be passed around and compared without a main actor.
public struct BrandColor: Sendable, Equatable {
  public let red: CGFloat
  public let green: CGFloat
  public let blue: CGFloat

  public init(red: CGFloat, green: CGFloat, blue: CGFloat) {
    self.red = red
    self.green = green
    self.blue = blue
  }

  /// A colour written the way the brand canon writes it, as `0xRRGGBB`.
  public init(hex: UInt32) {
    self.init(
      red: CGFloat((hex >> 16) & 0xFF) / 255,
      green: CGFloat((hex >> 8) & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255
    )
  }

  /// The colour, in the sRGB space the brand canon defines its values in.
  public var color: NSColor {
    NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
  }

  /// Arcasiles amber, the colour of the brand's AccentLine.
  public static let amber = BrandColor(hex: 0xF9BE_4A)
}

/// The Arcasiles signature shown at the bottom of every preview: the logo, and the brand's
/// AccentLine under it (plan §2.9, variant B).
///
/// It is drawn in the band it reserves below the scroll, never over the document, so reading
/// costs nothing and the bottom of the panel is the only place the brand appears. The numbers
/// are the plan's anatomy in points, and they are a scale of their own: the seal does not grow
/// with the body text, because the brand mark is a fixed mark. Another variant of the plan is a
/// change of these constants, not an option of the product.
struct PreviewSeal: Sendable {
  /// Air at the top of the signature band, above the logo.
  let airAbove: CGFloat = 40
  let logoHeight: CGFloat = 24
  /// Air between the logo and the AccentLine.
  let gap: CGFloat = 8
  let accentLineWidth: CGFloat = 24
  let accentLineHeight: CGFloat = 3
  /// Air between the AccentLine and the bottom of the signature band.
  let marginBelow: CGFloat = 24
  let accentColor = BrandColor.amber

  /// The brand file's own shape: the wordmark, 607 wide by 405 high, trimmed.
  static let logoAspectRatio: CGFloat = 607 / 405

  private init() {}

  static let signature = PreviewSeal()

  /// The room the signature band takes at the bottom of a preview: 99 points.
  var height: CGFloat {
    airAbove + logoHeight + gap + accentLineHeight + marginBelow
  }

  /// The logo's width at `logoHeight`: 36 points, which is the file's own proportion.
  var logoWidth: CGFloat { (logoHeight * Self.logoAspectRatio).rounded() }
}

/// Which of the brand's two logos a preview paints, named after the file that carries it.
///
/// The colours are in the artwork, not in the code: the canon draws the wordmark in `#272727`
/// on a light surface and in its soft grey `#e2e2e2` on a dark one, and recolouring it here
/// would be drawing a second logo.
public enum SealLogoVariant: String, CaseIterable, Sendable {
  /// `#272727`, for a light preview.
  case onLight = "arcasiles-group-dark"
  /// `#e2e2e2`, for a dark preview.
  case onDark = "arcasiles-group-soft"

  /// The variant a surface asks for. Increase Contrast does not change it: both greys are
  /// already past 12:1 on the surface they belong to, and a seal nobody reads is not made
  /// readable by pushing a brand colour around.
  public static func matching(_ appearance: NSAppearance) -> SealLogoVariant {
    appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .onDark : .onLight
  }
}

/// The brand's logo, rasterised once per appearance and display and kept.
///
/// A preview scrolls, and scrolling repaints: a vector file parsed into paths on every frame
/// would be work nobody asked for. The first request rasterises the logo at the size and
/// scale it will be drawn at, and every later paint is a bitmap copy.
@MainActor
public final class SealArtwork {
  private let pdfs: [SealLogoVariant: Data]
  private var rasters: [RasterKey: NSImage] = [:]

  private struct RasterKey: Hashable {
    let variant: SealLogoVariant
    let pixelHeight: Int
  }

  /// - Parameter pdfs: the brand's vector logo per variant. A build that ships no brand
  ///   artwork passes nothing: its previews have no seal and nothing else changes.
  public init(pdfs: [SealLogoVariant: Data]) {
    self.pdfs = pdfs
  }

  /// The logos a brand folder holds, each read from the file its variant names.
  ///
  /// `Brand/` belongs to Arcasiles Group and is not Apache-2.0 (see NOTICE and TRADEMARKS.md).
  /// Both bundles carry it as an optional resource, so a fork that removes the folder passes
  /// nil or a folder with no logo here, gets an empty catalogue, and every preview is drawn
  /// without a seal.
  public convenience init(brandFolder: URL?) {
    var catalogue: [SealLogoVariant: Data] = [:]
    for variant in SealLogoVariant.allCases {
      guard let brandFolder,
        let pdf = try? Data(contentsOf: brandFolder.appending(path: "\(variant.rawValue).pdf"))
      else { continue }
      catalogue[variant] = pdf
    }
    self.init(pdfs: catalogue)
  }

  /// Whether this build carries a logo at all.
  public var isEmpty: Bool { pdfs.isEmpty }

  /// The logo for a variant, drawn `height` points tall at `scale` pixels per point.
  public func logo(for variant: SealLogoVariant, height: CGFloat, scale: CGFloat) -> NSImage? {
    let key = RasterKey(
      variant: variant, pixelHeight: max(Int((height * scale).rounded()), 1))
    if let cached = rasters[key] { return cached }
    guard let pdf = pdfs[variant],
      let raster = SealArtwork.rasterise(
        pdf, height: height, pixelHeight: key.pixelHeight)
    else { return nil }
    rasters[key] = raster
    return raster
  }

  /// The vector file drawn once, straight into a bitmap at the resolution it will be painted at
  /// and at the size in points the seal reserves for it.
  private static func rasterise(_ pdf: Data, height: CGFloat, pixelHeight: Int) -> NSImage? {
    guard let provider = CGDataProvider(data: pdf as CFData),
      let page = CGPDFDocument(provider)?.page(at: 1)
    else { return nil }
    let box = page.getBoxRect(.cropBox)
    guard box.width > 0, box.height > 0 else { return nil }
    let aspect = box.width / box.height
    let pixelsWide = max(Int((CGFloat(pixelHeight) * aspect).rounded()), 1)
    guard
      let context = CGContext(
        data: nil, width: pixelsWide, height: pixelHeight, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    context.scaleBy(x: CGFloat(pixelsWide) / box.width, y: CGFloat(pixelHeight) / box.height)
    context.translateBy(x: -box.minX, y: -box.minY)
    context.drawPDFPage(page)
    guard let raster = context.makeImage() else { return nil }
    return NSImage(cgImage: raster, size: CGSize(width: height * aspect, height: height))
  }
}

/// What a preview shows at its bottom: the seal's geometry and the logo it paints.
///
/// It exists only when this build carries the brand's artwork, so a preview asks for one and
/// either gets a whole signature or none.
@MainActor
public struct PreviewSignature {
  let seal = PreviewSeal.signature
  private let artwork: SealArtwork

  /// Nil for a build that ships no brand artwork: its previews show no seal.
  public init?(artwork: SealArtwork) {
    guard !artwork.isEmpty else { return nil }
    self.artwork = artwork
  }

  /// The logo to paint on a surface, or nil when this build has none for it.
  public func logo(for appearance: NSAppearance, scale: CGFloat) -> NSImage? {
    artwork.logo(
      for: SealLogoVariant.matching(appearance), height: seal.logoHeight, scale: scale)
  }
}

/// The signature a bundle carries, read once per process from its `Brand/` folder, offered only
/// while the person's setting asks for it. A build without the brand reads an empty artwork and
/// offers nothing, so the setting has nothing to hide.
@MainActor
public final class PreviewSignatureSource {
  private let artwork: SealArtwork

  public init(brandFolder: URL?) {
    artwork = SealArtwork(brandFolder: brandFolder)
  }

  public func signature(shown: Bool) -> PreviewSignature? {
    guard shown else { return nil }
    return PreviewSignature(artwork: artwork)
  }
}
