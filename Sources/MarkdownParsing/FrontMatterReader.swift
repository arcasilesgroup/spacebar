/// Reads the YAML front matter a Markdown file sometimes opens with, and the body after it.
///
/// Front matter is shown as a table, so this reader answers one question: which `key: value`
/// pairs does the block hold. It is not a YAML implementation — no anchors, no tags, no type
/// coercion — because a preview only has to show what the file says, and a second YAML engine
/// would be a second interpreter of the same bytes.
enum FrontMatterReader {
  /// YAML documents may close with either fence.
  private static let closingFences: Set<String> = ["---", "..."]

  /// The fields the block declared, and the Markdown that follows it.
  ///
  /// A file that does not open with front matter comes back unchanged with no fields, and so
  /// does one whose opening fence is never closed: that one is a thematic break and a
  /// paragraph, and is shown as the Markdown it is.
  static func read(from markdown: String) -> (fields: [FrontMatterField], body: String) {
    let text = markdown.hasPrefix("\u{FEFF}") ? String(markdown.dropFirst()) : markdown
    let lines = text.components(separatedBy: "\n")
    guard lines.first?.trimmed == "---" else { return ([], markdown) }
    guard
      let closingIndex = lines.indices.dropFirst().first(where: {
        closingFences.contains(lines[$0].trimmed)
      })
    else {
      return ([], markdown)
    }
    return (
      fields(in: lines[1..<closingIndex]),
      lines[(closingIndex + 1)...].joined(separator: "\n")
    )
  }

  /// The top-level keys of the block, each value flattened to the one line the table shows.
  private static func fields(in lines: ArraySlice<String>) -> [FrontMatterField] {
    var fields: [FrontMatterField] = []
    for line in lines {
      let trimmed = line.trimmed
      guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else { continue }

      if let item = sequenceItem(trimmed), let last = fields.last {
        // `- one` continues the key above it, so a tag list reads as one row.
        fields[fields.count - 1] = FrontMatterField(
          key: last.key, value: joining(last.value, unquoted(item)))
      } else if line.first?.isWhitespace == true, let last = fields.last {
        // An indented line under a key is that key's value: a nested map or a wrapped scalar.
        fields[fields.count - 1] = FrontMatterField(
          key: last.key, value: joining(last.value, unquoted(trimmed)))
      } else if let (key, value) = splitKeyValue(line), !key.isEmpty {
        fields.append(FrontMatterField(key: unquoted(key), value: unquoted(value)))
      }
    }
    return fields
  }

  /// `key: value` split at its first colon, which is where YAML ends a plain key.
  private static func splitKeyValue(_ line: String) -> (key: String, value: String)? {
    guard sequenceItem(line) == nil, let colon = line.firstIndex(of: ":") else { return nil }
    return (
      String(line[..<colon]).trimmed,
      String(line[line.index(after: colon)...]).trimmed
    )
  }

  /// `- item` in either list style.
  private static func sequenceItem(_ line: String) -> String? {
    let trimmed = line.trimmed
    guard trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") else { return nil }
    return String(trimmed.dropFirst(2)).trimmed
  }

  private static func joining(_ leading: String, _ trailing: String) -> String {
    guard !trailing.isEmpty else { return leading }
    guard !leading.isEmpty else { return trailing }
    return "\(leading), \(trailing)"
  }

  /// A quoted value is shown without its quotes: the table shows the string, not its syntax.
  private static func unquoted(_ value: String) -> String {
    for quote in ["\"", "'"] where isWrapped(value, in: quote) {
      return String(value.dropFirst().dropLast())
    }
    return value
  }

  private static func isWrapped(_ value: String, in quote: String) -> Bool {
    value.count >= 2 && value.hasPrefix(quote) && value.hasSuffix(quote)
  }
}

extension String {
  /// The line without the whitespace around it.
  fileprivate var trimmed: String {
    trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
