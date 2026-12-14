import Foundation

/// A tool that fails, and says which command did it.
struct ToolFailure: Error, CustomStringConvertible {
  let description: String
}

/// The tree the tool works on. Found from this file's path, so the tool can be run from
/// anywhere without depending on the current directory.
struct Workspace {
  let repositoryRoot: URL

  var grammarsFolder: URL { repositoryRoot.appending(path: "Grammars") }
  var vendorFolder: URL { grammarsFolder.appending(path: "vendor") }
  var manifestURL: URL { grammarsFolder.appending(path: "grammars.json") }
  /// The merged queries, for a reader. A SwiftPM C target cannot carry a resource, and these
  /// are documentation rather than input: the queries the build uses are compiled in.
  var queryFolder: URL { grammarsFolder.appending(path: "queries/vendored") }
  /// Each grammar's licence, beside its siblings, for the same reason.
  var licenceFolder: URL { grammarsFolder.appending(path: "licenses") }
  var provenanceURL: URL { grammarsFolder.appending(path: "GRAMMARS.md") }
  /// The notices both bundles carry as a resource: every grammar's licence, in one file.
  var licencesURL: URL { grammarsFolder.appending(path: "THIRD_PARTY_LICENSES") }

  /// Where the grammar repositories are checked out. Inside `.build`, because they are a build
  /// cache and not part of the tree: each one carries the upstream project's own Swift files,
  /// and `swift format lint --recursive .` would lint another project's code as ours. The
  /// generated sources and the registry go to `Grammars/vendor/`, which holds no Swift.
  var checkoutFolder: URL { repositoryRoot.appending(path: ".build/grammars-sources") }

  /// The file system, asked for on use: a stored `FileManager` is shared mutable state.
  static var fileManager: FileManager { .default }

  static func locate() -> Workspace {
    let root = URL(filePath: #filePath)
      .deletingLastPathComponent()  // VendorGrammars
      .deletingLastPathComponent()  // Sources
      .deletingLastPathComponent()  // the repository
    return Workspace(repositoryRoot: root)
  }
}

let workspace = Workspace.locate()

/// Runs a command and returns what it wrote, or throws with what it complained.
@discardableResult
func run(_ command: String, _ arguments: [String], in directory: URL? = nil) throws -> String {
  let process = Process()
  // Through `env`, so the tool is found on PATH the way a person's shell finds it.
  process.executableURL = URL(filePath: "/usr/bin/env")
  process.arguments = [command] + arguments
  process.currentDirectoryURL = directory
  let output = Pipe()
  let errorLog = Workspace.fileManager.temporaryDirectory.appending(path: UUID().uuidString)
  Workspace.fileManager.createFile(atPath: errorLog.path, contents: nil)
  defer { try? Workspace.fileManager.removeItem(at: errorLog) }
  let errors = try FileHandle(forWritingTo: errorLog)
  process.standardOutput = output
  process.standardError = errors
  try process.run()
  let produced = output.fileHandleForReading.readDataToEndOfFile()
  process.waitUntilExit()
  try errors.close()
  let complained = try Data(contentsOf: errorLog)
  guard process.terminationStatus == 0 else {
    let message = String(decoding: complained, as: UTF8.self)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    throw ToolFailure(
      description: "\(command) \(arguments.joined(separator: " ")) failed: \(message)")
  }
  return String(decoding: produced, as: UTF8.self)
}

func removeIfPresent(_ url: URL) throws {
  guard Workspace.fileManager.fileExists(atPath: url.path) else { return }
  try Workspace.fileManager.removeItem(at: url)
}

/// Writes a generated file, creating its folder.
func write(_ text: String, to url: URL) throws {
  try Workspace.fileManager.createDirectory(
    at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
  try text.write(to: url, atomically: true, encoding: .utf8)
}
