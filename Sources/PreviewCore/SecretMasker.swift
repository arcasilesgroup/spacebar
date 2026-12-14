import Foundation

/// Hides the values in an environment file and keeps its keys.
///
/// A preview is what someone sees when they turn the screen around, and a `.env` is the one
/// file in a project whose whole content is secrets. So the values are hidden by default and
/// the keys stay, because a reader wants to know which variables the project expects — that is
/// the documentation half — and not what they are.
///
/// The mask **fails closed**: on a line that assigns something, everything from the separator
/// on goes, whether the key is upper case, lower case or prefixed with `export` and a tab. The
/// key rule exists only to keep *prose* visible, where the alternative is masking every comment
/// a person wrote. Four things each of which once put a value on screen:
///
/// - **The line ending.** A `.env` written on Windows ends its lines with CRLF, and Swift reads
///   `"\r\n"` as one `Character` that is not `"\n"`. Splitting on `"\n"` alone leaves the whole
///   file as a single "line", which then starts with `#` in most files and is taken for a
///   comment — every value on screen. Lines are broken on any newline instead, and the file's
///   own line endings are kept as they were.
/// - **A value that spans lines.** dotenv accepts them, in any of the three quote characters,
///   and a private key pasted into a `.env` is several lines long. A quote that does not close
///   on its line keeps masking every line after it until it does, and a backslash-escaped quote
///   does not close it — a JSON value is full of them.
/// - **A line with no separator at all.** That is a value that happens to have no `=` in it, so
///   it goes, unless the whole line is a bare key.
/// - **The note after a value.** A `#` inside a quoted value is part of the value, so the mask
///   takes the whole rest of the line rather than guessing where a note begins.
///
/// A PEM file — a private key, a certificate — has no keys to keep. When the text opens with
/// `-----BEGIN `, past a byte-order mark a Windows editor may have put first, its
/// `-----BEGIN …-----` and `-----END …-----` lines stay, so a reader sees what the file is, and
/// every other line that is not blank is masked.
public enum SecretMasker {
  /// What stands in for a value. A fixed width, so the mask does not leak how long the secret
  /// was.
  public static let mask = String(repeating: "•", count: 6)

  /// How a PEM file opens.
  private static let pemOpening = "-----BEGIN "

  /// The three characters dotenv accepts as a value's delimiter.
  private static let quoteCharacters: Set<Character> = ["\"", "'", "`"]

  /// The text with its secrets replaced by `mask`, by the rule for the way they are laid out.
  public static func masking(_ text: String, laidOut layout: SecretLayout) -> String {
    switch layout {
    case .environment:
      return maskingValues(in: text, commentsAreProse: true)
    case .assignments:
      return maskingValues(in: text, commentsAreProse: false)
    case .keyThenValue:
      return mappingLines(of: text, maskingAfterFirstWord)
    case .wholeLines:
      return mappingLines(of: text) { isBlank($0) ? $0 : mask }
    case .pemBlock:
      return mappingLines(of: text) { line in
        let body = line.drop { $0 == "\u{FEFF}" }
        return isBlank(line) || body.hasPrefix(pemOpening) || body.hasPrefix("-----END ")
          ? line : mask
      }
    }
  }

  /// The text of an environment file, with every assignment's value replaced by `mask`.
  ///
  /// Its comment lines are prose and stay readable; every other kind of file says otherwise by
  /// asking for its own layout below.
  public static func maskingValues(in text: String) -> String {
    maskingValues(in: text, commentsAreProse: true)
  }

  private static func maskingValues(in text: String, commentsAreProse: Bool) -> String {
    var openQuote: Character?
    var isContinuing = false
    return mappingLines(of: text) { line in
      masking(
        line, openQuote: &openQuote, isContinuing: &isContinuing,
        commentsAreProse: commentsAreProse)
    }
  }

  /// The line with its first word kept and everything after the space that ends it masked. A
  /// line that is one word, with no value after it, is masked whole, since that word may be the
  /// value.
  private static func maskingAfterFirstWord(_ line: String) -> String {
    let isSpace = { (character: Character) in character == " " || character == "\t" }
    let indent = line.prefix { isSpace($0) || $0 == "\u{FEFF}" }
    let rest = line.dropFirst(indent.count)
    guard let gap = rest.firstIndex(where: isSpace) else { return isBlank(line) ? line : mask }
    let spaces = rest[gap...].prefix(while: isSpace)
    return indent + rest[..<gap] + spaces + mask
  }

  /// Whether the text opens a PEM block, past a byte-order mark.
  static func opensPEMBlock(_ text: String) -> Bool {
    text.drop { $0 == "\u{FEFF}" }.hasPrefix(pemOpening)
  }

  /// The text with each line replaced by what `transform` makes of it, in order.
  ///
  /// Iterating the characters rather than splitting keeps each line's own ending: a preview
  /// that reflowed a file's newlines would be a second, quieter lie about what is in it.
  private static func mappingLines(of text: String, _ transform: (String) -> String) -> String {
    var mapped = ""
    var line = ""
    for character in text {
      if character.isNewline {
        mapped += transform(line) + String(character)
        line = ""
      } else {
        line.append(character)
      }
    }
    return mapped + transform(line)
  }

  /// One line, with its value hidden when it assigns one or continues one.
  private static func masking(
    _ line: String, openQuote: inout Character?, isContinuing: inout Bool,
    commentsAreProse: Bool
  ) -> String {
    if let quote = openQuote {
      if closesValue(line, quote: quote) { openQuote = nil }
      isContinuing = endsWithContinuation(line)
      return mask
    }
    if isContinuing {
      // The line above ended in a backslash, so this line is the rest of its value: a token
      // pasted after `KEY=…\` is a value, whatever it looks like on its own.
      isContinuing = endsWithContinuation(line)
      return isBlank(line) ? line : mask
    }
    if isBlank(line) { return line }

    if isComment(line) {
      // In an environment file prose stays visible, and only a comment that reads as an
      // assignment loses its value. In a credential file every comment is treated as an
      // assignment: `# //registry.npmjs.org/:_authToken=…` is a rotated token, not a sentence,
      // and one with no separator is a value with none, so all of it after the `#` goes.
      guard
        let separator = separator(in: line, requiringEnvironmentKey: commentsAreProse)
          ?? (commentsAreProse ? nil : line.firstIndex(of: "#"))
      else { return line }
      return masked(line, from: separator)
    }

    guard let separator = separator(in: line, requiringEnvironmentKey: false) else {
      // A line with no separator is a value with no `=` in it, and it goes — unless the whole
      // line is a bare key, which says what the project expects and nothing about a secret.
      return isBareKey(line) ? line : mask
    }
    // A line that starts with a separator has no key: everything before it is part of the
    // value, so nothing of it can be kept.

    isContinuing = endsWithContinuation(line)

    let value = line[line.index(after: separator)...]
      .drop { $0 == " " || $0 == "\t" }
    if let quote = value.first, quoteCharacters.contains(quote),
      !closesValue(String(value.dropFirst()), quote: quote)
    {
      // The value opened a quote it did not close: the lines below it are still the value.
      openQuote = quote
    }
    return masked(line, from: separator)
  }

  /// The line with everything after `separator` replaced: the key, the separator and the spaces
  /// a writer put after it stay, so `KEY = value` still reads as an assignment.
  private static func masked(_ line: String, from separator: String.Index) -> String {
    let afterSeparator = line[line.index(after: separator)...]
    let spaces = afterSeparator.prefix { $0 == " " || $0 == "\t" }
    return line[...separator] + spaces + mask
  }

  /// Whether a line closes a value that `quote` opened, ignoring escaped quotes: a JSON value
  /// is full of `\"` and none of them ends it.
  private static func closesValue(_ line: String, quote: Character) -> Bool {
    var isEscaped = false
    for character in line {
      if isEscaped {
        isEscaped = false
      } else if character == "\\" {
        isEscaped = true
      } else if character == quote {
        return true
      }
    }
    return false
  }

  /// The `=` or `:` that divides an assignment from its value, if this line holds one.
  ///
  /// dotenv accepts either, a shell file writes `export KEY=value` and may separate the two
  /// words with a tab, and a UTF-8 byte-order mark may sit at the start of the file.
  ///
  /// `requiringEnvironmentKey` is the difference between a live line and a comment: a live line
  /// is masked whatever its key looks like, while a comment is only masked when what follows the
  /// `#` reads as an assignment rather than as a sentence.
  private static func separator(
    in line: String, requiringEnvironmentKey: Bool
  ) -> String.Index? {
    var body = line[...]
    body = body.drop(while: { $0 == " " || $0 == "\t" || $0 == "\u{FEFF}" })
    if body.hasPrefix("#") {
      body = body.dropFirst().drop(while: { $0 == " " || $0 == "\t" })
    }
    if body.hasPrefix("export") {
      body = body.dropFirst("export".count).drop(while: { $0 == " " || $0 == "\t" })
    }
    guard let separator = body.firstIndex(where: { $0 == "=" || $0 == ":" }) else { return nil }
    guard requiringEnvironmentKey else { return separator }
    let key = Substring(body[body.startIndex..<separator].trimmingCharacters(in: .whitespaces))
    // dotenv does not require capitals, so a commented `lowercase=value` is an assignment too.
    // The upper-case rule is what keeps prose out of it, and prose carries its colon with words
    // around it — `# note: this is fine` — so only the `:` form has to prove it is a key.
    if body[separator] == "=" { return isWordlikeKey(key) ? separator : nil }
    return isEnvironmentKey(key) ? separator : nil
  }

  /// Whether a run of characters reads as the name of an environment variable rather than as
  /// the words of a sentence: one word, and carrying the capital or the underscore a variable
  /// name usually has.
  private static func isEnvironmentKey(_ key: Substring) -> Bool {
    isWordlikeKey(key) && key.contains { $0.isUppercase || $0 == "_" }
  }

  /// Whether a run of characters is a single word that could name a variable.
  private static func isWordlikeKey(_ key: Substring) -> Bool {
    guard let first = key.first, first.isLetter || first == "_" else { return false }
    return key.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "." || $0 == "-" }
  }

  /// Whether the line is nothing but spaces.
  private static func isBlank(_ line: String) -> Bool {
    line.allSatisfy { $0 == " " || $0 == "\t" }
  }

  /// Whether the line is a comment rather than an assignment: `# KEY=value` is prose until it
  /// assigns something.
  private static func isComment(_ line: String) -> Bool {
    line.drop(while: { $0 == " " || $0 == "\t" || $0 == "\u{FEFF}" }).hasPrefix("#")
  }

  /// Whether the line is a variable name and nothing else: `SIMPLE_NAME`, with no value to hide.
  ///
  /// Capitals, digits and underscores only. A token pasted on its own line — a provider's
  /// `ghp_…`, a `sk_live_…` — is made of the same characters but carries lower case, and it is
  /// a value, so the shape has to be narrow to be worth trusting.
  private static func isBareKey(_ line: String) -> Bool {
    var name = line[...]
    name = name.drop(while: { $0 == " " || $0 == "\t" || $0 == "\u{FEFF}" })
    if name.hasPrefix("export") {
      name = name.dropFirst("export".count).drop(while: { $0 == " " || $0 == "\t" })
    }
    name = name.drop(while: { $0 == " " || $0 == "\t" })
    guard let first = name.first, first.isUppercase || first == "_" else { return false }
    return name.allSatisfy { $0.isUppercase || $0.isNumber || $0 == "_" }
  }

  /// Whether the line ends with a backslash that is not itself escaped, which makes the next
  /// line part of the same value.
  private static func endsWithContinuation(_ line: String) -> Bool {
    var backslashes = 0
    for character in line.reversed() {
      guard character == "\\" else { break }
      backslashes += 1
    }
    return backslashes % 2 == 1
  }
}

/// How a file that holds secrets lays them out, which decides what its mask keeps. It is a
/// property of the file, read from its name or its first line, so the masker never guesses it
/// from a line: each credential file that leaked did so because its secret did not start where
/// the `.env` rule expected.
public enum SecretLayout: Sendable, Equatable {
  /// `KEY=value` or `key: value`, in an environment file: everything from the first `=` or `:`
  /// is hidden, and a comment stays readable because there a comment is a note a person wrote.
  case environment
  /// The same shape in a credential file, where a comment is very often a rotated token, so a
  /// comment line is masked like a live one. A `.npmrc`, a `.pgpass`, a `.pypirc`.
  case assignments
  /// `key value`, separated by spaces: the first word stays and the rest of the line is hidden.
  /// A Yarn 1 `.yarnrc`.
  case keyThenValue
  /// Words with the secret among them and nothing to mark where it begins: every line that is
  /// not blank is hidden whole. A `.netrc`.
  case wholeLines
  /// A PEM block: the `-----BEGIN …-----` and `-----END …-----` lines stay and every other line
  /// that is not blank is hidden.
  case pemBlock
}
