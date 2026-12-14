import Foundation

/// Whether a run of bytes is text, answered from the smallest amount of the file that can
/// answer it.
///
/// A previewer that claims untyped files is offered every binary on the disk, so the check
/// that turns one away has to be the first thing it does and the cheapest: a NUL byte is the
/// one signal that is both universal — no text encoding in use puts a zero in its content —
/// and free, one pass with `memchr` over a window small enough never to touch the disk twice.
public enum TextDetection {
  /// How much of a file is inspected before deciding it is text. The plan's number: eight
  /// kilobytes decide, and the rest of a large file is read only once the answer is text.
  public static let sniffedByteCount = 8 << 10

  /// Whether these leading bytes can be drawn as text.
  public static func isText(_ leadingBytes: Data) -> Bool {
    firstNulByte(in: leadingBytes) == nil
  }

  /// A byte-order mark this file starts with, which is how a UTF-16 file announces itself
  /// before any NUL byte can be mistaken for a binary.
  public enum ByteOrderMark: Sendable {
    case utf16LittleEndian
    case utf16BigEndian

    /// The mark's own two bytes, which are not text and are dropped before decoding.
    var byteCount: Int { 2 }
  }

  /// The eight bytes every binary property list starts with. A `bplist00` file is full of NUL
  /// bytes, so the text sniff would decline it — and the preview would get worse for a file
  /// macOS types as a property list.
  public static func opensBinaryPropertyList(_ bytes: Data) -> Bool {
    bytes.starts(with: Array("bplist00".utf8))
  }

  /// The byte-order mark the file starts with, or nil. Read from the first two bytes, so a
  /// megabyte of binary is still decided in one `read`.
  public static func byteOrderMark(in bytes: Data) -> ByteOrderMark? {
    guard bytes.count >= 2 else { return nil }
    let first = bytes[bytes.startIndex]
    let second = bytes[bytes.index(after: bytes.startIndex)]
    if first == 0xFF, second == 0xFE { return .utf16LittleEndian }
    if first == 0xFE, second == 0xFF { return .utf16BigEndian }
    return nil
  }

  /// Where the first NUL byte is, or nil when there is none.
  public static func firstNulByte(in bytes: Data) -> Int? {
    bytes.withUnsafeBytes { buffer -> Int? in
      guard let base = buffer.baseAddress, !buffer.isEmpty else { return nil }
      guard let found = memchr(base, 0, buffer.count) else { return nil }
      return base.distance(to: found)
    }
  }
}
