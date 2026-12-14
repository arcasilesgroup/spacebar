import Foundation

/// What a preview decided to do with a file, and everything the renderer needs to do it.
///
/// The decision is taken once, before anything is drawn: a preview that reads a file, then
/// reads it again to decide, spends the frame the person is waiting for.
public enum PreviewDecision: Sendable, Equatable {
  /// Draw this text.
  case show(TextPreview)

  /// Draw nothing. A binary file has no preview here; Quick Look shows its own card instead,
  /// which is the right answer for a disk image or a compiled library.
  case decline(DeclineReason)
}

/// The text a preview shows, and the two facts that change how it is drawn.
public struct TextPreview: Sendable, Equatable {
  /// The UTF-8 text of the file, cut at the reading budget.
  public let text: String

  /// Whether the file went on past the budget, so the preview can say so.
  public let isTruncated: Bool

  /// The language the name or the first line named, or nil for text that is only text.
  public let language: Language?

  /// How the file's secrets are laid out, or nil when it has none. A `.env` shows its keys and
  /// hides its secrets, because a preview is shown to whoever is in the room.
  public let secretLayout: SecretLayout?

  /// Whether values must be hidden.
  public var hidesValues: Bool { secretLayout != nil }

  public init(text: String, isTruncated: Bool, language: Language?, secretLayout: SecretLayout?) {
    self.text = text
    self.isTruncated = isTruncated
    self.language = language
    self.secretLayout = secretLayout
  }

  /// The same preview with the values in it hidden, when the file is one whose values are
  /// secret. Masking happens before anything reads the text, so a secret never reaches the
  /// highlighter, the renderer, or anything that could be logged on the way.
  public var withValuesHidden: TextPreview {
    guard let secretLayout else { return self }
    return TextPreview(
      text: SecretMasker.masking(text, laidOut: secretLayout),
      isTruncated: isTruncated,
      language: language,
      secretLayout: nil
    )
  }
}

/// Why a file gets no preview.
public enum DeclineReason: String, Sendable, Equatable, Error {
  /// The file holds bytes a text renderer cannot draw, which is what the NUL byte in its
  /// first few kilobytes means.
  case binary
}

extension DeclineReason: CustomStringConvertible {
  public var description: String {
    switch self {
    case .binary: "the file is binary"
    }
  }
}
