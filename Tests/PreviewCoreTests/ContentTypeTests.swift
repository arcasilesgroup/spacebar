import Foundation
import PreviewCore
import Testing
import UniformTypeIdentifiers

/// The extension claims content types by identifier, and Quick Look matches them exactly, so
/// a wrong identifier is a silent failure: the preview simply never appears for that file.
///
/// The table those identifiers come from is a measurement, and this suite re-measures. It
/// checks the types macOS itself declares, because those are stable and a macOS release that
/// renames one should turn red here rather than leave a file type unpainted. It does not
/// re-measure a type an application declares, nor a dynamic (`dyn.*`) identifier: both depend
/// on which applications are installed, and a test that pinned them would fail on a machine
/// with one more editor, or without Xcode, rather than on a mistake in this repository.
@Suite("Content types")
struct ContentTypeTests {
  private static let systemDeclaredIdentifiers = [
    "sh": "public.shell-script",
    "bash": "public.bash-script",
    "zsh": "public.zsh-script",
    "yml": "public.yaml",
    "json": "public.json",
    "py": "public.python-script",
    "rb": "public.ruby-script",
    "swift": "public.swift-source",
    "c": "public.c-source",
    "h": "public.c-header",
    "cpp": "public.c-plus-plus-source",
    "hpp": "public.c-plus-plus-header",
    "m": "public.objective-c-source",
    "js": "com.netscape.javascript-source",
    "java": "com.sun.java-source",
    "php": "public.php-script",
    "css": "public.css",
    "html": "public.html",
    "xml": "public.xml",
    "mk": "public.make-source",
    "plist": "com.apple.property-list",
  ]

  @Test("Every type the table records for a system-declared extension is what this Mac says")
  func measuredTableAgreesWithTheSystem() {
    for (fileExtension, identifier) in Self.systemDeclaredIdentifiers {
      #expect(
        MeasuredContentTypes.identifier(forExtension: fileExtension) == identifier,
        "\(fileExtension): the table says \(identifier)")
      #expect(
        UTType(filenameExtension: fileExtension)?.identifier == identifier,
        "\(fileExtension): this Mac says \(UTType(filenameExtension: fileExtension)?.identifier ?? "nothing")"
      )
    }
  }

  @Test("An unknown extension gets a dynamic type, and a file with no extension is public.data")
  func untypedFilesArePublicData() {
    // Measurement, not assumption: LaunchServices mints a `dyn.*` identifier for an extension
    // nobody declares, and gives `public.data` to a file that has no extension at all —
    // `Dockerfile`, `LICENSE`, `Makefile`. That is why the extension claims both.
    #expect(
      UTType(filenameExtension: "no-such-extension-arcasiles")?.identifier.hasPrefix("dyn.") == true
    )
    #expect(ContentTypeCatalogue.claimedIdentifiers.contains("public.data"))
    // The system serves plain text itself; taking that type over would replace a preview with
    // nothing better.
    #expect(!ContentTypeCatalogue.claimedIdentifiers.contains("public.plain-text"))
  }

  @Test("The identifiers a preview claims have no duplicates and are sorted")
  func claimedIdentifiersAreClean() {
    let identifiers = ContentTypeCatalogue.claimedIdentifiers
    #expect(identifiers == identifiers.sorted())
    #expect(Set(identifiers).count == identifiers.count)
    #expect(identifiers.count > 90, "the catalogue claims \(identifiers.count) types")
  }

  @Test("Every imported type is claimed for a language that one of its extensions reaches")
  func importsAreCoherent() {
    for (identifier, extensions) in ContentTypeCatalogue.importedTypeExtensions {
      #expect(ContentTypeCatalogue.claimedIdentifiers.contains(identifier))
      #expect(!extensions.isEmpty, "\(identifier) is imported with no extension")
      for fileExtension in extensions {
        #expect(
          MeasuredContentTypes.identifier(forExtension: fileExtension) == identifier,
          "\(fileExtension) is imported as \(identifier), but the system measures otherwise")
        let language = LanguageCatalog.language(forFileExtension: fileExtension)
        #expect(
          language.map { ContentTypeCatalogue.claims(for: $0).contains(identifier) } == true,
          "\(fileExtension) does not reach a language that claims \(identifier)")
      }
    }
  }

  @Test("A claimed type macOS does not declare is imported, and one it does declare is not")
  func importsAreExactlyTheApplicationDeclaredTypes() throws {
    // The oracle is the system's own type bundle, which declares every type macOS ships. A
    // named type outside it belongs to an application, and a Mac without that application
    // gives the file a dynamic type nothing claims unless this product imports it.
    let systemTypes = try Self.typesDeclaredByMacOS()
    let imported = ContentTypeCatalogue.importedIdentifiers
    for identifier in ContentTypeCatalogue.claimedIdentifiers where !identifier.hasPrefix("dyn.") {
      if imported.contains(identifier) {
        #expect(!systemTypes.contains(identifier), "macOS declares \(identifier); do not import it")
      } else {
        #expect(
          systemTypes.contains(identifier), "an application declares \(identifier); import it")
      }
    }
  }

  private static func typesDeclaredByMacOS() throws -> Set<String> {
    let bundles = [
      "/System/Library/CoreServices/CoreTypes.bundle",
      "/System/Applications/Utilities/Terminal.app",
    ]
    var identifiers: Set<String> = []
    for bundle in bundles {
      let data = try Data(contentsOf: URL(filePath: bundle).appending(path: "Contents/Info.plist"))
      let plist = try #require(
        try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
      for key in ["UTExportedTypeDeclarations", "UTImportedTypeDeclarations"] {
        let declarations = plist[key] as? [[String: Any]] ?? []
        identifiers.formUnion(declarations.compactMap { $0["UTTypeIdentifier"] as? String })
      }
    }
    return identifiers
  }

  @Test(
    "A lock file reaches the preview only where its suffix type belongs to nothing else",
    arguments: ["go.sum", "go.work", "go.work.sum", "Package.resolved"]
  )
  func lockFileNamesArrive(fileName: String) throws {
    let suffix = (fileName as NSString).pathExtension
    let identifier = try #require(MeasuredContentTypes.identifier(forExtension: suffix))
    #expect(
      ContentTypeCatalogue.claimedIdentifiers.contains(identifier),
      "\(suffix) is not claimed, so \(fileName) keeps the system preview")
    #expect(LanguageCatalog.language(forFileName: fileName) != nil, "\(fileName) names no language")
  }

  @Test("A dotfile is typed public.data, which is how it reaches the preview")
  func dotfilesArePublicData() throws {
    // The oracle is a real file, not a guess about how LaunchServices reads a leading dot: a
    // `.gitignore` has no extension, so the dynamic type it used to be claimed under could
    // never have matched it. Every dotfile arrives through the one `public.data` claim and its
    // name is what decides the language.
    let folder = FileManager.default.temporaryDirectory.appending(
      path: "spacebar-dotfiles-\(UUID())")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for name in [".env", ".envrc", ".gitignore", ".editorconfig", ".dockerignore", ".bashrc"] {
      let url = folder.appending(path: name)
      try Data("APP_TOKEN=pw\n".utf8).write(to: url)
      let resolution = try url.resourceValues(forKeys: [.contentTypeKey])
      let identifier = try #require(resolution.contentType?.identifier, "\(name) has no type")
      #expect(
        identifier == MeasuredContentTypes.identifierForUntypedFiles, "\(name) is \(identifier)")
      #expect(LanguageCatalog.language(forFileName: name) != nil, "\(name) names no language")
    }
  }

  @Test("A suffix that belongs to another kind of file is not claimed")
  func broadSuffixesStayWithTheirOwnPreviews() {
    // `.mod` is Fortran and tracker music, `.inc` is assembler and PHP includes. Claiming either
    // would take those files away from their own previewers to show a `go.mod` or a Makefile
    // include, which is the trade D-020 refuses.
    for suffix in ["mod", "inc"] {
      guard let identifier = MeasuredContentTypes.identifier(forExtension: suffix) else { continue }
      #expect(!ContentTypeCatalogue.claimedIdentifiers.contains(identifier), "\(suffix) is claimed")
    }
  }

  @Test("A web page keeps the system's rendered preview, and HTML is still coloured elsewhere")
  func webPagesStayWithTheSystemPreview() {
    // D-028: macOS renders a page, which is the better preview of a page, so the two types
    // `.html`, `.htm` and `.xhtml` carry are withheld. Withholding the claim is not dropping
    // the language: `.html` still resolves to HTML and HTML still has the grammar that colours
    // a raw HTML block inside a Markdown document.
    #expect(!ContentTypeCatalogue.claimedIdentifiers.contains("public.html"))
    #expect(!ContentTypeCatalogue.claimedIdentifiers.contains("public.xhtml"))
    #expect(LanguageCatalog.language(forFileExtension: "html")?.id == "html")
    #expect(LanguageCatalog.language(forFileExtension: "htm")?.id == "html")
    #expect(LanguageCatalog.language(forFileExtension: "xhtml")?.id == "html")
    #expect(LanguageCatalog.html.grammar == "html")
  }

  @Test("A language without a grammar claims a type only where macOS has nothing better")
  func grammarlessLanguagesClaimOnlyTheAllowList() {
    // Taking a file type away from a preview that already draws it better is a regression, so
    // a grammar-less language stays out of `QLSupportedContentTypes` unless it is one of the
    // named exceptions. CSV is the case that matters: macOS previews it as a table.
    for language in LanguageCatalog.languages where language.grammar == nil {
      let isAllowedToClaim = ContentTypeCatalogue.claimsWithoutGrammar.contains(language.id)
      if !language.contentTypes.isEmpty {
        #expect(
          isAllowedToClaim, "\(language.id) claims \(language.contentTypes) without a grammar")
      }
    }
    #expect(!ContentTypeCatalogue.claimedIdentifiers.contains("public.comma-separated-values-text"))
  }

  @Test("The environment language claims exactly the types its names are typed as")
  func environmentLanguageClaimsItsSuffixTypes() {
    let claimed = Set(LanguageCatalog.environment.contentTypes)
    // `.env`, from its extension, and the six suffixes a variant is named with. `.env.template`
    // is deliberately absent: macOS gives that suffix to a document type an application
    // declares, and a preview that took it over would intercept someone else's documents.
    let expected = (["env", "local", "development", "production", "test", "example", "sample"])
      .compactMap { MeasuredContentTypes.identifier(forExtension: $0) }
    #expect(claimed == Set(expected), "the environment language claims \(claimed.sorted())")
  }

  @Test("F# claims the type macOS actually gives `.fs`, and `.frag` stays plain text")
  func fsharpClaimsTheTypeMacOSShips() {
    // The claim has to be the GLSL fragment-shader type, or `.fs` never reaches the preview.
    #expect(LanguageCatalog.fsharp.contentTypes.contains("org.khronos.glsl.fragment-shader"))
    // `.fsx` and `.fsi` have no declared type at all, so they are reached by their dynamic
    // identifier; `.fs` is reached by the shader type above.
    #expect(LanguageCatalog.fsharp.contentTypes.contains { $0.hasPrefix("dyn.") })
    // The other GLSL shader extension is not F#. No language claims `.frag`, so a shader saved
    // with it is drawn as plain text rather than coloured as somebody else's code.
    #expect(LanguageCatalog.language(forFileExtension: "frag") == nil)
  }
}
