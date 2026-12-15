import AppKit

/// The scrolling document both entry points show a file in: the Quick Look extension's panel
/// and the app's own window. It owns the scroll, the document, the signature band both share
/// and the one layout rule they follow: the text scrolls in the area above, and the Arcasiles
/// signature stays at the bottom of the canvas, in a band the scroll never enters.
public final class PreviewCanvasView: NSView {
  /// The text view inside the canvas, which a window makes first responder to give the document
  /// focus and its keyboard scrolling.
  public var textView: PreviewTextView { documentView.textView }

  /// The Arcasiles signature, shown at the bottom of the canvas whenever it holds the band plus
  /// 120 points of text, or nothing at all when the person turned it off, the build carries no
  /// brand artwork, or the canvas is shorter than that.
  public let sealView = PreviewSealView()

  private let documentView: PreviewDocumentView
  private let scrollView = NSScrollView()
  private let renderer = PreviewRenderer()
  /// The signature to show, read only after the text's first paint. Nil draws none.
  private let signature: @MainActor () -> PreviewSignature?
  private var content: PreviewContent?
  private var isTruncated = false
  private var renderedWidth: CGFloat = 0

  public init(textInset: CGFloat = 22, signature: @escaping @MainActor () -> PreviewSignature?) {
    self.signature = signature
    documentView = PreviewDocumentView(textInset: textInset)
    super.init(frame: .zero)

    let textView = documentView.textView
    textView.isEditable = false
    textView.isSelectable = true
    textView.drawsBackground = false
    textView.style = renderer.style
    // The text starts exactly at the container's edge, so a code block's band and the words
    // inside it line up to the point.
    textView.textContainer?.lineFragmentPadding = 0
    textView.onAppearanceChange = { [weak self] in
      // A formula is drawn into an image, and an image keeps the colour it was drawn with.
      self?.renderedWidth = 0
      self?.render()
    }

    scrollView.hasVerticalScroller = true
    scrollView.autohidesScrollers = true
    scrollView.drawsBackground = false
    scrollView.documentView = documentView
    addSubview(scrollView)
    addSubview(sealView)
    scrollView.contentView.postsFrameChangedNotifications = true
    NotificationCenter.default.addObserver(
      self, selector: #selector(clipViewFrameDidChange),
      name: NSView.frameDidChangeNotification, object: scrollView.contentView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("the preview canvas is made in code, never loaded from an archive")
  }

  /// The canvas is laid out from its top, so the scroll comes first and the signature band
  /// below it.
  public override var isFlipped: Bool { true }

  /// Replaces what the canvas shows and lays it out again at the current width.
  public func show(_ content: PreviewContent, isTruncated: Bool) {
    self.content = content
    self.isTruncated = isTruncated
    renderedWidth = 0
    render()
  }

  /// Asks the signature closure again, so turning the setting off takes the seal away from an
  /// open window and hands its band back to the text, and turning it on mounts it again.
  public func refreshSignature() {
    sealView.signature = signature()
    layOut()
  }

  /// Reads the signature, gives it its band at the bottom of the canvas and leaves it to be
  /// painted. The deferral in `render` calls this on the turn of the main queue after the
  /// text's first paint; a measure of what the seal costs calls it directly, so a busy
  /// machine's scheduler is not part of the number.
  func mountSignature() {
    guard sealView.signature == nil, let signature = signature() else { return }
    sealView.signature = signature
    layOut()
  }

  /// Scrolls by most of a page, for the keyboard a window gives focus to.
  public func scrollPage(down: Bool) {
    let clip = scrollView.contentView
    let page = clip.bounds.height * 0.9
    let furthest = max(documentView.frame.height - clip.bounds.height, 0)
    let target = min(max(clip.bounds.origin.y + (down ? page : -page), 0), furthest)
    clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: target))
    scrollView.reflectScrolledClipView(clip)
  }

  /// Keeps wheel and trackpad scrolling alive over the seal band, which sits outside the
  /// scroll view.
  public override func scrollWheel(with event: NSEvent) {
    scrollView.scrollWheel(with: event)
  }

  public override func layout() {
    super.layout()
    layOut()
    render()
  }

  /// A window resizes the canvas by changing its frame, and the scroll's width follows the
  /// canvas in the same breath: laying out here means the clip view that follows is already
  /// the width the text is about to be rendered for.
  public override func setFrameSize(_ newSize: NSSize) {
    super.setFrameSize(newSize)
    layOut()
  }

  @objc private func clipViewFrameDidChange(_ notification: Notification) {
    render()
  }

  /// Puts the scroll above and the signature band at the bottom of the canvas, the height the
  /// seal needs. With no signature the band is empty and the scroll takes the whole canvas.
  private func layOut() {
    let layout = PreviewCanvasLayout(size: bounds.size, sealHeight: sealView.fittingHeight)
    scrollView.frame = layout.scroll
    sealView.frame = layout.seal
  }

  /// Lays the document out again for the width the canvas now has. A table's columns and a
  /// band's width are measured in points, so a resize is a new layout, never a repaint.
  private func render() {
    guard let content else { return }
    let width = scrollView.contentSize.width
    guard abs(width - renderedWidth) > 0.5 else { return }
    renderedWidth = width
    let inset = renderer.style.horizontalInset(forWidth: width)
    let availableWidth = max(width - 2 * inset, 0)
    documentView.show(
      renderer.render(
        content, availableWidth: availableWidth, isTruncated: isTruncated,
        appearance: effectiveAppearance),
      width: width, horizontalInset: inset)
    requestSignatureAfterFirstPaint()
  }

  /// Asks for the signature only once the text has been drawn: reading and rasterising the
  /// brand's logo is work the person waiting for the document never waits for.
  private func requestSignatureAfterFirstPaint() {
    guard sealView.signature == nil else { return }
    documentView.textView.afterNextDraw = { [weak self] in
      DispatchQueue.main.async { self?.mountSignature() }
    }
  }
}

/// Where a preview canvas puts the text it scrolls and the signature it keeps in view.
///
/// The signature is a band at the bottom of the canvas, never part of the document: the scroll
/// ends where the band begins, so no line can sit under the seal and the last line can always
/// be scrolled above it. The band is the seal's own 99 points — 40 of air above the logo, the
/// logo, 8, the amber AccentLine and 24 of bottom margin — and it is nothing at all when a
/// preview shows no signature or the canvas is shorter than the band plus 120 points of text:
/// both hand those points back to the text, and the seal never shows clipped.
///
/// Both rects are in the flipped coordinates of the canvas: y counts down from its top.
public struct PreviewCanvasLayout: Equatable, Sendable {
  /// The area the scroll view covers, from the top of the canvas to the top of the seal band.
  public let scroll: NSRect
  /// The band at the bottom of the canvas that keeps the signature in view.
  public let seal: NSRect

  /// The least scroll height the canvas keeps when it shows the seal band.
  private static let minimumTextHeight: CGFloat = 120

  /// - Parameter size: the canvas's own size.
  /// - Parameter sealHeight: the room the signature needs, or zero when there is none.
  public init(size: NSSize, sealHeight: CGFloat) {
    let height = max(size.height, 0)
    let width = max(size.width, 0)
    // The seal shows only when the canvas holds the whole band plus at least 120 points of
    // text; a shorter canvas hides it and gives the text everything.
    let needed = max(sealHeight, 0)
    let band = height >= needed + Self.minimumTextHeight ? needed : 0
    scroll = NSRect(x: 0, y: 0, width: width, height: height - band)
    seal = NSRect(x: 0, y: height - band, width: width, height: band)
  }
}
