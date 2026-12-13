/// One run of a Markdown block's text, with everything a renderer needs to style it.
///
/// The styling is a set of flags rather than nested nodes, so `**bold _and italic_**` arrives
/// as one run with two flags set and no renderer has to walk a tree.
public struct MarkdownInline: Sendable, Equatable {
  /// Where a run points, kept as the file wrote it and never followed.
  ///
  /// A preview opens no link and loads no image: the path stays text, so a document that
  /// arrives from anywhere cannot tell a server that it was opened.
  public enum Target: Sendable, Equatable {
    case link(destination: String)
    case image(path: String)
  }

  public let text: String
  public let isEmphasized: Bool
  public let isStrong: Bool
  public let isStruckThrough: Bool
  public let isCode: Bool
  public let target: Target?

  public init(
    text: String,
    isEmphasized: Bool = false,
    isStrong: Bool = false,
    isStruckThrough: Bool = false,
    isCode: Bool = false,
    target: Target? = nil
  ) {
    self.text = text
    self.isEmphasized = isEmphasized
    self.isStrong = isStrong
    self.isStruckThrough = isStruckThrough
    self.isCode = isCode
    self.target = target
  }

  /// Whether two runs would be painted identically, so a renderer can merge them.
  func hasSameStyling(as other: MarkdownInline) -> Bool {
    isEmphasized == other.isEmphasized && isStrong == other.isStrong
      && isStruckThrough == other.isStruckThrough && isCode == other.isCode
      && target == other.target
  }

  /// The runs a renderer receives: empties dropped, and neighbours with one styling merged, so
  /// `**bo**ld` is two runs instead of four and a snapshot reads like the sentence it shows.
  ///
  /// Each merged run's text is built once, so a paragraph of a million lines merges in one pass.
  public static func coalesced(_ runs: [MarkdownInline]) -> [MarkdownInline] {
    var merged: [MarkdownInline] = []
    var current: MarkdownInline?
    var currentText = ""
    for run in runs where !run.text.isEmpty {
      if let style = current, style.hasSameStyling(as: run) {
        currentText += run.text
        continue
      }
      if let style = current { merged.append(style.withText(currentText)) }
      current = run
      currentText = run.text
    }
    if let style = current { merged.append(style.withText(currentText)) }
    return merged
  }

  private func withText(_ text: String) -> MarkdownInline {
    MarkdownInline(
      text: text, isEmphasized: isEmphasized, isStrong: isStrong,
      isStruckThrough: isStruckThrough, isCode: isCode, target: target)
  }
}
