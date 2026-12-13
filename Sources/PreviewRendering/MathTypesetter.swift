import AppKit
import SwiftMath

/// Typesets a formula written in LaTeX, with Core Text and the fonts the package carries.
///
/// The rendering library needs its font bundle at run time, and a Quick Look extension is a
/// bundle inside a bundle: if the resource is ever left out of the packaged extension, asking
/// the library to draw would raise an error no preview can catch. So this type answers whether
/// the fonts are reachable before anything calls the library, and a formula whose fonts are
/// missing is shown as its source instead of taking the preview down with it.
public enum MathTypesetter {
  /// Whether the fonts a formula is drawn with can be found in this process.
  public static var areFontsAvailable: Bool { fontsAvailability }
  static let fontsAvailability = fontBundlePath() != nil

  /// The longest formula handed to the typesetter, in bytes.
  public static let maximumSourceBytes = 4096
  /// The deepest a formula may nest before it is shown as its source instead.
  public static let maximumNesting = 64

  /// The formula as an image at `fontSize`, or `nil` when it cannot be typeset.
  public static func image(
    for latex: String, fontSize: CGFloat, color: NSColor
  ) -> NSImage? {
    guard isWithinTypesettingBudget(latex), areFontsAvailable,
      !latex.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else {
      return nil
    }
    let formula = MTMathImage(latex: latex, fontSize: fontSize, textColor: color)
    let (error, image) = formula.asImage()
    guard error == nil, let image, image.size.width > 0, image.size.height > 0 else { return nil }
    return image
  }

  /// Whether a formula is short and shallow enough to hand to the typesetter.
  ///
  /// The typesetter builds a formula by recursion, one level per group, per `\left`, per
  /// environment, and per command or script that takes the next token as its argument, so a
  /// file could spend the preview's stack on `{` or `\frac` repeated. The depth is
  /// over-estimated without recursion: every opener counts until it closes, and every command
  /// or script counts until an ordinary character ends the chain of arguments it started.
  public static func isWithinTypesettingBudget(_ latex: String) -> Bool {
    guard latex.utf8.count <= maximumSourceBytes else { return false }
    var openGroups = 0
    var pendingArguments = 0
    var scalars = latex.unicodeScalars[...]
    while let scalar = scalars.popFirst() {
      switch scalar {
      case "{", "[":
        openGroups += 1
      case "}", "]":
        openGroups = max(openGroups - 1, 0)
        pendingArguments = 0
      case "^", "_":
        pendingArguments += 1
      case "\\":
        let name = String(String.UnicodeScalarView(scalars.prefix(while: \.isASCIILetter)))
        scalars.removeFirst(name.unicodeScalars.count)
        switch name {
        case "":
          _ = scalars.popFirst()
          pendingArguments = 0
        case "left", "begin": openGroups += 1
        case "right", "end": openGroups = max(openGroups - 1, 0)
        default: pendingArguments += 1
        }
      case " ", "\t", "\n", "\r":
        break
      default:
        pendingArguments = 0
      }
      if openGroups + pendingArguments > maximumNesting { return false }
    }
    return true
  }

  /// The folder a run of this app keeps its resources in, which is where a package's resource
  /// bundle lands.
  private static func fontBundlePath() -> String? {
    let searchPaths =
      [Bundle.main.resourceURL, Bundle.main.bundleURL]
      .compactMap { $0?.path } + [Bundle.main.bundlePath]
    for path in searchPaths {
      let entries = (try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []
      if let bundle = entries.first(where: { $0.hasSuffix("SwiftMath.bundle") }) {
        return URL(filePath: path).appending(path: bundle).path
      }
    }
    return nil
  }
}

extension Unicode.Scalar {
  fileprivate var isASCIILetter: Bool {
    ("a"..."z").contains(self) || ("A"..."Z").contains(self)
  }
}
