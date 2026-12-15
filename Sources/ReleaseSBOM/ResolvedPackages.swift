import Foundation

/// `Package.resolved`, decoded: the SwiftPM dependencies and the exact commit each pin names.
///
/// The release SBOM reports these pins and not the ranges `Package.swift` declares, because the
/// commit in `Package.resolved` is what the shipped binary was built from.
public struct ResolvedPackages: Decodable, Sendable {
  public let pins: [ResolvedPackage]

  public static func load(at url: URL) throws -> ResolvedPackages {
    try JSONDecoder().decode(ResolvedPackages.self, from: Data(contentsOf: url))
  }
}

/// One pin of `Package.resolved`: the repository, its version tag and the exact commit.
public struct ResolvedPackage: Decodable, Sendable {
  /// Lowercased repository name: "swift-markdown", "tree-sitter".
  public let identity: String
  /// The repository URL the pin was fetched from.
  public let location: String
  public let version: String
  public let revision: String

  enum CodingKeys: String, CodingKey {
    case identity, location, state
  }

  enum StateKeys: String, CodingKey {
    case version, revision
  }

  /// The file nests the commit under `state`; the SBOM names it beside the version, so the
  /// model carries it flat.
  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    identity = try container.decode(String.self, forKey: .identity)
    location = try container.decode(String.self, forKey: .location)
    let state = try container.nestedContainer(keyedBy: StateKeys.self, forKey: .state)
    version = try state.decode(String.self, forKey: .version)
    revision = try state.decode(String.self, forKey: .revision)
  }
}
