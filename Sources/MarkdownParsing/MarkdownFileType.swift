import Foundation
import UniformTypeIdentifiers

/// Whether a file is Markdown, which is the one question this product answers before parsing.
///
/// The answer comes from the system's own type database first, so a file renamed to `.md` is
/// still read as the text it is, and from the extension second, because macOS only knows the
/// Markdown type of `.md` and `.markdown` until the type catalogue of F2 declares the rest.
public enum MarkdownFileType {
  /// The type the extension claims in its `Info.plist`. F2 owns the catalogue; this phase adds
  /// the one type Markdown already has on every Mac.
  public static let contentType = "net.daringfireball.markdown"

  public static let fileExtensions: Set<String> = [
    "md", "markdown", "mdown", "mkd", "mkdn", "mdwn", "mdtext", "mdtxt", "mdx",
  ]

  public static func isMarkdown(_ url: URL) -> Bool {
    let pathExtension = url.pathExtension.lowercased()
    guard !pathExtension.isEmpty else { return false }
    if let type = UTType(filenameExtension: pathExtension),
      type.conforms(to: UTType(contentType) ?? .plainText)
    {
      return true
    }
    return fileExtensions.contains(pathExtension)
  }
}
