// swift-tools-version: 6.2
// The dependency graph below is the architecture rule: a target imports only what it
// declares here, and `Tests/ProjectRulesTests` checks the imports the compiler cannot.
// The app and the Quick Look extension live in project.yml: a bundle is not a SwiftPM product.
import PackageDescription

/// A warning that only warns never fails a build, so every target here treats warnings as
/// errors (SE-0480) instead of asking the command line to: on the command line the switch
/// would reach remote package dependencies too.
let warningPolicy: [SwiftSetting] = [.treatAllWarnings(as: .error)]

let package = Package(
  name: "Spacebar",
  platforms: [.macOS(.v15)],
  products: [
    .library(name: "PreviewCore", targets: ["PreviewCore"]),
    .library(name: "PreviewPreferences", targets: ["PreviewPreferences"]),
    .library(name: "PreviewRendering", targets: ["PreviewRendering"]),
    .library(name: "ExtensionDiagnosis", targets: ["ExtensionDiagnosis"]),
    .executable(name: "spacebar-fuzz", targets: ["MarkdownFuzzingCLI"]),
    // The tool that fetches the grammars. It runs before a build and is not part of the app.
    .executable(name: "vendor-grammars", targets: ["VendorGrammars"]),
    // The tool the release workflow runs: writes the CycloneDX SBOM that ships beside the zip.
    .executable(name: "generate-sbom", targets: ["GenerateSBOM"]),
  ],
  dependencies: [
    // CommonMark and GFM (tables, task lists, strikethrough) into a tree, never into HTML.
    .package(url: "https://github.com/swiftlang/swift-markdown.git", "0.9.0"..<"0.10.0"),
    // The C parser swift-markdown is built on, used directly only to measure a file's nesting
    // without recursion before swift-markdown converts it recursively.
    .package(url: "https://github.com/swiftlang/swift-cmark.git", "0.9.0"..<"0.10.0"),
    // Mathematics drawn with native Core Text, so a formula needs neither WebKit nor a network.
    .package(url: "https://github.com/mgriebling/SwiftMath.git", exact: "1.8.0"),
    // The two halves of tree-sitter: the runtime, and the Swift API over it. Both are pinned,
    // and `Package.resolved` is committed, because a grammar and the runtime that reads it have
    // to agree on the tree format. The runtime is pinned to an exact version; the binding is
    // pinned to a commit, because upstream deleted the 0.25.0 tag (its tags stop at 0.10.0)
    // while the commit that tag named remains.
    .package(url: "https://github.com/tree-sitter/tree-sitter", exact: "0.25.10"),
    .package(
      url: "https://github.com/tree-sitter/swift-tree-sitter",
      revision: "08ef81eb8620617b55b08868126707ad72bf754f"),
  ],
  targets: [
    // The compiled grammars. Their sources are not in this repository: `swift run vendor-grammars`
    // fetches the commits `Grammars/grammars.json` pins, and `Grammars/registry.c` is the
    // empty registry a fresh clone builds before that has run.
    .target(
      name: "Grammars",
      dependencies: [.product(name: "TreeSitter", package: "tree-sitter")],
      path: "Grammars",
      exclude: ["grammars.json", "queries", "licenses", "GRAMMARS.md"],
      publicHeadersPath: "include",
      // The runtime's grammar-facing headers, which the fetched parsers include as
      // `tree_sitter/parser.h`. Generated into `Grammars/vendor/include/` by the fetch.
      cSettings: [.headerSearchPath("vendor/include")]
    ),
    // The manifest `Grammars/grammars.json` is. Shared by the tool that fetches the grammars
    // and the test that checks the Swift catalogue and the manifest still agree.
    .target(name: "GrammarManifest", swiftSettings: warningPolicy),
    .executableTarget(
      name: "VendorGrammars", dependencies: ["GrammarManifest"], swiftSettings: warningPolicy),
    // The release's bill of materials: the SwiftPM pins and the grammars, as CycloneDX JSON.
    .target(
      name: "ReleaseSBOM", dependencies: ["GrammarManifest"], swiftSettings: warningPolicy),
    .executableTarget(
      name: "GenerateSBOM", dependencies: ["ReleaseSBOM", "GrammarManifest"],
      path: "Tools/ReleaseSBOM", swiftSettings: warningPolicy),
    // The pure domain: what kind of file this is, how much of it may be read, and which
    // language a name or a first line claims. No AppKit and no tree-sitter.
    .target(name: "PreviewCore", swiftSettings: warningPolicy),
    // The one store the host app writes and the preview reads: the host app's preference
    // domain, read by the extension through its read-only sandbox exception.
    .target(name: "PreviewPreferences", swiftSettings: warningPolicy),
    // The host app's onboarding diagnosis: is the preview extension active, switched off, or
    // covered by another previewer. It reads the system as data, so a fixture tests every state.
    .target(
      name: "ExtensionDiagnosis",
      dependencies: ["PreviewCore", "MarkdownParsing"],
      swiftSettings: warningPolicy
    ),
    // Adapters: source text becomes tokens, Markdown becomes blocks.
    .target(
      name: "SyntaxHighlighting",
      dependencies: [
        "PreviewCore",
        "Grammars",
        .product(name: "SwiftTreeSitter", package: "swift-tree-sitter"),
      ],
      swiftSettings: warningPolicy
    ),
    .target(
      name: "MarkdownParsing",
      dependencies: [
        "PreviewCore",
        .product(name: "Markdown", package: "swift-markdown"),
        .product(name: "cmark-gfm", package: "swift-cmark"),
        .product(name: "cmark-gfm-extensions", package: "swift-cmark"),
      ],
      swiftSettings: warningPolicy
    ),
    // The only module that knows AppKit: tokens and blocks become attributed text.
    .target(
      name: "PreviewRendering",
      dependencies: [
        "PreviewCore", "SyntaxHighlighting", "MarkdownParsing",
        .product(name: "SwiftMath", package: "SwiftMath"),
      ],
      swiftSettings: warningPolicy
    ),
    // Feeds random input to the parser and the renderer: the module the tests run for a
    // moment, and the command `swift run spacebar-fuzz` that runs it for ten minutes.
    .target(
      name: "MarkdownFuzzing",
      dependencies: ["MarkdownParsing", "PreviewRendering"],
      swiftSettings: warningPolicy
    ),
    .executableTarget(
      name: "MarkdownFuzzingCLI",
      dependencies: ["MarkdownFuzzing"],
      path: "Tools/MarkdownFuzzing",
      swiftSettings: warningPolicy
    ),
    .testTarget(
      name: "ReleaseSBOMTests", dependencies: ["ReleaseSBOM", "GrammarManifest"],
      swiftSettings: warningPolicy),
    .testTarget(
      name: "PreviewCoreTests", dependencies: ["PreviewCore"], swiftSettings: warningPolicy),
    .testTarget(
      name: "PreviewPreferencesTests", dependencies: ["PreviewPreferences"],
      swiftSettings: warningPolicy),
    .testTarget(
      name: "ExtensionDiagnosisTests",
      dependencies: ["ExtensionDiagnosis", "PreviewCore", "MarkdownParsing"],
      swiftSettings: warningPolicy),
    .testTarget(
      name: "SyntaxHighlightingTests",
      dependencies: ["SyntaxHighlighting"],
      swiftSettings: warningPolicy
    ),
    .testTarget(
      name: "MarkdownParsingTests",
      dependencies: ["MarkdownParsing", "PreviewCore"],
      swiftSettings: warningPolicy
    ),
    .testTarget(
      name: "PreviewRenderingTests",
      dependencies: [
        "PreviewRendering", "PreviewCore", "SyntaxHighlighting", "MarkdownParsing",
        "MarkdownFuzzing", "PreviewPreferences",
      ],
      // Read from disk by path, like the samples: a snapshot is data a test compares, not a
      // resource the bundle carries.
      exclude: ["Snapshots", "__Snapshots__"],
      swiftSettings: warningPolicy
    ),
    // Reads the repository as data: the module boundaries, the entitlements, the plists and
    // the grammar manifest, each compared with the code it describes.
    .testTarget(
      name: "ProjectRulesTests",
      dependencies: ["MarkdownParsing", "PreviewCore", "GrammarManifest", "PreviewPreferences"],
      swiftSettings: warningPolicy
    ),
  ],
  cLanguageStandard: .gnu11
)
