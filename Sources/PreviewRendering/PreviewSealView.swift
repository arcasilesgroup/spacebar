import AppKit

/// The Arcasiles signature at the end of a preview: the logo, and the brand's AccentLine under
/// it, drawn in the room the preview gives this view and nowhere else (plan §2.9, variant B).
///
/// It is a view rather than part of the document, so the text of a preview holds exactly what
/// the file said: nothing here can be selected, copied or read aloud, and the seal cannot be
/// mistaken for a paragraph. A preview whose build carries no brand artwork gives this view no
/// signature and nothing is drawn.
public final class PreviewSealView: NSView {
  /// The signature to draw, or nil for a view that paints nothing at all.
  public var signature: PreviewSignature? {
    didSet { needsDisplay = true }
  }

  /// The pixels per point the artwork is rasterised at. Nil follows the window, which is what a
  /// display that moves between screens asks for; a test pins it.
  public var signatureScale: CGFloat?

  /// The height this view needs to show the signature it was given: none when it has none.
  public var fittingHeight: CGFloat { signature?.seal.height ?? 0 }

  public override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    // Decorative by construction: the seal says who made the product, not what the file says.
    setAccessibilityElement(false)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("the seal is made in code, never loaded from an archive")
  }

  /// The document is laid out from its top, and so is the seal.
  public override var isFlipped: Bool { true }

  public override func hitTest(_ point: NSPoint) -> NSView? { nil }

  public override func viewDidChangeEffectiveAppearance() {
    super.viewDidChangeEffectiveAppearance()
    // The logo is a dark mark on a light preview and a soft one on a dark preview.
    needsDisplay = true
  }

  public override func viewDidChangeBackingProperties() {
    super.viewDidChangeBackingProperties()
    // The artwork is rasterised for the display it is drawn on, so a new display is a new raster.
    needsDisplay = true
  }

  public override func draw(_ dirtyRect: NSRect) {
    guard let signature, let logo = artwork(of: signature) else { return }
    let seal = signature.seal
    let scale = drawingScale
    let center = (bounds.width / 2 * scale).rounded(.down) / scale
    logo.draw(
      in: NSRect(
        x: center - seal.logoWidth / 2, y: seal.airAbove, width: seal.logoWidth,
        height: seal.logoHeight),
      from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil
    )

    seal.accentColor.color.setFill()
    NSRect(
      x: center - seal.accentLineWidth / 2, y: seal.airAbove + seal.logoHeight + seal.gap,
      width: seal.accentLineWidth, height: seal.accentLineHeight
    ).fill()
  }

  /// The pixels per point this view paints at, never less than one.
  private var drawingScale: CGFloat { max(signatureScale ?? window?.backingScaleFactor ?? 1, 1) }

  private func artwork(of signature: PreviewSignature) -> NSImage? {
    signature.logo(for: effectiveAppearance, scale: drawingScale)
  }
}

/// Where a preview puts its text, its signature, and the scroll that covers them.
///
/// The text keeps the panel's inset above and below it; the signature starts where the last
/// line ends, so the seal's 40 points of air are its own and never added to that inset. The
/// scroll ends with the signature's 24-point bottom margin, which is the last thing in a
/// preview and leaves no empty page under it.
///
/// The text's height is the one the text view gave itself: a TextKit 2 view sizes itself to
/// its text plus its insets, and asking its `layoutManager` instead would turn it into a
/// TextKit 1 view for good, losing lazy layout and the decorations drawn from its
/// `textLayoutManager`.
public struct PreviewDocumentLayout: Equatable, Sendable {
  public let text: NSRect
  public let seal: NSRect

  /// - Parameter textHeight: the text view's own height, its top and bottom insets included.
  /// - Parameter sealHeight: the room the signature needs, or zero when there is none.
  public init(width: CGFloat, inset: CGFloat, textHeight: CGFloat, sealHeight: CGFloat) {
    text = NSRect(x: 0, y: 0, width: width, height: textHeight)
    seal = NSRect(x: 0, y: textHeight - inset, width: width, height: sealHeight)
  }

  /// The height the scroll has to cover.
  public var contentHeight: CGFloat { max(text.maxY, seal.maxY) }
}
