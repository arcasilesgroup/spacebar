import AppKit

/// What a preview's scroll view scrolls: the document's text, from its top to its last line.
///
/// The text view sizes itself through TextKit 2, which refines the height of regions it had only
/// estimated, so the document is laid out again whenever the text view's frame changes. The
/// signature is not part of it: `PreviewCanvasView` keeps the seal in a fixed band at the bottom
/// of the canvas, outside the scroll, so it stays in view while the canvas holds it and the
/// document is never taller than the text it holds.
public final class PreviewDocumentView: NSView {
  public let textView = PreviewTextView()

  /// The inset above and below the text, which is the panel's own air and nothing else.
  private let textInset: CGFloat
  private var width: CGFloat = 0

  public init(textInset: CGFloat) {
    self.textInset = textInset
    super.init(frame: .zero)
    textView.isVerticallyResizable = true
    textView.isHorizontallyResizable = false
    textView.textContainer?.widthTracksTextView = true
    textView.textContainer?.containerSize = NSSize(
      width: 0, height: CGFloat.greatestFiniteMagnitude)
    textView.postsFrameChangedNotifications = true
    addSubview(textView)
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
  }

  @objc private func textFrameDidChange(_ notification: Notification) {
    layOut()
  }

  /// The text exactly as tall as the text view made itself, which is its text plus its own
  /// insets: never taller, so the last line can always be scrolled into view above the
  /// signature band, and never shorter, so no line is cut away at the bottom of the scroll.
  ///
  /// Asking the text view's `layoutManager` for the used rect instead would turn it into a
  /// TextKit 1 view for good, losing lazy layout and the decorations drawn from its
  /// `textLayoutManager`.
  private func layOut() {
    let textHeight = textView.frame.height
    setFrameSize(NSSize(width: width, height: textHeight))
    textView.frame = NSRect(x: 0, y: 0, width: width, height: textHeight)
  }
}
