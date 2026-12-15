import Foundation
import Testing

/// Every action a workflow names is pinned by a full commit SHA, with the release in a trailing
/// comment. A tag can move and take the workflow's next run with it; a SHA cannot. This is the
/// rule the security gate and the release workflow both state, held to the files themselves.
@Suite("Workflow action pins")
struct WorkflowPinningTests {
  @Test("Every third-party action in .github/workflows is pinned by a full commit SHA")
  func everyActionIsPinnedByCommit() throws {
    let folder = RepositoryRoot.url.appending(path: ".github/workflows")
    let workflows = try FileManager.default
      .contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
      .filter { ["yml", "yaml"].contains($0.pathExtension) }
    try #require(!workflows.isEmpty, ".github/workflows holds no workflow")
    for workflow in workflows {
      let contents = try String(contentsOf: workflow, encoding: .utf8)
      for line in contents.split(separator: "\n") {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("- uses:") || trimmed.hasPrefix("uses:") else { continue }
        let reference = trimmed.split(separator: "uses:", maxSplits: 1)[1]
          .trimmingCharacters(in: .whitespaces)
        // A local composite action and a docker image are not repository actions on a tag.
        if reference.hasPrefix("./") || reference.hasPrefix("docker://") { continue }
        let parts = reference.split(separator: "@", maxSplits: 1)
        let message = "\(workflow.lastPathComponent): \(trimmed) is not pinned by full commit SHA"
        guard parts.count == 2 else {
          Issue.record("\(message)")
          continue
        }
        let sha = parts[1].split(separator: " ").first.map(String.init) ?? ""
        #expect(
          sha.count == 40 && sha.allSatisfy(\.isHexDigit),
          "\(message)")
      }
    }
  }
}
