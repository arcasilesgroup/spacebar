import Foundation

/// A syntax the preview knows by name, and the file names that mean it.
///
/// A language is data, not behaviour: it says what to call a file and which tree-sitter
/// grammar reads it. The grammar name is a string rather than an enum so that adding a
/// language is one entry in `LanguageCatalog` and one entry in `Grammars/grammars.json`,
/// and `GrammarManifestTests` fails if the two lists stop agreeing.
public struct Language: Sendable, Hashable, Identifiable {
  /// The identifier the grammar registry, the token tables and the tests share: "rust".
  public let id: String

  /// The tree-sitter grammar that colours it, or nil when the preview shows plain monospaced
  /// text. A language without a grammar is still a language: it tells the reader what they
  /// are looking at, which is most of the value of a preview.
  public let grammar: String?

  /// Extensions without the dot, lowercase.
  public let fileExtensions: [String]

  /// Whole file names, compared case-insensitively: the formats that have no extension.
  public let fileNames: [String]

  /// What a `#!` line may name, without its path: "python3", "node".
  public let interpreters: [String]

  /// Types this language answers to that its extensions do not produce. A `.env.local` is
  /// typed by its last suffix, so the suffix's type is claimed here while the file's *name* is
  /// still what decides that the file is an environment file and not, say, a `.local` build
  /// artefact.
  public let claimedTypeIdentifiers: [String]

  public init(
    id: String,
    grammar: String?,
    fileExtensions: [String] = [],
    fileNames: [String] = [],
    interpreters: [String] = [],
    claimedTypeIdentifiers: [String] = []
  ) {
    self.id = id
    self.grammar = grammar
    self.fileExtensions = fileExtensions
    self.fileNames = fileNames
    self.interpreters = interpreters
    self.claimedTypeIdentifiers = claimedTypeIdentifiers
  }
}

extension Language {
  /// Whether a file name (not a path) is one of this language's whole names.
  public func claims(fileName: String) -> Bool {
    fileNames.contains { $0.caseInsensitiveCompare(fileName) == .orderedSame }
  }

  /// The content types a preview of this language answers to: what macOS measures for each of
  /// its extensions and for each suffix it names in `claimedTypeIdentifiers`. `public.data`,
  /// the type of a file with no extension at all, is claimed once for the whole product rather
  /// than by a language.
  public var contentTypes: [String] {
    ContentTypeCatalogue.claims(for: self)
  }
}
