import Foundation

/// How much of a file the previewer reads, and how much of what it reads it colours.
///
/// A Quick Look extension is judged by how fast the first frame arrives, so the preview
/// shows the beginning of a large file instead of all of it, and colours only the part it
/// can colour cheaply. Both numbers are a product decision, kept here so the entry points
/// cannot invent their own.
public struct ReadBudget: Sendable, Equatable {
  /// The largest file, in bytes, that is read at all.
  public let maximumBytes: Int

  /// The largest text, in bytes, that is coloured.
  public let highlightedBytes: Int

  /// What Arcasiles Spacebar ships: 1 MiB read, 256 KiB coloured.
  public static let standard = ReadBudget(maximumBytes: 1 << 20, highlightedBytes: 256 << 10)

  /// Colouring never reaches past reading: a caller that asks for more colour than text is
  /// clamped, so no part of the product can colour what it refused to read.
  public init(maximumBytes: Int, highlightedBytes: Int) {
    let readable = max(maximumBytes, 1)
    self.maximumBytes = readable
    self.highlightedBytes = min(max(highlightedBytes, 1), readable)
  }

  /// How many bytes of a file of `fileSize` bytes this budget reads.
  public func bytesToRead(fromFileOfSize fileSize: Int) -> Int {
    min(max(fileSize, 0), maximumBytes)
  }

  /// Whether text of `byteCount` bytes is short enough to colour.
  public func colorsText(ofByteCount byteCount: Int) -> Bool {
    byteCount <= highlightedBytes
  }
}
