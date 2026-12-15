import AppKit

/// What a preview's scroll view scrolls: the document's text from the top and, once that text
/// has been painted, the signature after its last line.
///
/// The text view sizes itself through TextKit 2, which refines the height of regions it had only
/// estimated, so the document is laid out again whenever the text view's frame changes. The
/// signature is asked for only after the text's first paint, on the next turn of the main queue:
/// reading and rasterising the brand's logo is work the person waiting for the document never
/// waits for.
public final class PreviewDocumentView: NSView {
  public let textView = PreviewTextView()
  public let sealView = PreviewSealView()

  /// The inset above and below the text, which the signature's air is measured from.
  private let textInset: CGFloat
  /// The signature to mount after the first paint, read only then. Nil draws none.
  private let signature: @MainActor () -> PreviewSignature?
  private var width: CGFloat = 0

  public init(textInset: CGFloat, signature: @escaping @MainActor () -> PreviewSignature?) {
    self.textInset = textInset
    self.signature = signature
    super.init(frame: .zero)
    textView.isVerticallyResizable = true
    textView.isHorizontallyResizable = false
    textView.textContainer?.widthTracksTextView = true
    textView.textContainer?.containerSize = NSSize(
      width: 0, height: CGFloat.greatestFiniteMagnitude)
    textView.postsFrameChangedNotifications = true
    addSubview(textView)
    addSubview(sealView)
    NotificationCenter.default.addObserver(
      self, selector: #selector(textFrameDidChange), name: NSView.frameDidChangeNotification,
      object: textView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("the document is made in code, never loaded from an archive")
  }

  /// The document is laid out from its top, the way text is.
  public override var isFlipped: Bool { true }

  /// The window's layout pass is where the text view finally has its height, so the layout of
  /// the text is asked for again here: TextKit 2 kept the one it built while the view was
  /// still empty, and without this the first paint draws the decorations and no characters.
  public override func layout() {
    super.layout()
    textView.refreshTextLayout()
  }

  /// Shows a rendered document `width` points wide, its text `horizontalInset` points from
  /// either edge.
  public func show(_ preview: RenderedPreview, width: CGFloat, horizontalInset: CGFloat) {
    self.width = width
    textView.textContainerInset = NSSize(width: horizontalInset, height: textInset)
    textView.show(preview)
    layOut()
    needsLayout = true
    guard sealView.signature == nil else { return }
    textView.afterNextDraw = { [weak self] in
      DispatchQueue.main.async { self?.mountSignature() }
    }
  }

  /// Reads the signature, gives it its room and leaves it to be painted. The deferral in
  /// `show` calls this on the turn of the main queue after the text's first paint; a measure of
  /// what the seal costs calls it directly, so a busy machine's scheduler is not part of the
  /// number.
  func mountSignature() {
    guard sealView.signature == nil, let signature = signature() else { return }
    sealView.signature = signature
    layOut()
  }

  /// Applies whatever the signature closure answers with now: mounts the seal, or takes it away
  /// when the setting was turned off, and gives the document the room that leaves.
  public func refreshSignature() {
    sealView.signature = signature()
    layOut()
  }

  @objc private func textFrameDidChange(_ notification: Notification) {
    layOut()
  }

  /// The text from the top, the signature's room right after the last line on whole points,
  /// and the scroll ending where the signature's margin ends.
  private func layOut() {
    let layout = PreviewDocumentLayout(
      width: width, inset: textInset, textHeight: textView.frame.height,
      sealHeight: sealView.fittingHeight)
    setFrameSize(NSSize(width: width, height: layout.contentHeight))
    textView.frame = layout.text
    var seal = layout.seal
    seal.origin.y = seal.minY.rounded()
    sealView.frame = seal
  }
}
