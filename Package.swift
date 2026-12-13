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
    .library(name: "SyntaxHighlighting", targets: ["SyntaxHighlighting"]),
    .library(name: "MarkdownParsing", targets: ["MarkdownParsing"]),
    .library(name: "PreviewRendering", targets: ["PreviewRendering"]),
  ],
  targets: [
    // The pure domain: what a file is and how much of it may be read. No AppKit.
    .target(name: "PreviewCore", swiftSettings: warningPolicy),
    // Adapters: source text and Markdown become tokens and blocks.
    .target(
      name: "SyntaxHighlighting", dependencies: ["PreviewCore"], swiftSettings: warningPolicy),
    .target(name: "MarkdownParsing", dependencies: ["PreviewCore"], swiftSettings: warningPolicy),
    // The only module that knows AppKit: tokens and blocks become attributed text.
    .target(
      name: "PreviewRendering",
      dependencies: ["PreviewCore", "SyntaxHighlighting", "MarkdownParsing"],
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
      dependencies: ["MarkdownParsing"],
      swiftSettings: warningPolicy
    ),
    .testTarget(
      name: "PreviewRenderingTests",
      dependencies: ["PreviewRendering"],
      swiftSettings: warningPolicy
    ),
    // Reads the repository as data: the module boundaries, the entitlements, the CI file.
    .testTarget(name: "ProjectRulesTests", swiftSettings: warningPolicy),
  ]
)
