import AppKit

/// The text view a preview draws into: AppKit's own text, plus the shapes a document asks for.
///
/// The shapes are drawn behind the glyphs from the layout the text view already computed, so
/// they follow scrolling, wrapping and selection for free, and a shape never becomes a
/// character a person can copy.
public final class PreviewTextView: NSTextView {
  /// What is being shown: the text is set on the text storage, the decorations are kept here
  /// because a shape is not an attribute of any character.
  public var preview: RenderedPreview? {
    didSet { needsDisplay = true }
  }

  /// Whether the text changed since the last paint and its layout has to be built again.
  private var needsTextLayout = false

  /// The size the layout was last invalidated at: TextKit refines the text view's height after
  /// a layout, and that new height needs its own layout to paint.
  private var laidOutSize = NSSize.zero

  public var style = PreviewStyle.standard
  public var theme = SemanticTheme()

  /// Called when the appearance under the view changed. A formula is drawn into an image and
  /// an image keeps the colour it was drawn with, so light turning to dark is a reason to
  /// draw the document again rather than to leave a dark formula on a dark background.
  public var onAppearanceChange: (@MainActor () -> Void)?

  public override func viewDidChangeEffectiveAppearance() {
    super.viewDidChangeEffectiveAppearance()
    onAppearanceChange?()
  }

  /// Called once, the next time the text view draws, and then forgotten: what a preview adds
  /// after its document, such as the signature, waits for the text's first paint. It is called
  /// from inside that paint, so whatever it starts belongs on the next turn of the main queue.
  public var afterNextDraw: (@MainActor () -> Void)?

  /// Shows a rendered preview, replacing whatever was there.
  public func show(_ preview: RenderedPreview) {
    self.preview = preview
    textStorage?.setAttributedString(preview.text)
    needsTextLayout = true
  }

  public override func drawBackground(in dirtyRect: NSRect) {
    super.drawBackground(in: dirtyRect)
    draw(decorationsIn: dirtyRect)
    guard let afterNextDraw else { return }
    self.afterNextDraw = nil
    afterNextDraw()
  }

  // MARK: - Drawing

  /// Invalidates the layout of new text or of a text view whose height TextKit changed, so the
  /// layout is built at the size the view has now.
  private func layOutTextIfNeeded() {
    let size = frame.size
    guard needsTextLayout || size != laidOutSize else { return }
    needsTextLayout = false
    laidOutSize = size
    guard let layoutManager = textLayoutManager else { return }
    layoutManager.invalidateLayout(for: layoutManager.documentRange)
  }

  /// Asks TextKit to build the layout of the text shown last again, once the text view has
  /// the height the document layout gave it.
  public func refreshTextLayout() {
    layOutTextIfNeeded()
  }

  private func draw(decorationsIn dirtyRect: NSRect) {
    guard let preview, !preview.decorations.isEmpty,
      let layoutManager = textLayoutManager,
      let contentStorage = layoutManager.textContentManager as? NSTextContentStorage
    else { return }

    var shapes: [Int: NSRect] = [:]
    let origin = textContainerOrigin
    layoutManager.enumerateTextLayoutFragments(
      from: layoutManager.textViewportLayoutController.viewportRange?.location,
      options: [.ensuresLayout, .estimatesSize]
    ) { fragment in
      let frame = fragment.layoutFragmentFrame.offsetBy(dx: origin.x, dy: origin.y)
      // The viewport is walked in order, so the first fragment past the dirty rect ends it.
      guard frame.minY < dirtyRect.maxY else { return false }
      guard frame.maxY > dirtyRect.minY else { return true }
      let characters = characterRange(of: fragment, in: contentStorage)
      for (index, decoration) in preview.decorations.enumerated()
      where Self.intersects(decoration.range, characters) {
        shapes[index] = shapes[index]?.union(frame) ?? frame
      }
      return true
    }

    for (index, frame) in shapes {
      draw(preview.decorations[index], behind: frame)
    }
  }

  /// Whether two character ranges share a character.
  private static func intersects(_ first: NSRange, _ second: NSRange) -> Bool {
    first.location < second.location + second.length
      && second.location < first.location + first.length
  }

  /// The characters a layout fragment covers, in the text storage's own coordinates.
  private func characterRange(
    of fragment: NSTextLayoutFragment, in contentStorage: NSTextContentStorage
  ) -> NSRange {
    let start = contentStorage.offset(
      from: contentStorage.documentRange.location, to: fragment.rangeInElement.location)
    let end = contentStorage.offset(
      from: contentStorage.documentRange.location, to: fragment.rangeInElement.endLocation)
    return NSRange(location: start, length: max(end - start, 0))
  }

  private func draw(_ decoration: RenderedDecoration, behind frame: NSRect) {
    let leading = textContainerOrigin.x + decoration.leadingInset
    let available = max((textContainer?.size.width ?? frame.width) - decoration.leadingInset, 0)
    let band = NSRect(x: leading, y: frame.minY, width: available, height: frame.height)

    switch decoration.kind {
    case .codeBlock:
      fill(band.insetBy(dx: 0, dy: -style.codePadding.top / 2))
    case .frontMatter:
      fill(band.insetBy(dx: 0, dy: -style.codePadding.top / 2))
    case .quoteBar:
      let bar = NSRect(
        x: leading, y: frame.minY, width: style.quoteBarWidth, height: frame.height)
      theme.quoteBar.setFill()
      NSBezierPath(roundedRect: bar, xRadius: 1.5, yRadius: 1.5).fill()
    case .tableHeaderRule:
      theme.rule.withAlphaComponent(0.6).setFill()
      NSRect(x: leading, y: frame.maxY - 4, width: available, height: 1).fill()
    case .thematicBreak:
      theme.rule.withAlphaComponent(0.55).setFill()
      NSRect(x: leading + 6, y: frame.midY, width: max(available - 12, 0), height: 1).fill()
    }
  }

  private func fill(_ band: NSRect) {
    guard band.height > 0, band.width > 0 else { return }
    theme.blockFill.setFill()
    NSBezierPath(
      roundedRect: band, xRadius: style.codeBlockRadius, yRadius: style.codeBlockRadius
    ).fill()
  }
}
