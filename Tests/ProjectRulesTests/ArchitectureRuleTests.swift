import Foundation
import Testing

/// The dependency graph in `Package.swift` is the architecture rule, but nothing in SwiftPM
/// stops a module from importing more than it declared. That enforcement is this test: the
/// pure domain stays pure (the F1 pass criterion), and every module imports only what its
/// place in the graph allows.
@Suite("Architecture rule")
struct ArchitectureRuleTests {
  private struct ModuleBoundary {
    /// The module's folder under `Sources/`.
    let name: String
    /// What it may import: its dependencies, harmless standard modules, and nothing upward.
    let allowedImports: Set<String>
  }

  private static let boundaries = [
    ModuleBoundary(name: "PreviewCore", allowedImports: ["Foundation"]),
    ModuleBoundary(name: "SyntaxHighlighting", allowedImports: ["Foundation", "PreviewCore"]),
    ModuleBoundary(name: "MarkdownParsing", allowedImports: ["Foundation", "PreviewCore"]),
    ModuleBoundary(
      name: "PreviewRendering",
      allowedImports: [
        "AppKit", "Foundation", "PreviewCore", "SyntaxHighlighting", "MarkdownParsing",
      ]
    ),
  ]

  @Test("The pure domain imports no UI framework")
  func previewCoreStaysPure() throws {
    let imports = try declaredImports(of: "PreviewCore")
    #expect(
      !imports.contains("AppKit"),
      "PreviewCore imported AppKit: the domain must not know a window exists")
    #expect(!imports.contains("SwiftUI"))
  }

  @Test("A module imports only what its place in the graph allows")
  func modulesImportOnlyWhatTheyDeclare() throws {
    for boundary in Self.boundaries {
      let undeclared = try declaredImports(of: boundary.name).subtracting(boundary.allowedImports)
      #expect(
        undeclared.isEmpty,
        "\(boundary.name) imports \(undeclared.sorted().joined(separator: ", "))"
      )
    }
  }

  @Test("Only the rendering module knows AppKit")
  func onlyRenderingKnowsAppKit() throws {
    for boundary in Self.boundaries where boundary.name != "PreviewRendering" {
      #expect(
        !(try declaredImports(of: boundary.name)).contains("AppKit"),
        "\(boundary.name) imported AppKit")
    }
  }

  @Test("Every module under Sources/ has a boundary in this rule")
  func everyModuleIsChecked() throws {
    let folders = try FileManager.default.contentsOfDirectory(
      at: RepositoryRoot.url.appending(path: "Sources"), includingPropertiesForKeys: nil,
      options: .skipsHiddenFiles
    ).map(\.lastPathComponent)
    #expect(Set(folders) == Set(Self.boundaries.map(\.name)))
  }

  private static let importModifiers: Set<Substring> = [
    "public", "package", "internal", "fileprivate", "private",
  ]
  private static let importKinds: Set<Substring> = [
    "struct", "class", "enum", "protocol", "typealias", "func", "let", "var",
  ]

  private func declaredImports(of module: String) throws -> Set<String> {
    let sources = try RepositoryRoot.swiftFileContents(under: "Sources/\(module)")
    try #require(!sources.isEmpty, "Sources/\(module) has no Swift file to check")
    var imports: Set<String> = []
    for source in sources {
      for line in source.split(whereSeparator: \.isNewline) {
        var words = line.split(whereSeparator: { $0.isWhitespace || $0 == ";" })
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
