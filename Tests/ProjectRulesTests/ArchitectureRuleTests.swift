import Foundation
import Testing

/// The dependency graph in `Package.swift` is the architecture rule, but nothing in SwiftPM
/// stops a module from importing more than it declared. That enforcement is this test: the
/// pure domain stays pure (the F1 pass criterion), every module imports only what its place in
/// the graph allows, and the two entry points — which the package cannot see at all — are held
/// to the same list. A module that imports a web engine fails here rather than in review.
@Suite("Architecture rule")
struct ArchitectureRuleTests {
  private struct ModuleBoundary {
    /// The folder the module's sources live in, relative to the repository.
    let folder: String
    /// What it may import: its dependencies, harmless standard modules, and nothing upward.
    let allowedImports: Set<String>
  }

  private static let boundaries = [
    ModuleBoundary(folder: "Sources/GrammarManifest", allowedImports: ["Foundation"]),
    ModuleBoundary(
      folder: "Sources/VendorGrammars", allowedImports: ["Foundation", "GrammarManifest"]),
    ModuleBoundary(
      folder: "Sources/ReleaseSBOM", allowedImports: ["Foundation", "GrammarManifest"]),
    ModuleBoundary(folder: "Sources/PreviewCore", allowedImports: ["Foundation"]),
    ModuleBoundary(folder: "Sources/PreviewPreferences", allowedImports: ["Foundation"]),
    // The host app's onboarding diagnosis reads the system as data. It needs the Markdown
    // types to know what the extension claims, and nothing that draws.
    ModuleBoundary(
      folder: "Sources/ExtensionDiagnosis",
      allowedImports: ["Foundation", "MarkdownParsing", "PreviewCore"]),
    ModuleBoundary(
      folder: "Sources/SyntaxHighlighting",
      // `Grammars` is the C target that carries the tree-sitter parsers; `SwiftTreeSitter` is
      // the runtime's Swift face. Both stop here: the renderer sees tokens, never a tree.
      allowedImports: ["Foundation", "PreviewCore", "Grammars", "SwiftTreeSitter"]
    ),
    ModuleBoundary(
      folder: "Sources/MarkdownParsing",
      allowedImports: [
        "Foundation", "Markdown", "PreviewCore", "UniformTypeIdentifiers", "cmark_gfm",
        "cmark_gfm_extensions",
      ]
    ),
    ModuleBoundary(
      folder: "Sources/MarkdownFuzzing",
      allowedImports: ["Foundation", "MarkdownParsing", "PreviewCore", "PreviewRendering"]
    ),
    ModuleBoundary(
      folder: "Sources/PreviewRendering",
      allowedImports: [
        "AppKit", "Foundation", "MarkdownParsing", "PreviewCore", "SwiftMath",
        "SyntaxHighlighting",
      ]
    ),
    // The two bundles' entry points, declared in project.yml rather than in the package. The
    // extension is where the product's promise is enforced at runtime, so its list stays narrow:
    // AppKit to draw, QuickLookUI to be called, and the shared renderer, loader and preferences.
    ModuleBoundary(
      folder: "QuickLookExtension",
      allowedImports: [
        "AppKit", "Foundation", "PreviewCore", "PreviewPreferences", "PreviewRendering",
        "QuickLookUI",
      ]
    ),
    // The host app renders its own preview window through the same PreviewRendering engine the
    // extension uses, reads the shared preferences, and runs the onboarding diagnosis.
    ModuleBoundary(
      folder: "HostApp",
      allowedImports: [
        "AppKit", "ExtensionDiagnosis", "Foundation", "PreviewCore", "PreviewPreferences",
        "PreviewRendering", "SwiftUI",
      ]),
  ]

  @Test("The pure domain imports no UI framework")
  func previewCoreStaysPure() throws {
    let imports = try declaredImports(inFolder: "Sources/PreviewCore")
    #expect(
      !imports.contains("AppKit"),
      "PreviewCore imported AppKit: the domain must not know a window exists")
    #expect(!imports.contains("SwiftUI"))
  }

  @Test("Every module and entry point imports only what its place in the graph allows")
  func modulesImportOnlyWhatTheyDeclare() throws {
    for boundary in Self.boundaries {
      let undeclared = try declaredImports(inFolder: boundary.folder)
        .subtracting(boundary.allowedImports)
      #expect(
        undeclared.isEmpty,
        "\(boundary.folder) imports \(undeclared.sorted().joined(separator: ", "))"
      )
    }
  }

  @Test("Every folder under Sources/ has a boundary in this rule")
  func everyModuleIsChecked() throws {
    let folders = try FileManager.default.contentsOfDirectory(
      at: RepositoryRoot.url.appending(path: "Sources"), includingPropertiesForKeys: nil,
      options: .skipsHiddenFiles
    ).map(\.lastPathComponent)
    let declared = Set(
      Self.boundaries.compactMap { (boundary: ModuleBoundary) -> String? in
        let prefix = "Sources/"
        guard boundary.folder.hasPrefix(prefix) else { return nil }
        return String(boundary.folder.dropFirst(prefix.count))
      })
    #expect(Set(folders) == declared)
  }

  private static let importModifiers: Set<Substring> = [
    "public", "package", "internal", "fileprivate", "private",
  ]
  private static let importKinds: Set<Substring> = [
    "struct", "class", "enum", "protocol", "typealias", "func", "let", "var",
  ]

  private func declaredImports(inFolder folder: String) throws -> Set<String> {
    let sources = try RepositoryRoot.swiftFileContents(under: folder)
    try #require(!sources.isEmpty, "\(folder) has no Swift file to check")
    var imports: Set<String> = []
    // A semicolon ends a statement, so `import Foundation; import AppKit` is two imports.
    for source in sources {
      for statement in source.split(whereSeparator: { $0.isNewline || $0 == ";" }) {
        var words = statement.split(whereSeparator: \.isWhitespace)
          .drop(while: { $0.hasPrefix("@") || Self.importModifiers.contains($0) })
        guard words.first == "import" else { continue }
        words = words.dropFirst()
        if let kind = words.first, Self.importKinds.contains(kind) { words = words.dropFirst() }
        // `import AppKit` and `import struct AppKit.NSColor` both name the module AppKit.
        guard let path = words.first, let moduleName = path.split(separator: ".").first else {
          continue
        }
        imports.insert(String(moduleName))
      }
    }
    return imports
  }
}
