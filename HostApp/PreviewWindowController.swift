import AppKit
import PreviewCore
import PreviewRendering

/// One preview in its own window: for the files Quick Look cannot show through the extension
/// (`.ts`, `.mts`) and for anything the person opens with Spacebar directly. It renders through
/// the same engine and shows the same signature as a Finder preview.
@MainActor
final class PreviewWindowController: NSWindowController, NSWindowDelegate {
  let fileURL: URL
  var onClose: (() -> Void)?

  private let canvas: PreviewCanvasView
  private var keyMonitor: Any?

  init(fileURL: URL) throws {
    self.fileURL = fileURL
    let resolved: ResolvedPreview
    switch try PreviewContentLoader().resolve(fileAt: fileURL) {
    case .decline(let reason):
      throw reason
    case .show(let preview):
      resolved = preview
    }

    canvas = PreviewCanvasView(textInset: 28, signature: HostSignature.current)
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 900, height: 700),
      styleMask: [.titled, .closable, .miniaturizable, .resizable],
      backing: .buffered,
      defer: false)
    window.title = fileURL.lastPathComponent
    window.representedURL = fileURL
    window.minSize = NSSize(width: 480, height: 320)
    window.isReleasedWhenClosed = false
    super.init(window: window)

    window.delegate = self
    window.contentView = canvas
    canvas.frame = NSRect(origin: .zero, size: window.contentLayoutRect.size)
    window.initialFirstResponder = canvas.textView
    canvas.show(resolved.content, isTruncated: resolved.isTruncated)
    window.center()
    installKeyMonitor()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("preview windows are made in code, never loaded from an archive")
  }

  override func showWindow(_ sender: Any?) {
    super.showWindow(sender)
    window?.makeFirstResponder(canvas.textView)
  }

  /// Re-asks the signature setting so the seal disappears or returns while the window is open.
  func refreshSignature() {
    canvas.refreshSignature()
  }

  func windowWillClose(_ notification: Notification) {
    removeKeyMonitor()
    onClose?()
  }

  // MARK: - Keyboard

  /// Escape closes the window; Space pages the document the way a preview does; Command-W
  /// reaches a window SwiftUI built no Close command for.
  private func installKeyMonitor() {
    keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      guard let self, event.window === self.window else { return event }
      return self.handleKey(event)
    }
  }

  private func removeKeyMonitor() {
    guard let keyMonitor else { return }
    NSEvent.removeMonitor(keyMonitor)
    self.keyMonitor = nil
  }

  private func handleKey(_ event: NSEvent) -> NSEvent? {
    if event.keyCode == 53 {
      window?.close()
      return nil
    }
    if event.keyCode == 13, event.modifierFlags.contains(.command) {
      window?.close()
      return nil
    }
    let ignoredModifiers: NSEvent.ModifierFlags = [.command, .control, .option]
    if event.keyCode == 49, event.modifierFlags.isDisjoint(with: ignoredModifiers) {
      canvas.scrollPage(down: !event.modifierFlags.contains(.shift))
      return nil
    }
    return event
  }
}

/// The preview windows the app has open, so each stays alive while its window does and every one
/// of them can be told when the signature preference changes.
@MainActor
final class PreviewWindowManager {
  static let shared = PreviewWindowManager()

  private var controllers: [PreviewWindowController] = []

  private init() {}

  func open(_ urls: [URL]) {
    for url in urls {
      open(url)
    }
  }

  func open(_ url: URL) {
    if let existing = controllers.first(where: { $0.fileURL == url }) {
      existing.showWindow(nil)
      existing.window?.makeKeyAndOrderFront(nil)
      return
    }
    do {
      let controller = try PreviewWindowController(fileURL: url)
      controller.onClose = { [weak self, weak controller] in
        guard let self, let controller else { return }
        self.controllers.removeAll { $0 === controller }
      }
      controllers.append(controller)
      controller.showWindow(nil)
      controller.window?.makeKeyAndOrderFront(nil)
    } catch {
      report(error, for: url)
    }
  }

  func refreshSignatures() {
    for controller in controllers {
      controller.refreshSignature()
    }
  }

  /// Pick one or more files and preview them, each in its own window.
  func openFromPanel() {
    let panel = NSOpenPanel()
    panel.canChooseFiles = true
    panel.canChooseDirectories = false
    panel.allowsMultipleSelection = true
    panel.prompt = "Preview"
    guard panel.runModal() == .OK else { return }
    open(panel.urls)
  }

  private func report(_ error: Error, for url: URL) {
    let alert = NSAlert()
    alert.messageText = "Spacebar cannot preview “\(url.lastPathComponent)”"
    alert.informativeText = message(for: error)
    alert.alertStyle = .warning
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }

  private func message(for error: Error) -> String {
    switch error {
    case DeclineReason.binary:
      "Spacebar previews text files. This file is not text."
    default:
      error.localizedDescription
    }
  }
}
