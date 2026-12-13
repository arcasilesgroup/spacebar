import Foundation
import PreviewCore
import Testing

@Suite("Read budget")
struct ReadBudgetTests {
  @Test("A file under the limit is read whole")
  func readsAFileUnderTheLimitWhole() {
    #expect(ReadBudget.standard.bytesToRead(fromFileOfSize: 4_096) == 4_096)
  }

  @Test("A file exactly at the limit is not truncated")
  func readsAFileAtTheLimitWhole() {
    let limit = ReadBudget.standard.maximumBytes
    #expect(ReadBudget.standard.bytesToRead(fromFileOfSize: limit) == limit)
  }

  @Test("A file past the limit is read only up to it")
  func stopsReadingAtTheLimit() {
    let fortyMiB = 40 << 20
    #expect(
      ReadBudget.standard.bytesToRead(fromFileOfSize: fortyMiB) == ReadBudget.standard.maximumBytes)
  }

  @Test("An empty file reads nothing rather than a negative count")
  func readsNothingFromAnEmptyFile() {
    #expect(ReadBudget.standard.bytesToRead(fromFileOfSize: 0) == 0)
  }

  @Test("Colour stops at its own limit, which is below the reading limit")
  func stopsColouringBeforeItStopsReading() {
    let coloured = ReadBudget.standard.highlightedBytes
    #expect(ReadBudget.standard.colorsText(ofByteCount: coloured))
    #expect(!ReadBudget.standard.colorsText(ofByteCount: coloured + 1))
    #expect(coloured < ReadBudget.standard.maximumBytes)
  }

  @Test("A caller cannot colour more text than it is willing to read")
  func clampsColouringToReading() {
    let cramped = ReadBudget(maximumBytes: 100, highlightedBytes: 4_000)
    #expect(cramped.highlightedBytes == 100)
  }

  @Test("A cut inside a UTF-8 character drops it, and a cut after one keeps it")
  func truncatesOnACharacterBoundary() {
    let budget = ReadBudget(maximumBytes: 3, highlightedBytes: 3)
    // U+20AC EURO SIGN is E2 82 AC in UTF-8 (RFC 3629).
    let cutAfterE282 = budget.visibleText(of: Data([0x61, 0xE2, 0x82, 0xAC]))
    #expect(cutAfterE282.text == "a")
    #expect(cutAfterE282.isTruncated)
    let cutAfterE282AC = budget.visibleText(of: Data([0xE2, 0x82, 0xAC, 0x62]))
    #expect(cutAfterE282AC.text == "\u{20AC}")
    #expect(cutAfterE282AC.isTruncated)
  }
}
