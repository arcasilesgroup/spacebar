import AppKit
import Foundation
import MarkdownParsing
import PreviewRendering
import Testing

/// The pass criterion of this phase: thirty real Markdown files, rendered, and the result
/// written down so any change to it is a change somebody reviews. The extras written for this
/// repository are recorded the same way, outside the thirty.
@MainActor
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

  @Test("Every fixture renders the way it was recorded", arguments: TestRepository.allFixtureNames)
  func fixtureMatchesItsSnapshot(name: String) throws {
    let markdown = try TestRepository.fixture(named: name)
    let recorded = "# \(name)\n" + SnapshotDump.describe(markdown, appearance: Self.appearance)
    let path = TestRepository.snapshots.appending(
      path: name.replacingOccurrences(of: ".md", with: ".txt"))

    if ProcessInfo.processInfo.environment["SPACEBAR_UPDATE_SNAPSHOTS"] == "1" {
      try FileManager.default.createDirectory(
        at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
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
    for name in TestRepository.allFixtureNames {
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

  @Test(
    "A preview opens no link and draws no picture but a formula",
    arguments: TestRepository.allFixtureNames)
  func nothingIsFetchedOrOpened(name: String) throws {
    let document = MarkdownParser().parse(try TestRepository.fixture(named: name))
    let preview = MarkdownRenderer().render(
      document, availableWidth: 640, appearance: Self.appearance)
    let whole = NSRange(location: 0, length: preview.text.length)
    var links = 0
    var pictures = 0
    preview.text.enumerateAttributes(in: whole) { attributes, _, _ in
      if attributes[.link] != nil { links += 1 }
      if attributes[.attachment] != nil { pictures += 1 }
    }
    #expect(links == 0, "\(name) renders \(links) clickable links")
    #expect(
      pictures <= Self.formulaCount(in: document.blocks),
      "\(name) draws \(pictures) pictures, more than it has formulas")
  }

  private static func formulaCount(in blocks: [MarkdownBlock]) -> Int {
    blocks.reduce(0) { count, block in
      switch block {
      case .math: count + 1
      case .blockQuote(let quoted): count + formulaCount(in: quoted)
      default: count
      }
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
