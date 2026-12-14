import Foundation

/// Every syntax the preview can colour, and the file names that reach it.
///
/// One list, one shape. A language names the tree-sitter grammar that colours it, the
/// extensions and whole file names that mean it, and the interpreters that announce it in a
/// `#!` line. `GrammarManifestTests` checks that every grammar named here is pinned in
/// `Grammars/grammars.json`, and `GrammarCoverageTests` that the build vendored it, so the two
/// lists cannot disagree without a failing test.
///
/// Order matters only for a file that more than one language claims by extension, which
/// cannot happen: `LanguageCatalog` fails its own test if two languages claim one extension.
public enum LanguageCatalog {
  // The languages themselves are an extension, one list per family, in
  // `LanguageDefinitions.swift`.

  /// The order is the order of the table in the README and of the type list in the
  /// extension's `Info.plist`: by family, and inside a family the languages people reach
  /// for most.
  public static let languages: [Language] = [
    shell, make, dockerfile,
    rust, goLanguage,
    toml, yaml, json, jsonWithComments, lockfile, ini, environment, propertyList, msbuild,
    xml,
    python, ruby,
    javascript, typescript, tsx,
    html, razor, astro, css, scss, svelte, vue,
    cLanguage, cpp, objectiveC, swift,
    java, kotlin, csharp, fsharp, visualBasic,
    php, sql, graphql, protobuf, lua, dart, elixir, zig, nix,
    powershell, hcl,
    plainText,
  ]

  /// The language a file name's extension names, or nil when no language claims it.
  public static func language(forFileExtension fileExtension: String) -> Language? {
    let wanted = fileExtension.lowercased()
    return languages.first { $0.fileExtensions.contains(wanted) }
  }

  /// The language a whole file name names, or nil. Whole names win over extensions: a
  /// `Makefile` has no extension, and a `Cargo.lock` is TOML rather than an unknown file.
  ///
  /// A `.env` variant is recognised by its prefix rather than by a list of spellings. The
  /// extension claims the types of the suffixes such a name ends with (`local`, `production`),
  /// so `.env.development.local` and `.env.local.example` arrive here with names no list could
  /// enumerate — and every one of them is an environment file whose values have to be hidden.
  ///
  /// A file whose values are secret is masked whatever else could claim its name, so the check
  /// for one comes first. `folderName` is the folder the file sits in, which only the AWS files
  /// need.
  public static func language(forFileName fileName: String, inFolder folderName: String = "")
    -> Language?
  {
    if isEnvironmentFileName(fileName, inFolder: folderName) { return environment }
    return languages.first { $0.claims(fileName: fileName) }
  }

  /// Whether a file's name says its values are secret: `.env` itself or a name that begins
  /// `.env.`, a credential file a package manager or a tool keeps in a project or a home
  /// folder, or the AWS command line's `credentials` and `config`, which say so only inside
  /// `.aws` — on their own those two words name ordinary files.
  public static func isEnvironmentFileName(_ fileName: String, inFolder folderName: String = "")
    -> Bool
  {
    let name = fileName.lowercased()
    // `.env`, and every way a person writes a variant of it: with a dot, a dash or an
    // underscore, because all three reach the preview through `public.data`.
    if name == ".env" { return true }
    if name.hasPrefix(".env"), name.count > 4 {
      return [".", "-", "_"].contains(name[name.index(name.startIndex, offsetBy: 4)])
    }
    return credentialLayout(forFileName: fileName, inFolder: folderName) != nil
      || credentialLayout(forFileName: fileName, inFolder: folderName) != nil
  }

  /// How a credential file lays out its secrets, or nil when the name is not one. A new
  /// credential file is one entry in `credentialLayouts`.
  public static func credentialLayout(
    forFileName fileName: String, inFolder folderName: String = ""
  ) -> SecretLayout? {
    let name = fileName.lowercased()
    if let layout = credentialLayouts[name] { return layout }
    let isAWSFile = folderName.lowercased() == ".aws" && ["credentials", "config"].contains(name)
    return isAWSFile ? .assignments : nil
  }

  /// Each credential file and the shape its tool documents for it.
  private static let credentialLayouts: [String: SecretLayout] = [
    ".npmrc": .assignments,
    ".yarnrc.yml": .assignments,
    ".pgpass": .assignments,
    ".pypirc": .assignments,
    ".git-credentials": .assignments,
    ".yarnrc": .keyThenValue,
    ".netrc": .wholeLines,
  ]

  /// The language whose interpreter a `#!` line names, or nil.
  ///
  /// An exact name wins. Otherwise the version is dropped one component at a time, so
  /// `python3.12` is read as `python3` and `python2` as `python`.
  public static func language(forInterpreter interpreter: String) -> Language? {
    var candidate = Substring(interpreter.lowercased())
    while !candidate.isEmpty {
      let wanted = String(candidate)
      if let language = languages.first(where: { $0.interpreters.contains(wanted) }) {
        return language
      }
      let version = candidate.reversed().prefix { $0.isASCII && $0.isNumber }
      guard !version.isEmpty else { return nil }
      candidate = candidate.dropLast(version.count)
      if candidate.last == "." { candidate = candidate.dropLast() }
    }
    return nil
  }
}
