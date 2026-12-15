import Foundation
import GrammarManifest
import ReleaseSBOM

/// Writes the release's CycloneDX bill of materials. The release workflow runs it from the
/// repository root after the tag and `project.yml` version have been checked against each other:
///
///     swift run generate-sbom --version 0.1.0 --output Spacebar-0.1.0.cdx.json
///
/// It reads `Package.resolved` and `Grammars/grammars.json` from the working directory, so the
/// document names the pins and grammars this checkout actually carries.
@main
struct GenerateSBOM {
  static func main() {
    do {
      try run()
    } catch {
      FileHandle.standardError.write(Data("generate-sbom: \(error)\n".utf8))
      exit(1)
    }
  }

  private static func run() throws {
    let options = try Options(arguments: Array(CommandLine.arguments.dropFirst()))
    let packages = try ResolvedPackages.load(at: URL(filePath: "Package.resolved"))
    let grammars = try GrammarManifest.load(at: URL(filePath: "Grammars/grammars.json"))
    let document = try SoftwareBillOfMaterials.make(
      version: options.version, packages: packages, grammars: grammars, timestamp: Date())
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    var output = try encoder.encode(document)
    output.append(Data("\n".utf8))
    try output.write(to: URL(filePath: options.output), options: .atomic)
    print(
      "SBOM written to \(options.output): \(document.components.count) components, "
        + "\(document.dependencies.count) dependency entries")
  }
}

private struct Options {
  let version: String
  let output: String

  init(arguments: [String]) throws {
    var version: String?
    var output: String?
    var iterator = arguments.makeIterator()
    while let argument = iterator.next() {
      switch argument {
      case "--version":
        version = iterator.next()
      case "--output":
        output = iterator.next()
      default:
        throw OptionError.unknown(argument)
      }
    }
    guard let version, !version.isEmpty else {
      throw OptionError.missing("--version <marketing version>")
    }
    guard let output, !output.isEmpty else {
      throw OptionError.missing("--output <path>")
    }
    self.version = version
    self.output = output
  }

  enum OptionError: Error, CustomStringConvertible {
    case missing(String)
    case unknown(String)

    var description: String {
      switch self {
      case .missing(let option): "missing \(option)"
      case .unknown(let argument): "unknown argument \(argument)"
      }
    }
  }
}
