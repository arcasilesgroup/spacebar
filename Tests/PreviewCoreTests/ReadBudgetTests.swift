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
  func stopsColouringLaterThanItStopsReading() {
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
}
