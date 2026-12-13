import Foundation
import UniformTypeIdentifiers

/// Whether a file is Markdown, which is the one question this product answers before parsing.
///
/// The answer comes from the system's own type database first, so a file renamed to `.md` is
/// still read as the text it is, and from the extension second, for the extensions macOS has
/// no Markdown type for until the host app declares one.
public enum MarkdownFileType {
  /// The type macOS itself gives Markdown.
  public static let systemType = "net.daringfireball.markdown"

  /// The type the host app imports for the extensions the system does not call Markdown.
  public static let importedType = "com.arcasiles.spacebar.markdown"

  /// The extensions only the host app's imported type declares.
  public static let importedExtensions: Set<String> = [
    "mdown", "mkd", "mkdn", "mdwn", "mdtext", "mdtxt", "mdx",
  ]

  /// Every extension Markdown is written under: the two macOS knows, and the imported ones.
  public static let fileExtensions = importedExtensions.union(["md", "markdown"])

  /// Every type the extension claims, because Quick Look matches only an exact type.
  ///
  /// A `.md` file resolves to whichever Markdown type an installed app declared for it: the
  /// system's, or one an editor exports. An extension the host app imports resolves to the
  /// imported type once LaunchServices has registered the app, and until then to the dynamic
  /// type macOS derives from the extension itself, so both are claimed.
  public static let contentTypes: [String] = [
    systemType,
    "public.markdown",
    "net.ia.markdown",
    "io.typora.markdown",
    "com.unknown.md",
    importedType,
    "dyn.ah62d4rv4ge8043dts71a",  // .mdown
    "dyn.ah62d4rv4ge80445e",  // .mkd
    "dyn.ah62d4rv4ge80445er2",  // .mkdn
    "dyn.ah62d4rv4ge8043d1r2",  // .mdwn
    "dyn.ah62d4rv4ge8043dyqz6hk",  // .mdtext
    "dyn.ah62d4rv4ge8043dytb4a",  // .mdtxt
    "dyn.ah62d4rv4ge8043d2",  // .mdx
  ]

  public static func isMarkdown(_ url: URL) -> Bool {
    let pathExtension = url.pathExtension.lowercased()
    guard !pathExtension.isEmpty else { return false }
    if let type = UTType(filenameExtension: pathExtension),
      type.conforms(to: UTType(systemType) ?? .plainText)
    {
      return true
    }
    return fileExtensions.contains(pathExtension)
  }
}
