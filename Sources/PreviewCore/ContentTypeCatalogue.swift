import Foundation

/// What macOS calls a file, for the extensions this product cares about.
///
/// Quick Look matches content types exactly — it does not look at a type's parents — so a
/// previewer has to name every type it answers to. Those names are not inventable: macOS
/// either has one, another application declared one, or LaunchServices mints a dynamic
/// identifier whose hash encodes the extension. So the table below is a measurement, taken
/// on macOS 26.6.2 with
///
///     swift -e 'import UniformTypeIdentifiers; print(UTType(filenameExtension: "rs")!.identifier)'
///
/// and it is committed rather than computed at build time, because a build that asks the
/// running system produces different answers on different machines. `ContentTypeTests`
/// re-measures on the machine running the tests and fails when the system disagrees, so a
/// macOS release that changes a type shows up as a failing test rather than as a preview
/// that silently stops appearing.
public enum MeasuredContentTypes {
  /// The system release the measurements came from.
  public static let measuredOn = "macOS 26.6.2 (25G83)"

  /// The identifier macOS assigns to an extension, or nil when it assigns none at all.
  public static func identifier(forExtension fileExtension: String) -> String? {
    identifierByExtension[fileExtension.lowercased()]
  }

  /// Extensions macOS types as `public.data` — the ones with no type of their own.
  public static let identifierForUntypedFiles = "public.data"

  // Measured, never guessed. A dynamic identifier (`dyn.*`) is the system's hash of the
  // extension: stable across machines, and the only name an unclaimed extension has.
  static let identifierByExtension: [String: String] = [
    // Shell and build
    "sh": "public.shell-script",
    "bash": "public.bash-script",
    "zsh": "public.zsh-script",
    "mk": "public.make-source",
    "gmk": "public.make-source",
    "dockerfile": "dyn.ah62d4rv4ge80k55drrw1e3xmrvwu",

    // Rust
    "rs": "dyn.ah62d4rv4ge81e62",

    // Data and configuration
    "toml": "public.toml",
    "cfg": "public.toml",
    "yaml": "public.yaml",
    "yml": "public.yaml",
    "json": "public.json",
    "jsonc": "dyn.ah62d4rv4ge80y65tr3vu",
    "jsonl": "dyn.ah62d4rv4ge80y65tr30a",
    "lock": "dyn.ah62d4rv4ge80255drq",
    "ini": "com.microsoft.ini",
    "properties": "dyn.ah62d4rv4ge81a6xtsbw1e7dmqz3u",
    "env": "dyn.ah62d4rv4ge80n5x0",
    "conf": "dyn.ah62d4rv4ge80g55sq2",
    "plist": "com.apple.property-list",

    // Python and Ruby
    "py": "public.python-script",
    "pyi": "public.python-script",
    "pyw": "public.python-script",
    "rb": "public.ruby-script",
    "rake": "public.ruby-script",
    "gemspec": "public.ruby-script",
    "ru": "public.ruby-script",

    // Go
    "go": "dyn.ah62d4rv4ge80s52",
    // Measured only because `ContentTypeTests.broadSuffixesStayWithTheirOwnPreviews` reads it to
    // hold that the type is not claimed; no language names `mod`, and `.inc` is not here at all.
    "mod": "dyn.ah62d4rv4ge80455e",
    "sum": "dyn.ah62d4rv4ge81g7pr",

    // JavaScript and TypeScript
    "js": "com.netscape.javascript-source",
    "mjs": "com.netscape.javascript-source",
    "cjs": "dyn.ah62d4rv4ge80g4xx",
    "jsx": "dyn.ah62d4rv4ge80y652",
    "tsx": "com.microsoft.typescript",
    "cts": "dyn.ah62d4rv4ge80g7dx",

    // Web
    "html": "public.html",
    "htm": "public.html",
    "css": "public.css",
    "scss": "dyn.ah62d4rv4ge81g25xsq",
    "sass": "dyn.ah62d4rv4ge81g2pxsq",
    "svelte": "dyn.ah62d4rv4ge81g7xfrv4gn",
    "vue": "dyn.ah62d4rv4ge81q7pf",
    "astro": "dyn.ah62d4rv4ge80c65ysm1u",
    "xml": "public.xml",

    // C family
    "c": "public.c-source",
    "h": "public.c-header",
    "cc": "public.c-plus-plus-source",
    "cpp": "public.c-plus-plus-source",
    "cxx": "public.c-plus-plus-source",
    "hpp": "public.c-plus-plus-header",
    "hh": "public.c-plus-plus-header",
    "ipp": "public.c-plus-plus-header",
    "m": "public.objective-c-source",
    "mm": "public.objective-c-plus-plus-source",
    "swift": "public.swift-source",

    // JVM and .NET
    "java": "com.sun.java-source",
    "kt": "dyn.ah62d4rv4ge8007a",
    "kts": "dyn.ah62d4rv4ge8007dx",
    "cs": "dyn.ah62d4rv4ge80g62",
    "csx": "dyn.ah62d4rv4ge80g652",
    "fs": "org.khronos.glsl.fragment-shader",
    "fsx": "dyn.ah62d4rv4ge80q652",
    "fsi": "dyn.ah62d4rv4ge80q65m",
    "vb": "dyn.ah62d4rv4ge81q2u",
    "csproj": "dyn.ah62d4rv4ge80g65usm10y",
    "fsproj": "dyn.ah62d4rv4ge80q65usm10y",
    "vbproj": "dyn.ah62d4rv4ge81q2xusm10y",
    "props": "dyn.ah62d4rv4ge81a6xtsb3u",
    "targets": "dyn.ah62d4rv4ge81k2pwq7w1k62",
    "slnx": "dyn.ah62d4rv4ge81g5dsta",
    "resx": "dyn.ah62d4rv4ge81e3pxta",
    "xaml": "dyn.ah62d4rv4ge81u2prru",
    "razor": "dyn.ah62d4rv4ge81e2p4r73a",
    "cshtml": "dyn.ah62d4rv4ge80g65ksv002",

    // Everything else with a grammar
    "php": "public.php-script",
    "sql": "org.iso.sql",
    "graphql": "dyn.ah62d4rv4ge80s6xbsbyhc5a",
    "gql": "dyn.ah62d4rv4ge80s6pq",
    "proto": "public.protobuf-source",
    "lua": "dyn.ah62d4rv4ge8027pb",
    "dart": "dyn.ah62d4rv4ge80k2pwsu",
    "ex": "dyn.ah62d4rv4ge80n8a",
    "exs": "dyn.ah62d4rv4ge80n8dx",
    "zig": "dyn.ah62d4rv4ge81y4ph",
    "nix": "dyn.ah62d4rv4ge8064p2",
    "hcl": "dyn.ah62d4rv4ge80u25q",
    "tf": "dyn.ah62d4rv4ge81k3u",
    "tfvars": "dyn.ah62d4rv4ge81k3x0qf3hg",
    "ps1": "dyn.ah62d4rv4ge81a63v",
    "psm1": "dyn.ah62d4rv4ge81a65rge",
    "psd1": "dyn.ah62d4rv4ge81a65ege",

    // The suffixes an environment file is named with. macOS types `.env.local` by its last
    // suffix, so these are what the preview has to claim to see the file at all. They are
    // broad tags — anything ending in `.test` or `.production` is typed this way — which is
    // why only a *name* that starts with `.env` is masked once the file arrives.
    "local": "dyn.ah62d4rv4ge80255dqf0a",
    "development": "dyn.ah62d4rv4ge80k3p0qz0g86drqz1hk",
    "production": "dyn.ah62d4rv4ge81a6xtqv40g7dmr71a",
    "test": "dyn.ah62d4rv4ge81k3pxsu",
    "example": "dyn.ah62d4rv4ge80n8dbrz2g23k",
    "sample": "dyn.ah62d4rv4ge81g2prsb0gn",

    // The suffixes a lock file is named with and whose type nothing else declares. `.mod` and
    // `.inc` are deliberately absent: they belong to Fortran modules, tracker music and
    // assembler includes, so claiming them would take those files away from their own
    // previewers to show a lock file, and a `go.mod` keeps the system preview instead.
    "work": "dyn.ah62d4rv4ge81s55wrq",
    "resolved": "dyn.ah62d4rv4ge81e3pxr70hq3pe",

    // Shell scripts macOS already types
    "command": "com.apple.terminal.shell-script",
    "tool": "com.apple.terminal.shell-script",
    "ksh": "public.ksh-script",

    // Xcode's own file types
    "entitlements": "com.apple.xcode.entitlements-property-list",
    "xcconfig": "com.apple.xcode.configsettings",
    "stringsdict": "com.apple.xcode.strings-dictionary",
    "xib": "com.apple.interfacebuilder.document.cocoa",
    "storyboard": "com.apple.dt.interfacebuilder.document.storyboard",

    // Documents this product shows as text
    "xhtml": "public.xhtml",
    "xsd": "dyn.ah62d4rv4ge81u65e",
    "xsl": "dyn.ah62d4rv4ge81u65q",
    "nuspec": "dyn.ah62d4rv4ge8067pxsbw0g",
    "phtml": "public.php-script",

    // Zig's package manifest
    "zon": "dyn.ah62d4rv4ge81y55s",
  ]
}

/// The type claims of the whole product, built from the measurement above.
///
/// The extension's `Info.plist` lists these and the host app imports the identifiers that
/// belong to somebody else; `TypeClaimParityTests` reads both plists back and fails when they
/// and this catalogue disagree, so the three can never drift apart in silence.
public enum ContentTypeCatalogue {
  /// Types an application declares rather than macOS, imported so their names resolve on a
  /// machine that does not have that application. Each key is one of them, with the extensions
  /// this product declares for it; the conformances live beside them in the host app's plist.
  ///
  /// Whether a type is macOS's or an application's is measured, not remembered: a type is
  /// macOS's when the system's own type bundle declares it, and `ContentTypeTests` reads that
  /// bundle and fails when a claimed type is neither declared there nor imported here, or is
  /// imported here although macOS already declares it. Every one below is Xcode's.
  public static let importedTypeExtensions: [String: [String]] = [
    "public.toml": ["toml", "cfg"],
    "com.microsoft.typescript": ["tsx"],
    "com.microsoft.ini": ["ini"],
    "org.iso.sql": ["sql"],
    "public.protobuf-source": ["proto"],
    // A GLSL shader saved as `.fs` is painted as F#: this type is the only way F# arrives.
    "org.khronos.glsl.fragment-shader": ["fs"],
    "com.apple.xcode.configsettings": ["xcconfig"],
    "com.apple.xcode.entitlements-property-list": ["entitlements"],
    "com.apple.xcode.strings-dictionary": ["stringsdict"],
    "com.apple.interfacebuilder.document.cocoa": ["xib"],
    "com.apple.dt.interfacebuilder.document.storyboard": ["storyboard"],
  ]

  /// The identifiers of the imported types above.
  public static let importedIdentifiers = Set(importedTypeExtensions.keys)

  /// The grammar-less languages whose types this bundle still claims.
  ///
  /// A language with no grammar is shown as text, which is only worth doing where macOS does
  /// not already preview the file better. Comma-separated values are a table to macOS and grey
  /// text here; a patch file, a Gradle build or a Haskell module is the same grey text either
  /// way, and claiming them would replace someone else's preview with no gain. The three below
  /// are the exception, and each for a reason: an environment file is what the masking promise
  /// is about, a lock file has no preview at all, and Visual Basic is named in the plan. Plain
  /// text is not here because it claims nothing: a `.gitignore` has no
  /// extension and arrives as `public.data` like every other dotfile.
  public static let claimsWithoutGrammar: Set<String> = [
    "dotenv", "lockfile", "visual-basic",
  ]

  /// The types this product declines to claim, and why.
  ///
  /// Quick Look hands a claimed type to this previewer and to no one else, so withholding one
  /// leaves the file to the preview that already draws it. macOS renders a web page, which is a
  /// better preview of a page than the page's source, so `public.html` and `public.xhtml` stay
  /// with the system (D-028). Only the claim is withheld: the HTML grammar still colours a raw
  /// HTML block inside a Markdown document and the markup Svelte, Vue, Astro and Razor carry.
  public static let withheldIdentifiers: Set<String> = [
    "public.html",
    "public.xhtml",
  ]

  /// The types one language answers to, in the order a reader wants them.
  ///
  /// A language contributes claims only when it has a grammar, or when it is one of the named
  /// exceptions above. That single rule is what keeps this bundle from taking a file type away
  /// from a preview that already draws it better.
  public static func claims(for language: Language) -> [String] {
    guard language.grammar != nil || claimsWithoutGrammar.contains(language.id) else { return [] }

    var claims: Set<String> = []
    for identifier in language.claimedTypeIdentifiers
      + language.fileExtensions.compactMap({
        MeasuredContentTypes.identifier(forExtension: $0)
      })
    {
      claims.insert(identifier)
    }
    return claims.subtracting(withheldIdentifiers).sorted()
  }

  /// Every type every language answers to, deduplicated and sorted, plus `public.data`.
  ///
  /// `public.data` is what a file with no extension is typed as, and that is every dotfile:
  /// `.env`, `.envrc`, `.gitignore` and `.bashrc` are all `public.data`, measured with a real
  /// file rather than assumed — `ContentTypeTests` measures them again. So the dotfiles arrive
  /// through this one claim and their *names* decide which language they are: LaunchServices
  /// never types a leading-dot name by its suffix, so the measurement carries no entry for one.
  public static let claimedIdentifiers: [String] = {
    var identifiers = Set(LanguageCatalog.languages.flatMap(\.contentTypes))
    identifiers.insert(MeasuredContentTypes.identifierForUntypedFiles)
    return identifiers.sorted()
  }()
}
