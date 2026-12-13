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
    .library(name: "PreviewRendering", targets: ["PreviewRendering"]),
    .executable(name: "spacebar-fuzz", targets: ["MarkdownFuzzingCLI"]),
  ],
  dependencies: [
    // CommonMark and GFM (tables, task lists, strikethrough) into a tree, never into HTML.
    .package(url: "https://github.com/swiftlang/swift-markdown.git", "0.9.0"..<"0.10.0"),
    // The C parser swift-markdown is built on, used directly only to measure a file's nesting
    // without recursion before swift-markdown converts it recursively.
    .package(url: "https://github.com/swiftlang/swift-cmark.git", "0.9.0"..<"0.10.0"),
    // Mathematics drawn with native Core Text, so a formula needs neither WebKit nor a network.
    .package(url: "https://github.com/mgriebling/SwiftMath.git", exact: "1.8.0"),
  ],
  targets: [
    // The pure domain: how much of a file may be read, and how much coloured. No AppKit.
    .target(name: "PreviewCore", swiftSettings: warningPolicy),
    // Adapters: source text and Markdown become tokens and blocks.
    .target(
      name: "SyntaxHighlighting", dependencies: ["PreviewCore"], swiftSettings: warningPolicy),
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
      name: "PreviewCoreTests", dependencies: ["PreviewCore"], swiftSettings: warningPolicy),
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
      dependencies: ["PreviewRendering", "MarkdownParsing", "MarkdownFuzzing"],
      exclude: ["Snapshots"],
      swiftSettings: warningPolicy
    ),
    // Reads the repository as data: the module boundaries, the entitlements and the plists.
    .testTarget(
      name: "ProjectRulesTests", dependencies: ["MarkdownParsing"], swiftSettings: warningPolicy),
  ]
)
