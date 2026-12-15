import AppKit
import Foundation
import PreviewCore
import PreviewRendering
import SyntaxHighlighting
import Testing

/// The extension prepares the highlight queries when it loads, so the first preview of a fresh
/// process finds them compiled instead of paying for the query inside its first paint. These
/// tests drive the same entry point `PreviewViewController` calls at load.
@MainActor
@Suite("Preview preparation")
struct PreparationTests {
  @Test(
    "Preparing at extension load leaves every vendored grammar compiled before a preview asks",
    .enabled(if: PreparationTests.grammarsAreVendored, PreparationTests.skipReason)
  )
  func preparationCompilesEveryVendoredGrammar() {
    let library = GrammarLibrary.shared

    PreviewRenderer.prepareForPreviews()

    #expect(library.isPrepared(named: "swift"))
    #expect(library.failureReason(named: "swift") == nil)
    let unprepared = library.vendoredNames.filter { !library.isPrepared(named: $0) }
    #expect(unprepared.isEmpty, "still unprepared: \(unprepared.sorted())")
  }

  @Test(
    "The first dense paint after preparation is highlighted and inside the warm dense budget",
    .enabled(if: PreparationTests.grammarsAreVendored, PreparationTests.skipReason)
  )
  func firstDensePaintAfterPreparationIsWarm() throws {
    PreviewRenderer.prepareForPreviews()
    let corpus = try RepositorySourceCorpus.denseSwift(upTo: 100 << 10)
    let preview = TextPreview(
      text: corpus, isTruncated: false, language: LanguageCatalog.swift, secretLayout: nil)
    let renderer = HighlightedText()

    let started = PaintingBudgetTests.threadCPUTime()
    let drawn = renderer.attributedString(for: preview, budget: .standard)
    let elapsed = PaintingBudgetTests.milliseconds(PaintingBudgetTests.threadCPUTime() - started)
    print("first dense paint after preparation: \(Self.millisecondsText(elapsed)) ms")

    #expect(drawn.length == (corpus as NSString).length)
    #expect(Self.foregroundColourCount(in: drawn) > 1, "the paint was monospaced, not highlighted")
    #expect(
      elapsed <= PaintingBudgetTests.assertedDenseP95Budget,
      "the first dense paint took \(Self.millisecondsText(elapsed)) ms, past \(PaintingBudgetTests.denseP95Bound)"
    )
  }

  @Test(
    "A preview arriving while preparation runs paints the same text as one arriving after",
    .enabled(if: PreparationTests.grammarsAreVendored, PreparationTests.skipReason)
  )
  func previewDuringPreparationMatchesPreparedPreview() throws {
    let corpus = try RepositorySourceCorpus.denseSwift(upTo: 100 << 10)
    let preview = TextPreview(
      text: corpus, isTruncated: false, language: LanguageCatalog.swift, secretLayout: nil)
    let renderer = HighlightedText()
    let finished = DispatchSemaphore(value: 0)
    DispatchQueue.global(qos: .userInitiated).async {
      PreviewRenderer.prepareForPreviews()
      finished.signal()
    }

    let racingStarted = PaintingBudgetTests.threadCPUTime()
    let racing = renderer.attributedString(for: preview, budget: .standard)
    let racingElapsed = PaintingBudgetTests.milliseconds(
      PaintingBudgetTests.threadCPUTime() - racingStarted)
    finished.wait()
    let preparedStarted = PaintingBudgetTests.threadCPUTime()
    let prepared = renderer.attributedString(for: preview, budget: .standard)
    let preparedElapsed = PaintingBudgetTests.milliseconds(
      PaintingBudgetTests.threadCPUTime() - preparedStarted)
    print("dense paint racing preparation: \(Self.millisecondsText(racingElapsed)) ms")
    print("dense paint after preparation: \(Self.millisecondsText(preparedElapsed)) ms")

    #expect(Self.foregroundColourCount(in: racing) > 1, "the racing paint was monospaced")
    #expect(racing.isEqual(prepared), "the racing paint differs from the prepared one")
  }

  static func millisecondsText(_ milliseconds: Double) -> String {
    String(format: "%.1f", milliseconds)
  }

  /// How many distinct foreground colours the painted string carries: one means the text fell
  /// back to monospaced, more than one means the grammar's tokens coloured it.
  static func foregroundColourCount(in drawn: NSAttributedString) -> Int {
    var descriptions = Set<String>()
    drawn.enumerateAttribute(
      .foregroundColor, in: NSRange(location: 0, length: drawn.length)
    ) { value, _, _ in
      guard let colour = value as? NSColor else { return }
      descriptions.insert(colour.description)
    }
    return descriptions.count
  }

  nonisolated static let grammarsAreVendored = !GrammarLibrary.shared.vendoredNames.isEmpty
  nonisolated static let skipReason: Comment =
    "No grammars are vendored: run `swift run vendor-grammars`"
}
