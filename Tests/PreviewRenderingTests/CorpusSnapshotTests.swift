import AppKit
import Foundation
import MarkdownParsing
import PreviewRendering
import Testing

/// The pass criterion of this phase: thirty real Markdown files, rendered, and the result
/// written down so any change to it is a change somebody reviews.
@Suite("Markdown corpus")
struct CorpusSnapshotTests {
  private static var appearance: NSAppearance {
    NSAppearance(named: .aqua) ?? NSAppearance.currentDrawing()
  }

  @Test("The corpus holds thirty real Markdown files")
  func theCorpusIsComplete() {
    let names = TestRepository.fixtureNames
    #expect(
      names.count == 30, "the corpus has \(names.count) files: \(names.joined(separator: ", "))")
    for name in names {
      #expect((try? TestRepository.fixture(named: name))?.isEmpty == false, "\(name) is empty")
    }
  }

  @Test("Every fixture renders the way it was recorded", arguments: TestRepository.fixtureNames)
  func fixtureMatchesItsSnapshot(name: String) throws {
    let markdown = try TestRepository.fixture(named: name)
    let recorded = "# \(name)\n" + SnapshotDump.describe(markdown, appearance: Self.appearance)
    let path = TestRepository.snapshots.appending(
      path: name.replacingOccurrences(of: ".md", with: ".txt"))

    if ProcessInfo.processInfo.environment["SPACEBAR_UPDATE_SNAPSHOTS"] == "1" {
      try FileManager.default.createDirectory(
        at: TestRepository.snapshots, withIntermediateDirectories: true)
      try recorded.write(to: path, atomically: true, encoding: .utf8)
      return
    }

    let existing = try String(contentsOf: path, encoding: .utf8)
    let difference = Self.firstDifference(between: existing, and: recorded)
    let explanation = Comment(
      rawValue: "\(name) renders differently\(difference.map { " at line \($0)" } ?? ""). "
        + "Review the change, then record it with SPACEBAR_UPDATE_SNAPSHOTS=1 swift test.")
    #expect(existing == recorded, explanation)
  }

  @Test("Every shape the renderer draws stays inside the text it draws over")
  func decorationsStayInsideTheText() throws {
    for name in TestRepository.fixtureNames {
      let markdown = try TestRepository.fixture(named: name)
      for width in [CGFloat(320), CGFloat(640), CGFloat(1200)] {
        let preview = MarkdownRenderer().render(
          MarkdownParser().parse(markdown), availableWidth: width, appearance: Self.appearance)
        for decoration in preview.decorations {
          #expect(
            decoration.range.location >= 0
              && decoration.range.location + decoration.range.length <= preview.text.length,
            "\(name) at \(Int(width))pt has a \(decoration.kind.rawValue) outside its text")
        }
      }
    }
  }

  @Test("No fixture asks the preview for anything but text")
  func noFixtureReachesTheNetwork() throws {
    // The rule is structural — the model has nowhere to put a request — and this test states
    // it over the corpus so a future block kind has to face thirty real files.
    for name in TestRepository.fixtureNames {
      let document = MarkdownParser().parse(try TestRepository.fixture(named: name))
      let kinds = document.blocks.map(\.kind)
      #expect(!kinds.contains { $0.rawValue.lowercased().contains("html") })
    }
  }

  private static func firstDifference(between existing: String, and rendered: String) -> Int? {
    let old = existing.components(separatedBy: "\n")
    let new = rendered.components(separatedBy: "\n")
    for index in 0..<max(old.count, new.count) {
      let left = index < old.count ? old[index] : "<missing>"
      let right = index < new.count ? new[index] : "<missing>"
      if left != right { return index + 1 }
    }
    return nil
  }
}
