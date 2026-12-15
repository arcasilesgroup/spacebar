import Foundation
import GrammarManifest
import ReleaseSBOM
import Testing

/// The SBOM is a release artifact, so it is held to what a consumer reads from it: every pin
/// the binary was built from, every compiled grammar, the licences they travel under, and
/// dependency entries that point only at components the document declares.
@Suite("Release SBOM")
struct SoftwareBillOfMaterialsTests {
  private static let repository = URL(filePath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()

  private static let timestamp = Date(timeIntervalSince1970: 0)
  private static let serial = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!

  /// The licences README.md records for the five SwiftPM dependencies, kept here so the SBOM's
  /// own licence table is checked against the documentation and not against itself.
  private static let documentedLicenses = [
    "swift-cmark": "BSD-2-Clause",
    "swift-markdown": "Apache-2.0",
    "swift-tree-sitter": "BSD-3-Clause",
    "swiftmath": "MIT",
    "tree-sitter": "MIT",
  ]

  private struct Fixture {
    let packages: ResolvedPackages
    let grammars: GrammarManifest
    let document: SoftwareBillOfMaterials

    init() throws {
      packages = try ResolvedPackages.load(
        at: SoftwareBillOfMaterialsTests.repository.appending(path: "Package.resolved"))
      grammars = try GrammarManifest.load(
        at: SoftwareBillOfMaterialsTests.repository.appending(path: "Grammars/grammars.json"))
      document = try SoftwareBillOfMaterials.make(
        version: "0.1.0", packages: packages, grammars: grammars,
        timestamp: SoftwareBillOfMaterialsTests.timestamp,
        serialNumber: SoftwareBillOfMaterialsTests.serial)
    }
  }

  @Test("The document names Spacebar, every pinned dependency and every compiled grammar")
  func documentNamesWhatShips() throws {
    let fixture = try Fixture()
    let document = fixture.document

    #expect(document.metadata.component.name == "Spacebar")
    #expect(document.metadata.component.version == "0.1.0")
    #expect(document.metadata.component.type == "application")
    #expect(document.metadata.component.licenses.first?.license.id == "Apache-2.0")

    let components = document.components
    #expect(components.count == fixture.packages.pins.count + fixture.grammars.grammars.count)
    let references = components.map(\.bomRef)
    let hasEmptyReference = references.contains { $0.isEmpty }
    #expect(!hasEmptyReference)
    #expect(Set(references).count == references.count, "two components share a bom-ref")

    #expect(Set(fixture.packages.pins.map(\.identity)) == Set(Self.documentedLicenses.keys))
    for pin in fixture.packages.pins {
      let matching = components.filter { $0.name == pin.identity }
      #expect(matching.count == 1, "\(pin.identity) names \(matching.count) components")
      let component = try #require(matching.first)
      #expect(component.version == pin.version)
      #expect(component.licenses.first?.license.id == Self.documentedLicenses[pin.identity])
      #expect(
        component.externalReferences?.contains { $0.url == pin.location } == true,
        "\(pin.identity) carries no link to the repository it came from")
      #expect(
        component.properties?.contains {
          $0.name == "revision" && $0.value == pin.revision
        } == true,
        "\(pin.identity) names no revision")
    }

    for grammar in fixture.grammars.grammars {
      let matching = components.filter { $0.name == "tree-sitter-\(grammar.name)" }
      #expect(matching.count == 1, "grammar \(grammar.name) names \(matching.count) components")
      let component = try #require(matching.first)
      #expect(component.version == grammar.version)
      #expect(component.licenses.first?.license.id == grammar.license)
      #expect(
        component.externalReferences?.contains { $0.url == grammar.repository } == true,
        "grammar \(grammar.name) carries no link to the repository it came from")
    }
  }

  @Test("Every dependency entry points at a component the document declares")
  func dependenciesResolve() throws {
    let fixture = try Fixture()
    let document = fixture.document
    let declared = Set([document.metadata.component.bomRef] + document.components.map(\.bomRef))
    let root = try #require(document.dependencies.first)
    #expect(root.ref == document.metadata.component.bomRef)
    let rootTargets = root.dependsOn ?? []
    #expect(Set(rootTargets) == Set(document.components.map(\.bomRef)))
    #expect(rootTargets.count == document.components.count, "a component is listed twice")
    for dependency in document.dependencies {
      #expect(declared.contains(dependency.ref), "\(dependency.ref) is not declared")
      for target in dependency.dependsOn ?? [] {
        #expect(declared.contains(target), "\(dependency.ref) depends on undeclared \(target)")
      }
    }
    // A dependency entry per component, and the root first, or a scanner has to guess.
    #expect(document.dependencies.count == document.components.count + 1)
  }

  @Test("The encoded document is CycloneDX JSON a scanner can read")
  func encodedDocumentIsCycloneDX() throws {
    let fixture = try Fixture()
    let data = try JSONEncoder().encode(fixture.document)
    let root = try #require(
      try JSONSerialization.jsonObject(with: data) as? [String: Any])

    #expect(root["bomFormat"] as? String == "CycloneDX")
    #expect(root["specVersion"] as? String == "1.5")
    #expect(root["serialNumber"] as? String == "urn:uuid:11111111-2222-3333-4444-555555555555")
    #expect(root["version"] as? Int == 1)
    let metadata = try #require(root["metadata"] as? [String: Any])
    #expect(metadata["timestamp"] as? String == "1970-01-01T00:00:00Z")
    let component = try #require(metadata["component"] as? [String: Any])
    #expect(component["bom-ref"] as? String == "spacebar@0.1.0")
    let components = try #require(root["components"] as? [[String: Any]])
    for entry in components {
      #expect(entry["bom-ref"] is String, "a component carries no bom-ref")
      #expect(entry["type"] as? String == "library")
      #expect(entry["version"] is String)
    }
  }

  @Test("A pin with no recorded licence fails instead of shipping a blank licence")
  func unknownLicenseFails() throws {
    let temporary = FileManager.default.temporaryDirectory.appending(
      path: "spacebar-sbom-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: temporary) }
    let unresolved = temporary.appending(path: "Package.resolved")
    try Data(
      """
      {
        "pins" : [
          {
            "identity" : "mystery-package",
            "kind" : "remoteSourceControl",
            "location" : "https://github.com/example/mystery-package.git",
            "state" : { "revision" : "0123456789abcdef0123456789abcdef01234567", "version" : "1.0.0" }
          }
        ],
        "version" : 3
      }
      """.utf8
    ).write(to: unresolved)
    let packages = try ResolvedPackages.load(at: unresolved)
    let grammars = try GrammarManifest.load(
      at: Self.repository.appending(path: "Grammars/grammars.json"))

    #expect(throws: SoftwareBillOfMaterials.SBOMError.self) {
      _ = try SoftwareBillOfMaterials.make(
        version: "0.1.0", packages: packages, grammars: grammars,
        timestamp: Self.timestamp, serialNumber: Self.serial)
    }
  }
}
