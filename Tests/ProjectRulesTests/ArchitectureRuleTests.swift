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

  private func declaredImports(of module: String) throws -> Set<String> {
    var imports: Set<String> = []
    for source in try RepositoryRoot.swiftFileContents(under: "Sources/\(module)") {
      for line in source.split(separator: "\n") {
        let words = line.split(separator: " ")
        guard words.count >= 2, words[0] == "import" else { continue }
        // `import Foundation` and `import class Foundation.NSObject` both name the module second.
        let moduleName = words[1].contains(".") ? words[1].split(separator: ".")[0] : words[1]
        imports.insert(String(moduleName))
      }
    }
    return imports
  }
}
