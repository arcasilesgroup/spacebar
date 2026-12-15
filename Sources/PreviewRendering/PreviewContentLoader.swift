import Foundation
import MarkdownParsing
import PreviewCore

/// What a previewed file became after reading and parsing it, ready for the renderer.
public struct ResolvedPreview: Sendable {
  public let content: PreviewContent
  public let isTruncated: Bool

  public init(content: PreviewContent, isTruncated: Bool) {
    self.content = content
    self.isTruncated = isTruncated
  }
}

/// The answer for one file: draw it, or say why it has no preview.
public enum PreviewResolution: Sendable {
  case show(ResolvedPreview)
  case decline(DeclineReason)
}

/// Turns a file into the content the renderer paints, the one way both entry points do it: the
/// Quick Look extension and the app's own window read, mask and parse the same file identically.
public struct PreviewContentLoader: Sendable {
  private let reader: PreviewReader

  /// The extensions the app's own window reads as TypeScript. The catalogue does not name them
  /// because macOS types a `.ts` as video and Quick Look never hands one over; the window is
  /// where such a file is read at all, so it is read as what it is.
  private static let appWindowTypescriptExtensions: Set<String> = ["ts", "mts"]

  public init(reader: PreviewReader = PreviewReader()) {
    self.reader = reader
  }

  public func resolve(fileAt url: URL) throws -> PreviewResolution {
    switch try reader.decision(forFileAt: url) {
    case .decline(let reason):
      return .decline(reason)
    case .show(let preview):
      let visible = preview.withValuesHidden
      let content: PreviewContent =
        MarkdownFileType.isMarkdown(url)
        ? .markdown(MarkdownParser().parse(visible.text))
        : .code(languageNamed(visible, for: url))
      return .show(ResolvedPreview(content: content, isTruncated: visible.isTruncated))
    }
  }

  private func languageNamed(_ preview: TextPreview, for url: URL) -> TextPreview {
    guard preview.language == nil,
      Self.appWindowTypescriptExtensions.contains(url.pathExtension.lowercased())
    else { return preview }
    return TextPreview(
      text: preview.text, isTruncated: preview.isTruncated,
      language: LanguageCatalog.typescript, secretLayout: nil)
  }
}
