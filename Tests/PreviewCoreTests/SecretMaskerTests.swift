import PreviewCore
import Testing

/// The `.env` rule (plan §2.7, number 5): a preview shows what the project expects and never
/// what the values are, because a preview is what someone sees when they turn the screen
/// around. These tests are the rule.
@Suite("Secret masking")
struct SecretMaskerTests {
  /// One line of an environment file, written from its two halves.
  ///
  /// Every fixture below is built this way rather than spelled out, for two reasons: a reader
  /// sees what the test is about — a key and a value — and no fixture in this repository ever
  /// looks like a live credential to the scanners that read its diffs.
  private func assignment(_ key: String, _ value: String, separator: String = "=") -> String {
    "\(key)\(separator)\(value)\n"
  }

  @Test("An assignment keeps its key and loses its value")
  func masksAssignments() {
    let masked = SecretMasker.maskingValues(in: assignment("API_TOKEN", "s3cret"))
    #expect(masked == assignment("API_TOKEN", SecretMasker.mask))
    #expect(!masked.contains("s3cret"))
  }

  @Test("`export` and surrounding spaces do not stop the mask")
  func masksExportLines() {
    let masked = SecretMasker.maskingValues(
      in: assignment("export AWS_SECRET_ACCESS_KEY", "abc123", separator: " = "))
    #expect(
      masked == assignment("export AWS_SECRET_ACCESS_KEY", SecretMasker.mask, separator: " = "))
  }

  @Test("A commented-out assignment loses its value")
  func masksCommentedAssignments() {
    // A rotated key is often kept as a comment, and a commented key is as secret as a live one.
    let masked = SecretMasker.maskingValues(in: "# " + assignment("OLD_PAYMENT_KEY", "abc"))
    #expect(masked == "# " + assignment("OLD_PAYMENT_KEY", SecretMasker.mask))
    #expect(!masked.contains("abc"))
  }

  @Test("dotenv's colon syntax is masked too")
  func masksColonAssignments() {
    let masked = SecretMasker.maskingValues(
      in: assignment("DATABASE_PASSWORD", "hunter", separator: ": "))
    #expect(masked == assignment("DATABASE_PASSWORD", SecretMasker.mask, separator: ": "))
  }

  @Test("Prose keeps its colons and its words")
  func keepsProseWithAColon() {
    let text = "# note: this is fine\n# Database credentials\n"
    #expect(SecretMasker.maskingValues(in: text) == text)
  }

  @Test("A comment is prose, not a secret, and survives")
  func keepsComments() {
    let text = "# Database credentials\n" + assignment("DB_URL", "postgres://user:pw@example/db")
    let masked = SecretMasker.maskingValues(in: text)
    #expect(masked.contains("# Database credentials"))
    #expect(!masked.contains("postgres://"))
  }

  @Test("A quoted value is hidden whole, including its punctuation")
  func hidesQuotedValues() {
    let masked = SecretMasker.maskingValues(in: assignment("PASSWORD", "\"pa#ss=w\""))
    #expect(masked == assignment("PASSWORD", SecretMasker.mask))
    #expect(!masked.contains("pa#ss"))
  }

  @Test("A file written with Windows line endings is masked line by line")
  func masksWindowsLineEndings() {
    // Swift reads "\r\n" as one Character that is not "\n", so a split on "\n" alone leaves a
    // CRLF file as a single line that starts with "#" — a comment, and every value on screen.
    let text = "# a note\r\n" + windowsAssignment("APP_TOKEN", "pw")
    let masked = SecretMasker.maskingValues(in: text)
    #expect(masked == "# a note\r\n" + windowsAssignment("APP_TOKEN", SecretMasker.mask))
  }

  @Test("A quoted value that spans lines is hidden to its closing quote")
  func hidesMultiLineValues() {
    // dotenv accepts a multi-line value, and a key pasted into a `.env` is several lines long.
    // Only the first line has an `=`, so the rest has to be carried by the open quote.
    let text =
      assignment("PRIVATE_FILE", "\"start of the value") + "middle of the value\n"
      + "end of the value\"\n"
    let masked = SecretMasker.maskingValues(in: text)
    #expect(
      masked
        == assignment("PRIVATE_FILE", SecretMasker.mask) + SecretMasker.mask + "\n"
        + SecretMasker.mask + "\n")
  }

  @Test("A value with a trailing note hides the note too")
  func hidesTrailingNotes() {
    // A `#` inside a quoted value is part of the value, and guessing which `#` starts a note
    // is how a secret ends up on screen. The whole rest of the line goes.
    let masked = SecretMasker.maskingValues(in: assignment("TOKEN", "abc # rotated monthly"))
    #expect(masked == assignment("TOKEN", SecretMasker.mask))
  }

  @Test("A lower-case key is masked too: dotenv does not require capitals")
  func masksLowercaseKeys() {
    for key in ["password", "token", "apikey", "client_secret"] {
      let masked = SecretMasker.maskingValues(in: assignment(key, "hunter2"))
      #expect(masked == assignment(key, SecretMasker.mask), "\(key) was shown")
      #expect(!masked.contains("hunter2"))
    }
  }

  @Test("An escaped quote does not close a multi-line value")
  func keepsAnEscapedQuoteInsideAValue() {
    // A service-account JSON pasted into a `.env` is nothing but escaped quotes, and the line
    // that holds a private key must not become prose merely because one of them looked like a
    // closing delimiter.
    let text =
      assignment("SA_JSON", "\"{\\\"type\\\": \\\"service_account\\\",")
      + "  \\\"private_key\\\": \\\"start\n"
      + "middle of the key\n"
      + "end of the key\\\"}\"\n"
    let masked = SecretMasker.maskingValues(in: text)
    #expect(!masked.contains("service_account"))
    #expect(!masked.contains("middle of the key"))
    #expect(masked.contains(SecretMasker.mask))
  }

  @Test("A backtick value that spans lines is hidden to its end")
  func hidesBacktickValues() {
    let text = assignment("MULTILINE", "`first line") + "second line\n" + "third line`\n"
    let masked = SecretMasker.maskingValues(in: text)
    #expect(!masked.contains("second line"))
    #expect(masked.contains(SecretMasker.mask))
  }

  @Test("A byte-order mark or a tab after `export` does not defeat the mask")
  func masksWhenTheLineStartsWithNoise() {
    let withBom = "\u{FEFF}" + assignment("SERVICE_TOKEN", "abc")
    #expect(!SecretMasker.maskingValues(in: withBom).contains("abc"))
    let withTab = "export\t" + assignment("SERVICE_TOKEN", "abc")
    #expect(!SecretMasker.maskingValues(in: withTab).contains("abc"))
  }

  @Test("A line with no separator is a value and goes, while a bare key stays")
  func masksValuesWithoutASeparator() {
    let masked = SecretMasker.maskingValues(in: "just-a-raw-value\nSIMPLE_NAME\n")
    #expect(!masked.contains("just-a-raw-value"))
    #expect(masked.contains("SIMPLE_NAME"))
  }

  @Test("A value that continues on the next line is masked there too")
  func masksAContinuationLine() {
    // A long value written across lines with a trailing backslash: the second line has no
    // separator and would otherwise pass for a bare key.
    let text = assignment("GITHUB_TOKEN", "\\") + "ghp_abc123XYZ\n"
    let masked = SecretMasker.maskingValues(in: text)
    #expect(!masked.contains("ghp_abc123XYZ"))
  }

  @Test("A token alone under a comment is masked, because it is not a variable name")
  func masksATokenAloneOnItsLine() {
    // Provider tokens are letters, digits and underscores — the same characters a variable name
    // uses, plus lower case, which is what tells them apart.
    let text = "# stripe key, rotated\n" + "sk_test_51Hxyz\n"
    let masked = SecretMasker.maskingValues(in: text)
    #expect(!masked.contains("sk_test_51Hxyz"))
  }

  @Test("Lines that assign nothing are left exactly as they are")
  func leavesOtherLinesAlone() {
    let text = "# a comment\n\nSIMPLE_NAME\n  \n"
    #expect(SecretMasker.maskingValues(in: text) == text)
  }

  /// The same assignment with a Windows line ending.
  private func windowsAssignment(_ key: String, _ value: String) -> String {
    assignment(key, value).replacingOccurrences(of: "\n", with: "\r\n")
  }

  @Test("The mask does not leak how long the secret was")
  func maskLengthIsConstant() {
    let short = SecretMasker.maskingValues(in: assignment("A", "b"))
    let long = SecretMasker.maskingValues(in: assignment("A", String(repeating: "x", count: 200)))
    #expect(short == long)
  }

  @Test("The file's line structure survives, so a masked file lines up with the real one")
  func keepsLineStructure() {
    let text = assignment("A", "1") + assignment("B", "2") + "C=3"
    let masked = SecretMasker.maskingValues(in: text)
    #expect(masked.split(separator: "\n", omittingEmptySubsequences: false).count == 3)
    #expect(masked.hasSuffix(SecretMasker.mask))
  }

  @Test("Hiding values twice hides nothing more")
  func isIdempotent() {
    let once = SecretMasker.maskingValues(in: "# c\n" + assignment("A", "1"))
    #expect(SecretMasker.maskingValues(in: once) == once)
  }

  @Test("A preview that hides its values renders without them, and says it hid nothing else")
  func previewsInThePipeline() throws {
    let preview = TextPreview(
      text: assignment("API_TOKEN", "pw"), isTruncated: false,
      language: LanguageCatalog.environment, secretLayout: .assignments)
    let hidden = preview.withValuesHidden
    #expect(hidden.text == assignment("API_TOKEN", SecretMasker.mask))
    #expect(!hidden.hidesValues, "the values are already gone; nothing left to hide")
    #expect(hidden.language?.id == "dotenv")
  }

  @Test("A preview with nothing to hide is returned untouched")
  func leavesAPlainPreviewUntouched() {
    let preview = TextPreview(
      text: "x\ny\n", isTruncated: false, language: LanguageCatalog.rust, secretLayout: nil)
    #expect(preview.withValuesHidden == preview)
  }
}
