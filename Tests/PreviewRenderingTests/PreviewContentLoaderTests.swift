import Foundation
import PreviewCore
import Testing

@testable import PreviewRendering

/// The one path from a file to what the renderer paints, shared by the Quick Look extension and
/// the app's own window.
@Suite("Preview content loader")
struct PreviewContentLoaderTests {
  @Test("A `.ts` or `.mts` file is read as TypeScript, the language Quick Look cannot preview")
  func typescriptFilesAreReadAsTypescript() throws {
    for name in ["sample.ts", "sample.mts"] {
      try withTemporaryFile(name: name, bytes: Data("const answer: number = 42\n".utf8)) { url in
        let resolution = try PreviewContentLoader().resolve(fileAt: url)
        guard case .show(let resolved) = resolution,
          case .code(let preview) = resolved.content
        else {
          Issue.record("\(name): expected code content, got \(resolution)")
          return
        }
        #expect(preview.language?.id == "typescript", "\(name) was not TypeScript")
      }
    }
  }

  @Test("A Markdown file becomes a parsed Markdown document")
  func markdownFilesBecomeMarkdownDocuments() throws {
    let markdown = Data("# Title\n\nA paragraph.\n".utf8)
    try withTemporaryFile(name: "README.md", bytes: markdown) { url in
      let resolution = try PreviewContentLoader().resolve(fileAt: url)
      guard case .show(let resolved) = resolution,
        case .markdown(let document) = resolved.content
      else {
        Issue.record("expected Markdown content, got \(resolution)")
        return
      }
      #expect(!document.blocks.isEmpty)
    }
  }

  @Test("A `.env` file has its values hidden before the renderer or highlighter sees them")
  func environmentFilesAreMaskedBeforeRendering() throws {
    try withTemporaryFile(name: ".env", bytes: Data("API_TOKEN=hunter2\n".utf8)) { url in
      let resolution = try PreviewContentLoader().resolve(fileAt: url)
      guard case .show(let resolved) = resolution,
        case .code(let preview) = resolved.content
      else {
        Issue.record("expected code content, got \(resolution)")
        return
      }
      #expect(!preview.text.contains("hunter2"))
      #expect(preview.secretLayout == nil)
    }
  }

  @Test("A binary file is declined instead of drawn")
  func binaryFilesAreDeclined() throws {
    try withTemporaryFile(name: "image.bin", bytes: Data([0x00, 0x01, 0x02, 0x03, 0xFF])) { url in
      let resolution = try PreviewContentLoader().resolve(fileAt: url)
      guard case .decline(let reason) = resolution else {
        Issue.record("expected a decline, got \(resolution)")
        return
      }
      #expect(reason == .binary)
    }
  }

  @Test("A file past the read budget is cut to the budget and says it is shortened")
  func largeFilesAreTruncated() throws {
    let budget = ReadBudget.standard
    let bytes = Data(repeating: UInt8(ascii: "a"), count: budget.maximumBytes + 128)
    try withTemporaryFile(name: "large.txt", bytes: bytes) { url in
      let resolution = try PreviewContentLoader().resolve(fileAt: url)
      guard case .show(let resolved) = resolution,
        case .code(let preview) = resolved.content
      else {
        Issue.record("expected code content, got \(resolution)")
        return
      }
      #expect(resolved.isTruncated)
      #expect(preview.isTruncated)
      #expect(preview.text.utf8.count == budget.maximumBytes)
    }
  }

  private func withTemporaryFile(
    name: String, bytes: Data, body: (URL) throws -> Void
  ) throws {
    let folder = FileManager.default.temporaryDirectory
      .appending(path: "loader-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appending(path: name)
    try bytes.write(to: url)
    try body(url)
  }
}
