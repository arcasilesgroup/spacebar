import Foundation
import PreviewCore
import SyntaxHighlighting
import Testing

/// The sample files, one per language, read from the repository rather than from a copy: each
/// is named the way a real file of that language is named, so reading it also proves the
/// catalogue reaches the right language.
enum SampleCorpus {
  static let folder = URL(filePath: #filePath)
    .deletingLastPathComponent()  // SyntaxHighlightingTests
    .deletingLastPathComponent()  // Tests
    .appending(path: "Fixtures/Samples")

  /// Every sample's file name, sorted.
  static var fileNames: [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
  }

  /// The text of one sample.
  static func text(of fileName: String) throws -> String {
    try String(contentsOf: folder.appending(path: fileName), encoding: .utf8)
  }

  /// The language a sample is previewed as, resolved from its name exactly as a preview does.
  static func language(of fileName: String) -> Language? {
    if let byName = LanguageCatalog.language(forFileName: fileName) { return byName }
    let fileExtension = (fileName as NSString).pathExtension
    guard !fileExtension.isEmpty else { return nil }
    return LanguageCatalog.language(forFileExtension: fileExtension)
  }

  /// Every sample whose language is coloured by a grammar: the ones a snapshot covers.
  static var colouredSamples: [(fileName: String, language: Language)] {
    fileNames.compactMap { fileName in
      guard let language = language(of: fileName), language.grammar != nil else { return nil }
      return (fileName, language)
    }
  }
}

/// Whether this build carries the grammars. A clone that never ran
/// `swift run vendor-grammars` has none, and every language then paints as monospaced
/// text: the tests that need a real grammar are skipped rather than failing, because the
/// absence is a known state of the tree and not a defect in it.
enum VendoredGrammars {
  static let names = GrammarLibrary.shared.vendoredNames
  static let isAvailable = !names.isEmpty

  static var skipReason: Comment {
    "No grammars are vendored: run `swift run vendor-grammars`"
  }
}

@Suite("Grammar coverage")
struct GrammarCoverageTests {
  @Test(
    "Every language that names a grammar has it compiled into this build",
    .enabled(if: VendoredGrammars.isAvailable, VendoredGrammars.skipReason)
  )
  func everyNamedGrammarIsVendored() {
    for language in LanguageCatalog.languages {
      guard let grammar = language.grammar else { continue }
      #expect(
        VendoredGrammars.names.contains(grammar),
        "\(language.id) names the grammar \(grammar), which is not vendored")
    }
  }

  @Test(
    "Every grammar in the build is used by a language",
    .enabled(if: VendoredGrammars.isAvailable, VendoredGrammars.skipReason)
  )
  func everyVendoredGrammarIsUsed() {
    let named = Set(LanguageCatalog.languages.compactMap(\.grammar))
    let unused = VendoredGrammars.names.subtracting(named)
    #expect(unused.isEmpty, "vendored but never named by a language: \(unused.sorted())")
  }

  @Test(
    "Every grammar compiles its query and speaks the runtime's language version",
    .enabled(if: VendoredGrammars.isAvailable, VendoredGrammars.skipReason)
  )
  func everyGrammarLoads() {
    let library = GrammarLibrary.shared
    for name in VendoredGrammars.names.sorted() {
      let reason = library.failureReason(named: name)
      #expect(reason == nil, "\(name) does not load: \(reason ?? "")")
    }
  }

  @Test("Every language with a grammar has a sample whose name reaches it")
  func everyGrammarBackedLanguageHasASample() {
    let covered = Set(SampleCorpus.fileNames.compactMap { SampleCorpus.language(of: $0)?.id })
    let expected = Set(LanguageCatalog.languages.filter { $0.grammar != nil }.map(\.id))
    let missing = expected.subtracting(covered)
    #expect(missing.isEmpty, "no sample in Tests/Fixtures/Samples reaches: \(missing.sorted())")
  }

  @Test(
    "Each sample highlights into tokens of several kinds",
    .enabled(if: VendoredGrammars.isAvailable, VendoredGrammars.skipReason),
    arguments: SampleCorpus.colouredSamples.map(\.fileName)
  )
  func eachSampleHighlights(fileName: String) throws {
    let language = try #require(SampleCorpus.language(of: fileName))
    let text = try SampleCorpus.text(of: fileName)
    let tokens = SourceHighlighter().tokens(in: text, language: language)

    #expect(!tokens.isEmpty, "\(fileName) produced no tokens")
    let kinds = Set(tokens.map(\.kind))
    #expect(kinds.count >= 2, "\(fileName) produced only \(kinds)")

    // A token a renderer cannot paint is a crash waiting for a different sample.
    let length = text.utf16.count
    for token in tokens {
      #expect(token.range.lowerBound >= 0 && token.range.upperBound <= length)
      #expect(!token.range.isEmpty)
    }
    // Spans are ordered by start, and at the same start the outer one comes first so an inner
    // span can paint over it. Nesting is expected: an interpolation lives inside a string.
    for (earlier, later) in zip(tokens, tokens.dropFirst()) {
      #expect(earlier.range.lowerBound <= later.range.lowerBound, "\(fileName) is out of order")
      if earlier.range.lowerBound == later.range.lowerBound {
        #expect(earlier.range.count >= later.range.count, "\(fileName) paints an inner span first")
      }
    }
  }

  /// A parent grammar, a child that inherits it, and the text both are asked to paint.
  private struct InheritancePair {
    let parent: PreviewCore.Language
    let child: PreviewCore.Language
    let text: String
  }

  @Test(
    "A function's name is painted as one, not as the grammar's catch-all identifier",
    .enabled(if: VendoredGrammars.isAvailable, VendoredGrammars.skipReason)
  )
  func functionNamesAreNotPaintedAsVariables() throws {
    // Every grammar captures a name twice: once with the pattern that knows a function is
    // declared there, and once with `(identifier) @variable`. Which capture the cursor returns
    // first is an accident, so the role has to come from the role, not from the order.
    let snippet = "func countWords(text string) int {\n\treturn 0\n}\n"
    let tokens = SourceHighlighter().tokens(in: snippet, language: LanguageCatalog.goLanguage)
    let characters = snippet as NSString
    let kindsByName = Dictionary(
      tokens.map { token in
        (
          characters.substring(
            with: NSRange(location: token.range.lowerBound, length: token.range.count)),
          token.kind
        )
      }, uniquingKeysWith: { _, last in last })
    #expect(kindsByName["countWords"] == .functionName)
  }

  @Test(
    "A YAML key is painted as a key, not as the string every scalar also is",
    .enabled(if: VendoredGrammars.isAvailable, VendoredGrammars.skipReason)
  )
  func yamlKeysAreProperties() {
    let snippet = "name: spacebar\n"
    let kinds = Self.kindsByText(
      SourceHighlighter().tokens(in: snippet, language: LanguageCatalog.yaml), in: snippet)
    #expect(kinds["name"] == .property)
    #expect(kinds["spacebar"] == .string)
  }

  @Test(
    "The script and the style of a page or a component are coloured in their own language",
    .enabled(if: VendoredGrammars.isAvailable, VendoredGrammars.skipReason),
    arguments: [
      (LanguageCatalog.html, "page.html"), (LanguageCatalog.vue, "Words.vue"),
      (LanguageCatalog.svelte, "Words.svelte"), (LanguageCatalog.astro, "index.astro"),
      (LanguageCatalog.razor, "Words.razor"),
    ]
  )
  func embeddedCodeIsColoured(language: PreviewCore.Language, fileName: String) {
    let snippet = """
      <p>words</p>
      <script>
        const limit = "three";
      </script>
      <style>
        .words { color: red; }
      </style>

      """
    let kinds = Self.kindsByText(
      SourceHighlighter().tokens(in: snippet, language: language), in: snippet)
    #expect(kinds["const"] == .keyword, "\(fileName): the script's keyword is not a keyword")
    #expect(kinds["\"three\""] == .string, "\(fileName): the script's string is not a string")
    #expect(kinds["color"] == .property, "\(fileName): the style's property is not a property")
  }

  @Test(
    "An injection into a language this build does not carry keeps the page's colours",
    .enabled(if: VendoredGrammars.isAvailable, VendoredGrammars.skipReason)
  )
  func injectionIntoAMissingGrammarIsSilent() {
    let snippet = "<script>\n  const limit = 3;\n</script>\n"
    let library = GrammarLibrary(grammarNames: ["html"])
    let kinds = Self.kindsByText(
      SourceHighlighter(library: library).tokens(in: snippet, language: LanguageCatalog.html),
      in: snippet)
    #expect(kinds["script"] == .tag)
    #expect(kinds["const"] == nil)
  }

  /// The role each painted run of characters ends up with, the last span written winning.
  private static func kindsByText(_ tokens: [Token], in text: String) -> [String: TokenKind] {
    let characters = text as NSString
    return Dictionary(
      tokens.map { token in
        (
          characters.substring(
            with: NSRange(location: token.range.lowerBound, length: token.range.count)),
          token.kind
        )
      }, uniquingKeysWith: { _, last in last })
  }

  @Test(
    "A language that inherits another paints everything the other paints",
    .enabled(if: VendoredGrammars.isAvailable, VendoredGrammars.skipReason)
  )
  func inheritedPatternsReachTheChild() {
    // The oracle is the parent grammar's own behaviour: the same text through the parent and
    // through the child. A child whose inheritance was dropped paints fewer roles, and nothing
    // in its own query tells anyone that.
    let javascriptSnippet = "const label = \"text\"; // note\n"
    let cSnippet = "int main(void) { /* note */ return \"x\"; }\n"
    let markup = "<p class=\"note\">text</p>\n"
    let pairs: [InheritancePair] = [
      InheritancePair(
        parent: LanguageCatalog.javascript, child: LanguageCatalog.typescript,
        text: javascriptSnippet),
      InheritancePair(
        parent: LanguageCatalog.typescript, child: LanguageCatalog.tsx,
        text: "const label: string = \"text\"; // note\n"),
      InheritancePair(
        parent: LanguageCatalog.cLanguage, child: LanguageCatalog.cpp, text: cSnippet),
      InheritancePair(
        parent: LanguageCatalog.cLanguage, child: LanguageCatalog.objectiveC, text: cSnippet),
      InheritancePair(parent: LanguageCatalog.html, child: LanguageCatalog.vue, text: markup),
      InheritancePair(
        parent: LanguageCatalog.css, child: LanguageCatalog.scss,
        text: "p { color: red; } /* note */\n"),
      InheritancePair(parent: LanguageCatalog.html, child: LanguageCatalog.svelte, text: markup),
    ]
    for pair in pairs {
      let parentKinds = Set(
        SourceHighlighter().tokens(in: pair.text, language: pair.parent).map(\.kind))
      let childKinds = Set(
        SourceHighlighter().tokens(in: pair.text, language: pair.child).map(\.kind))
      #expect(!parentKinds.isEmpty, "\(pair.parent.id) painted nothing to compare")
      #expect(
        parentKinds.isSubset(of: childKinds),
        "\(pair.child.id) lost \(parentKinds.subtracting(childKinds)) that \(pair.parent.id) paints"
      )
    }
  }

  @Test("An unknown language highlights into nothing rather than failing")
  func unknownLanguageIsSilent() {
    let unknown = Language(id: "not-a-language", grammar: "nope")
    #expect(SourceHighlighter().tokens(in: "x = 1\n", language: unknown).isEmpty)
  }

  @Test("A language with no grammar is text this build does not colour")
  func grammarlessLanguageIsNotColoured() {
    #expect(
      SourceHighlighter().tokens(in: "x = 1\n", language: LanguageCatalog.visualBasic).isEmpty)
  }
}
