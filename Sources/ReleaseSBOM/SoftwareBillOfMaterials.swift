import Foundation
import GrammarManifest

/// The release's CycloneDX bill of materials: Spacebar itself, the five SwiftPM dependencies
/// `Package.resolved` pins, and the grammars `Grammars/grammars.json` compiles into the
/// extension. Everything shipped as object code in the zip is named with the version it was
/// built from and the licence it travels under.
public struct SoftwareBillOfMaterials: Encodable, Sendable {
  public let bomFormat = "CycloneDX"
  public let specVersion = "1.5"
  public let serialNumber: String
  public let version = 1
  public let metadata: Metadata
  public let components: [Component]
  public let dependencies: [Dependency]

  /// The SPDX licence each SwiftPM dependency is distributed under. `Package.resolved` records
  /// where a pin came from, not its licence; a pin with no entry here fails the SBOM instead of
  /// shipping a component with a blank licence.
  public static let spdxLicenseByIdentity: [String: String] = [
    "swift-cmark": "BSD-2-Clause",
    "swift-markdown": "Apache-2.0",
    "swift-tree-sitter": "BSD-3-Clause",
    "swiftmath": "MIT",
    "tree-sitter": "MIT",
  ]

  public static let projectURL = "https://github.com/arcasilesgroup/spacebar"

  /// Builds the document for one release. `timestamp` and `serialNumber` are parameters so a
  /// test can hold both still and compare the bytes.
  public static func make(
    version: String,
    packages: ResolvedPackages,
    grammars: GrammarManifest,
    timestamp: Date,
    serialNumber: UUID = UUID()
  ) throws -> SoftwareBillOfMaterials {
    let swiftPMComponents = try packageComponents(packages)
    let components = (swiftPMComponents + grammarComponents(grammars))
      .sorted { $0.bomRef < $1.bomRef }
    let root = rootComponent(version: version)
    let dependencies =
      [Dependency(ref: root.bomRef, dependsOn: components.map(\.bomRef))]
      + components.map { Dependency(ref: $0.bomRef, dependsOn: nil) }
    return SoftwareBillOfMaterials(
      serialNumber: "urn:uuid:\(serialNumber.uuidString.lowercased())",
      metadata: Metadata(
        timestamp: iso8601(timestamp),
        tools: [Tool(vendor: "Arcasiles Group", name: "generate-sbom")],
        component: root
      ),
      components: components,
      dependencies: dependencies
    )
  }

  private static func rootComponent(version: String) -> Component {
    Component(
      type: "application",
      bomRef: "spacebar@\(version)",
      name: "Spacebar",
      version: version,
      description: "Native Quick Look previews for code and Markdown on macOS.",
      licenses: [LicenseChoice(license: License(id: "Apache-2.0"))],
      externalReferences: [
        ExternalReference(type: "vcs", url: projectURL),
        ExternalReference(
          type: "distribution", url: "\(projectURL)/releases/tag/v\(version)"),
      ],
      properties: nil
    )
  }

  private static func packageComponents(_ packages: ResolvedPackages) throws -> [Component] {
    try packages.pins.map { pin -> Component in
      guard let license = spdxLicenseByIdentity[pin.identity] else {
        throw SBOMError.unknownLicense(identity: pin.identity)
      }
      return Component(
        type: "library",
        bomRef: "swiftpm:\(pin.identity)@\(pin.version)",
        name: pin.identity,
        version: pin.version,
        description: nil,
        licenses: [LicenseChoice(license: License(id: license))],
        externalReferences: [ExternalReference(type: "vcs", url: pin.location)],
        properties: [Property(name: "revision", value: pin.revision)]
      )
    }
  }

  private static func grammarComponents(_ grammars: GrammarManifest) -> [Component] {
    grammars.grammars.map { grammar -> Component in
      var properties = [Property]()
      if let revision = grammar.revision {
        properties.append(Property(name: "revision", value: revision))
      }
      if let asset = grammar.asset {
        properties.append(Property(name: "asset-sha256", value: asset.sha256))
      }
      let pinnedTo = grammar.revision ?? grammar.version
      return Component(
        type: "library",
        bomRef: "grammar:\(grammar.name)@\(pinnedTo)",
        name: "tree-sitter-\(grammar.name)",
        version: grammar.version,
        description: grammar.summary,
        licenses: [LicenseChoice(license: License(id: grammar.license))],
        externalReferences: [ExternalReference(type: "vcs", url: grammar.repository)],
        properties: properties.isEmpty ? nil : properties
      )
    }
  }

  public enum SBOMError: Error, CustomStringConvertible {
    case unknownLicense(identity: String)

    public var description: String {
      switch self {
      case .unknownLicense(let identity):
        "no licence is recorded for SwiftPM pin \(identity); add it to spdxLicenseByIdentity"
      }
    }
  }

  public struct Metadata: Encodable, Sendable {
    public let timestamp: String
    public let tools: [Tool]
    public let component: Component
  }

  public struct Tool: Encodable, Sendable {
    public let vendor: String
    public let name: String
  }

  public struct LicenseChoice: Encodable, Sendable {
    public let license: License
  }

  public struct License: Encodable, Sendable {
    public let id: String
  }

  public struct ExternalReference: Encodable, Sendable {
    public let type: String
    public let url: String
  }

  public struct Property: Encodable, Sendable {
    public let name: String
    public let value: String
  }

  public struct Dependency: Encodable, Sendable {
    public let ref: String
    public let dependsOn: [String]?
  }

  private static func iso8601(_ date: Date) -> String {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    return formatter.string(from: date)
  }
}

/// One component of the bill of materials: the app, a SwiftPM dependency or a grammar.
public struct Component: Encodable, Sendable {
  public let type: String
  public let bomRef: String
  public let name: String
  public let version: String
  public let description: String?
  public let licenses: [SoftwareBillOfMaterials.LicenseChoice]
  public let externalReferences: [SoftwareBillOfMaterials.ExternalReference]?
  public let properties: [SoftwareBillOfMaterials.Property]?

  enum CodingKeys: String, CodingKey {
    case type, name, version, description, licenses, externalReferences, properties
    case bomRef = "bom-ref"
  }
}
