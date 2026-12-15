import AppKit

/// The scrolling document both entry points show a file in: the Quick Look extension's panel
/// and the app's own window. It owns the scroll, the document and the one layout rule both
/// share: text from the top, the signature after it, and a new layout when the width or the
/// appearance changes.
public final class PreviewCanvasView: NSView {
  /// The text view inside the canvas, which a window makes first responder to give the document
  /// focus and its keyboard scrolling.
  public var textView: PreviewTextView { documentView.textView }

  private let documentView: PreviewDocumentView
  private let scrollView = NSScrollView()
  private let renderer = PreviewRenderer()
  private var content: PreviewContent?
  private var isTruncated = false
  private var renderedWidth: CGFloat = 0

  public init(textInset: CGFloat = 22, signature: @escaping @MainActor () -> PreviewSignature?) {
    documentView = PreviewDocumentView(textInset: textInset, signature: signature)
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
    scrollView.frame = bounds
    scrollView.autoresizingMask = [.width, .height]
    addSubview(scrollView)
    scrollView.contentView.postsFrameChangedNotifications = true
    NotificationCenter.default.addObserver(
      self, selector: #selector(clipViewFrameDidChange),
      name: NSView.frameDidChangeNotification, object: scrollView.contentView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("the preview canvas is made in code, never loaded from an archive")
  }

  /// Replaces what the canvas shows. The same content shown again is a no-op unless the width
  /// changed underneath it.
  public func show(_ content: PreviewContent, isTruncated: Bool) {
    self.content = content
    self.isTruncated = isTruncated
    renderedWidth = 0
    render()
  }

  /// Asks the signature closure again, so turning the setting off takes the seal away from an
  /// open window and turning it on mounts it.
  public func refreshSignature() {
    documentView.refreshSignature()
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

  public override func layout() {
    super.layout()
    render()
  }

  @objc private func clipViewFrameDidChange(_ notification: Notification) {
    render()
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
  }
}
