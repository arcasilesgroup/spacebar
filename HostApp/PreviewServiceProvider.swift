import AppKit

/// The macOS Services entry (`NSServices` in `Info.plist`): Finder hands it the selected files
/// and it opens them in Spacebar's own window, so a keyboard shortcut assigned in
/// Settings › Keyboard › Shortcuts › Services previews a `.ts` without opening Finder. When the
/// app is closed, macOS launches it to deliver the service request.
@MainActor
final class PreviewServiceProvider: NSObject {
  private let openFiles: ([URL]) -> Void

  init(openFiles: @escaping ([URL]) -> Void) {
    self.openFiles = openFiles
  }

  /// The selector `NSServices` names. The pasteboard carries file URLs from Finder.
  @objc func previewWithArcasiles(
    _ pasteboard: NSPasteboard, userData: String?,
    error: AutoreleasingUnsafeMutablePointer<NSString>
  ) {
    let urls =
      (pasteboard.readObjects(
        forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
    guard !urls.isEmpty else {
      error.pointee = "Select one or more files in Finder." as NSString
      return
    }
    openFiles(urls)
  }
}
