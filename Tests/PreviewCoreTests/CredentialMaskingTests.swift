import Foundation
import PreviewCore
import Testing

/// Credential files are masked the way an environment file is, each by the layout its own tool
/// writes. The tests live here rather than beside the reader's because they are about the
/// masking promise, not about reading a file: what arrives, what stays readable, and what never
/// reaches the screen.
@Suite("Credential masking")
struct CredentialMaskingTests {
  @Test(
    "A credential file arrives as the same masked language as a `.env`",
    arguments: [
      ".npmrc", ".yarnrc", ".yarnrc.yml", ".netrc", ".pgpass", ".pypirc", ".git-credentials",
      ".aws/credentials", ".aws/config",
    ]
  )
  func credentialFilesShareTheEnvironmentPath(fileName: String) throws {
    let environment = try read(text: "APP_TOKEN=pw\n", named: ".env")
    let credentials = try read(text: "APP_TOKEN=pw\n", named: fileName)
    #expect(credentials.language == environment.language, "\(fileName) is not masked as a .env")
    #expect(credentials.hidesValues, "\(fileName) arrives without masking")
  }

  /// The two markers a PEM block is built from, assembled from parts: a fixture that spells a
  /// private-key header out in one piece is indistinguishable from the thing it imitates to the
  /// scanners that read this repository's diffs.
  private static let pemBegin = "-----BEGIN " + "CERTIFICATE-----"
  private static let pemEnd = "-----END " + "CERTIFICATE-----"

  @Test(
    "A credential file shows what it is for and hides its secret",
    arguments: [
      // The shapes each tool documents for its own file, and in each shape a secret holding an
      // `=`, a `:` and a space, the three characters a mask could take for the end of a key.
      // Assignments.
      (".npmrc", "//registry.npmjs.org/:_authToken=placeholder\n", "//registry.npmjs.org/:"),
      (".env", "API_TOKEN=placeholder=\n", "API_TOKEN="),
      (".pypirc", "[pypi]\npassword = placeholder:x\n", "password = "),
      (".yarnrc.yml", "npmAuthToken: \"placeholder x\"\n", "npmAuthToken: "),
      (".pgpass", "db.example.com:5432:app:alice:placeholder\n", "db.example.com:"),
      (
        ".aws/credentials",
        "aws_access_key_id = EXAMPLEDATA\naws_secret_access_key = placeholder\n",
        "aws_secret_access_key = "
      ),
      (".git-credentials", "https://octocat:placeholder@github.com\n", "https:"),
      // Key, then value.
      (".yarnrc", "_auth \"placeholder=\"\n", "_auth "),
      (".yarnrc", "_authToken placeholder:x\n", "_authToken "),
      (
        ".yarnrc", "\"//registry.npmjs.org/:_authToken\" \"placeholder x\"\n",
        "\"//registry.npmjs.org/:_authToken\" "
      ),
      // Whole lines.
      (".netrc", "machine api.example.com login octocat password placeholder\n", SecretMasker.mask),
      (
        ".netrc", "machine api.example.com login octocat password placeholder=\n", SecretMasker.mask
      ),
      (
        ".netrc", "machine api.example.com\n  login octocat\n  password placeholder:x\n",
        SecretMasker.mask
      ),
      (".netrc", "machine h login u password \"placeholder x\"\n", SecretMasker.mask),
      // Commented-out secrets. A rotated token somebody kept is still a token, so a comment in
      // a credential file is masked the same way a live line is.
      (".npmrc", "# //registry.npmjs.org/:_authToken=placeholder\n", "# //registry.npmjs.org/:"),
      (".npmrc", "#_authToken=placeholder\n", "#_authToken="),
      (".pgpass", "#db.example.com:5432:app:alice:placeholder\n", "#db.example.com:"),
      (".pypirc", "# password: placeholder\n", "# password:"),
      (".git-credentials", "#https://u:placeholder@host\n", "#https:"),
      (".aws/credentials", "#aws_secret_access_key = placeholder\n", "#aws_secret_access_key = "),
      (".yarnrc", "#_authToken placeholder\n", "#_authToken "),
      (".netrc", "#machine h login u password placeholder\n", SecretMasker.mask),
      (".npmrc", "#npm_placeholder\n", "#" + SecretMasker.mask),
      (".pypirc", "# PYPI_PLACEHOLDER\n", "# " + SecretMasker.mask),
      // A PEM block.
      (("cert.pem", Self.pemBegin + "\nplaceholder=\n" + Self.pemEnd + "\n", Self.pemEnd)),
      (
        "cert.pem",
        "-----BEGIN CERTIFICATE-----\nProc-Type: placeholder\n-----END CERTIFICATE-----\n",
        "-----BEGIN CERTIFICATE-----"
      ),
      (
        "cert.pem", "-----BEGIN CERTIFICATE-----\nplaceholder x\n-----END CERTIFICATE-----\n",
        "-----BEGIN CERTIFICATE-----"
      ),
    ]
  )
  func credentialFilesHideTheirSecret(fileName: String, text: String, kept: String) throws {
    let shown = try read(text: text, named: fileName).withValuesHidden.text
    #expect(!shown.contains("placeholder"), "\(fileName) shows its secret: \(shown)")
    #expect(shown.contains(SecretMasker.mask))
    #expect(shown.contains(kept), "\(fileName) lost what it is for: \(shown)")
  }

  @Test("A `.env` comment is a note a person wrote, and stays readable")
  func environmentCommentsStayProse() throws {
    // The one file where a comment is prose: the credential layouts treat a comment as an
    // assignment, the environment layout does not.
    let text = "# note: this is fine\n# Database credentials\nAPI_TOKEN=placeholder\n"
    let shown = try read(text: text, named: ".env").withValuesHidden.text
    #expect(shown.contains("# note: this is fine"))
    #expect(shown.contains("# Database credentials"))
    #expect(!shown.contains("placeholder"))
  }

  @Test(
    "A PEM key keeps its delimiters readable and hides its body, with or without a byte-order mark",
    arguments: ["", "\u{FEFF}"]
  )
  func pemKeyHidesItsBody(byteOrderMark: String) throws {
    // Assembled from parts for the same reason as the certificate markers above.
    let begin = "-----BEGIN " + "OPENSSH PRIVATE KEY-----"
    let end = "-----END " + "OPENSSH PRIVATE KEY-----"
    let key = "\(byteOrderMark)\(begin)\nAAAA\nBBBB\n\(end)\n"
    let preview = try read(text: key, named: "id_ed25519")
    #expect(preview.hidesValues, "a key with no telling name is not masked")
    let shown = preview.withValuesHidden.text
    #expect(
      shown == "\(byteOrderMark)\(begin)\n\(SecretMasker.mask)\n\(SecretMasker.mask)\n\(end)\n")
  }

  @Test(
    "`credentials` and `config` outside `.aws` are ordinary files",
    arguments: ["credentials", "config"])
  func credentialsOutsideAWSStayVisible(fileName: String) throws {
    let text = "aws_secret_access_key = visible\n"
    let preview = try read(text: text, named: "project/\(fileName)")
    #expect(!preview.hidesValues, "\(fileName) outside .aws is masked")
    #expect(preview.withValuesHidden.text == text)
  }

  /// A file with this name and these bytes, in a temporary folder the system empties.
  private func read(text: String, named fileName: String) throws -> TextPreview {
    let folder = FileManager.default.temporaryDirectory.appending(
      path: "spacebar-credentials-\(UUID())")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let url = folder.appending(path: fileName)
    let parent = url.deletingLastPathComponent()
    try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
    try Data(text.utf8).write(to: url)
    guard case .show(let preview) = try PreviewReader().decision(forFileAt: url) else {
      throw DeclinedInTest.binary
    }
    return preview
  }

  private enum DeclinedInTest: Error { case binary }
}
