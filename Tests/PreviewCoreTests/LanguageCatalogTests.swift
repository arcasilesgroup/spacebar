import Foundation
import PreviewCore
import Testing

/// The catalogue is the product's list of file types, so these tests are about the list
/// being a list: no two languages may claim the same thing, and every language must reach
/// something. A file type that two languages claim is a file whose preview depends on the
/// order of an array.
@Suite("Language catalogue")
struct LanguageCatalogTests {
  @Test("No two languages claim the same extension")
  func extensionsAreClaimedOnce() {
    var owner: [String: String] = [:]
    for language in LanguageCatalog.languages {
      for fileExtension in language.fileExtensions {
        let previousOwner = owner[fileExtension]
        #expect(
          previousOwner == nil,
          "\(fileExtension) is claimed by both \(previousOwner ?? "") and \(language.id)")
        owner[fileExtension] = language.id
      }
    }
  }

  @Test("No two languages claim the same file name")
  func fileNamesAreClaimedOnce() {
    var owner: [String: String] = [:]
    for language in LanguageCatalog.languages {
      for fileName in language.fileNames {
        let key = fileName.lowercased()
        let previousOwner = owner[key]
        #expect(
          previousOwner == nil,
          "\(fileName) is claimed by both \(previousOwner ?? "") and \(language.id)")
        owner[key] = language.id
      }
    }
  }

  @Test("No two languages claim the same interpreter")
  func interpretersAreClaimedOnce() {
    var owner: [String: String] = [:]
    for language in LanguageCatalog.languages {
      for interpreter in language.interpreters {
        let previousOwner = owner[interpreter]
        #expect(
          previousOwner == nil,
          "\(interpreter) is claimed by both \(previousOwner ?? "") and \(language.id)")
        owner[interpreter] = language.id
      }
    }
  }

  @Test("Every language extension has a content type macOS knows")
  func everyExtensionIsMeasured() {
    for language in LanguageCatalog.languages {
      for fileExtension in language.fileExtensions {
        #expect(
          MeasuredContentTypes.identifier(forExtension: fileExtension) != nil,
          "\(language.id) claims \(fileExtension), which the measured type table does not")
      }
    }
  }

  @Test("Every language that should claim a type claims at least one, or is wholly withheld")
  func everyClaimingLanguageClaimsAType() {
    for language in LanguageCatalog.languages
    where language.grammar != nil || ContentTypeCatalogue.claimsWithoutGrammar.contains(language.id)
    {
      // A language no longer claims anything only when every type it answers to is one the
      // product withholds on purpose — HTML, whose types the system renders better (D-028).
      let types =
        language.fileExtensions.compactMap {
          MeasuredContentTypes.identifier(forExtension: $0)
        } + language.claimedTypeIdentifiers
      let isWhollyWithheld =
        !types.isEmpty && types.allSatisfy(ContentTypeCatalogue.withheldIdentifiers.contains)
      #expect(
        !language.contentTypes.isEmpty || isWhollyWithheld,
        "\(language.id) claims no content type")
    }
  }

  @Test(
    "A whole file name reaches the language it belongs to",
    arguments: [
      ("Makefile", "make"), ("GNUmakefile", "make"), ("Dockerfile", "dockerfile"),
      ("Containerfile", "dockerfile"), ("Cargo.lock", "toml"), ("Cargo.toml", "toml"),
      ("package-lock.json", "json"), ("pnpm-lock.yaml", "yaml"),
      ("Gemfile", "ruby"), ("Rakefile", "ruby"), ("Brewfile", "ruby"), ("mix.exs", "elixir"),
      ("flake.nix", "nix"),
      (".env", "dotenv"), (".env.local", "dotenv"), (".zshrc", "shell"), (".bashrc", "shell"),
      (".gitignore", "plain-text"), ("LICENSE", "plain-text"), ("Package.swift", "swift"),
    ]
  )
  func wholeNamesReachTheirLanguage(fileName: String, languageID: String) {
    #expect(LanguageCatalog.language(forFileName: fileName)?.id == languageID)
  }

  @Test(
    "An extension reaches the language it belongs to",
    arguments: [
      ("rs", "rust"), ("go", "go"), ("cs", "csharp"), ("fs", "fsharp"), ("kt", "kotlin"),
      ("swift", "swift"), ("tsx", "tsx"), ("cts", "typescript"), ("jsx", "javascript"),
      ("scss", "scss"), ("svelte", "svelte"), ("vue", "vue"), ("tf", "hcl"),
      ("csproj", "msbuild"), ("razor", "razor"), ("astro", "astro"), ("plist", "plist"),
      ("jsonc", "jsonc"), ("psm1", "powershell"), ("zon", "zig"),
    ]
  )
  func extensionsReachTheirLanguage(fileExtension: String, languageID: String) {
    #expect(LanguageCatalog.language(forFileExtension: fileExtension)?.id == languageID)
  }

  @Test("An interpreter reaches the language it runs")
  func interpretersReachTheirLanguage() {
    #expect(LanguageCatalog.language(forInterpreter: "python3")?.id == "python")
    #expect(LanguageCatalog.language(forInterpreter: "bash")?.id == "shell")
    #expect(LanguageCatalog.language(forInterpreter: "node")?.id == "javascript")
    #expect(LanguageCatalog.language(forInterpreter: "ruby")?.id == "ruby")
    #expect(LanguageCatalog.language(forInterpreter: "elixir")?.id == "elixir")
    #expect(LanguageCatalog.language(forInterpreter: "deno")?.id == "javascript")
  }

  @Test(
    "A versioned interpreter reaches the language its unversioned name runs",
    arguments: [
      ("python3.12", "python"), ("python2", "python"), ("ruby3.3", "ruby"), ("lua5.4", "lua"),
      ("node20", "javascript"),
    ]
  )
  func versionedInterpretersReachTheirLanguage(interpreter: String, languageID: String) {
    #expect(LanguageCatalog.language(forInterpreter: interpreter)?.id == languageID)
  }

  @Test("A version alone, or a name that is not an interpreter, reaches no language")
  func unknownInterpretersReachNothing() {
    #expect(LanguageCatalog.language(forInterpreter: "3.12") == nil)
    #expect(LanguageCatalog.language(forInterpreter: "perl5") == nil)
    #expect(LanguageCatalog.language(forInterpreter: "") == nil)
  }

  @Test("An Xcode configuration is key-value text, not XML")
  func xcconfigIsNotAPropertyList() {
    // It sat with the property lists, whose grammar is XML, so a `Debug.xcconfig` was parsed
    // into error nodes. It is key-value text, which is what the INI language is for.
    #expect(LanguageCatalog.language(forFileExtension: "xcconfig")?.id == "ini")
    #expect(LanguageCatalog.propertyList.fileExtensions.contains("xcconfig") == false)
  }

  @Test("An extension nobody claims reaches no language")
  func unknownExtensionsReachNothing() {
    #expect(LanguageCatalog.language(forFileExtension: "unknownextension") == nil)
    #expect(LanguageCatalog.language(forFileName: "Dockerfile.in") == nil)
  }

  @Test("GLSL keeps its own files: only `.fs` is F#")
  func fragmentShadersKeepTheirType() {
    // macOS types `.fs` with a GLSL fragment-shader type Xcode declared. Claiming that type is
    // what makes F# reachable at all, so a shader saved as `.fs` is painted as F#; only `.frag`
    // stays off it.
    #expect(LanguageCatalog.language(forFileExtension: "fs")?.id == "fsharp")
    #expect(LanguageCatalog.language(forFileExtension: "frag") == nil)
  }

  @Test("Neither `.ts` nor `.mts` is claimed, because macOS types them as video")
  func typescriptIsNotClaimable() {
    // Measured: macOS assigns `public.mpeg-2-transport-stream` to `.ts` before any
    // application is asked, and Quick Look then treats the file as a film. The plan records
    // the three techniques that were tried; none reaches an extension.
    #expect(LanguageCatalog.language(forFileExtension: "ts") == nil)
    #expect(LanguageCatalog.language(forFileExtension: "mts") == nil)
  }

  @Test("Every language has its own lowercase identifier")
  func identifiersAreDistinct() {
    let identifiers = LanguageCatalog.languages.map(\.id)
    #expect(Set(identifiers).count == identifiers.count)
    for language in LanguageCatalog.languages {
      #expect(language.id == language.id.lowercased())
    }
  }
}
