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

/// The Arcasiles signature drawn after the last line of every preview: the logo, and the
/// brand's AccentLine under it (plan §2.9, variant B).
///
/// It is drawn in the room it reserves, never over the document, so reading costs nothing and
/// the end of a preview is the only place the brand appears. The numbers are the plan's
/// anatomy in points, and they are a scale of their own: the seal does not grow with the body
/// text, because the brand mark is a fixed mark.
public struct PreviewSeal: Sendable, Equatable {
  /// Air between the last line of the document and the logo.
  public var airAbove: CGFloat = 40
  public var logoHeight: CGFloat = 24
  /// Air between the logo and the AccentLine.
  public var gap: CGFloat = 8
  public var accentLineWidth: CGFloat = 24
  public var accentLineHeight: CGFloat = 3
  /// Air between the AccentLine and the end of the scroll.
  public var marginBelow: CGFloat = 24
  public var accentColor = BrandColor.amber

  /// The brand file's own shape: the wordmark, 607 wide by 405 high, trimmed.
  static let logoAspectRatio: CGFloat = 607 / 405

  public init() {}

  public static let signature = PreviewSeal()

  /// The room the seal reserves at the end of the text: 99 points.
  public var height: CGFloat {
    airAbove + logoHeight + gap + accentLineHeight + marginBelow
  }

  /// The logo's width at `logoHeight`: 36 points, which is the file's own proportion.
  public var logoWidth: CGFloat { (logoHeight * Self.logoAspectRatio).rounded() }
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
  /// The extension carries it as an optional resource, so a fork that removes the folder passes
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

  /// The vector file turned into one bitmap, at the resolution it will be drawn at and at the
  /// size in points the seal reserves for it.
  private static func rasterise(_ pdf: Data, height: CGFloat, pixelHeight: Int) -> NSImage? {
    guard let artwork = NSImage(data: pdf), artwork.size.height > 0 else { return nil }
    let aspect = artwork.size.width / artwork.size.height
    let pointSize = CGSize(width: height * aspect, height: height)
    let pixelsWide = max(Int((CGFloat(pixelHeight) * aspect).rounded()), 1)
    let pixelSize = CGSize(width: pixelsWide, height: pixelHeight)
    var proposed = NSRect(origin: .zero, size: pixelSize)
    guard let vector = artwork.cgImage(forProposedRect: &proposed, context: nil, hints: nil),
      let context = CGContext(
        data: nil, width: pixelsWide, height: pixelHeight, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    context.interpolationQuality = .high
    context.draw(vector, in: CGRect(origin: .zero, size: pixelSize))
    guard let scaled = context.makeImage() else { return nil }
    return NSImage(cgImage: scaled, size: pointSize)
  }
}

/// What a preview draws at the end: the seal's geometry and the logo it paints.
///
/// It exists only when this build carries the brand's artwork, so a preview asks for one and
/// either gets a whole signature or none.
@MainActor
public struct PreviewSignature {
  public let seal: PreviewSeal
  private let artwork: SealArtwork

  /// Nil for a build that ships no brand artwork: its previews end with no seal.
  public init?(seal: PreviewSeal = .signature, artwork: SealArtwork) {
    guard !artwork.isEmpty else { return nil }
    self.seal = seal
    self.artwork = artwork
  }

  /// Rasterises the logo for both surfaces at `scale`, so the first paint finds a bitmap waiting
  /// instead of parsing a vector file: the one-millisecond budget is the paint's, and turning
  /// a PDF into pixels costs about that much on its own.
  public func prepare(scale: CGFloat) {
    for variant in SealLogoVariant.allCases {
      _ = artwork.logo(for: variant, height: seal.logoHeight, scale: scale)
    }
  }

  /// The logo to paint on a surface, or nil when this build has none for it.
  public func logo(for appearance: NSAppearance, scale: CGFloat) -> NSImage? {
    artwork.logo(
      for: SealLogoVariant.matching(appearance), height: seal.logoHeight, scale: scale)
  }
}
