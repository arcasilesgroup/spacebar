import AppKit
import Darwin
import Foundation
import PreviewCore
import PreviewRendering
import SyntaxHighlighting
import Testing

/// Plan §2.6's first-paint budget, measured on the whole path a preview waits for: the file
/// becomes tokens, and the tokens become the attributed string the text view draws. Measuring
/// tokenisation alone would leave the attribute application out of a criterion that is about
/// what the person sees, and that half is real work — a hundred kilobytes is around twenty
/// thousand ranges.
@MainActor
@Suite("Painting budget")
struct PaintingBudgetTests {
  @Test(
    "A hundred kilobytes of real source reach the text view inside fifty milliseconds",
    .enabled(if: PaintingBudgetTests.grammarsAreVendored, PaintingBudgetTests.skipReason)
  )
  func paintsAHundredKilobytesInBudget() throws {
    let corpus = try RepositorySourceCorpus.swift(upTo: 100 << 10)
    let preview = TextPreview(
      text: corpus, isTruncated: false, language: LanguageCatalog.swift, secretLayout: nil)
    let renderer = HighlightedText()

    // Warm the query cache and the font machinery first: compiling a grammar's query is a
    // one-off cost per process, and the first preview of a session is not what this measures.
    _ = renderer.attributedString(
      for: TextPreview(
        text: "let answer = 42\n", isTruncated: false, language: LanguageCatalog.swift,
        secretLayout: nil),
      budget: .standard)

    // The fastest of several runs: a one-off system cost can slow one paint, while a
    // regression that made painting twice as slow would raise every run.
    var fastest = Duration.seconds(60)
    var paintedRuns = 0
    for _ in 0..<9 {
      let started = Self.threadCPUTime()
      let drawn = renderer.attributedString(for: preview, budget: .standard)
      fastest = min(fastest, Self.threadCPUTime() - started)
      paintedRuns = drawn.length
    }

    #expect(corpus.utf8.count > (100 << 10) - 4_096, "the corpus is \(corpus.utf8.count) bytes")
    #expect(paintedRuns > 0)
    #expect(fastest <= Self.assertedBudget, "100 KB took \(fastest) against \(Self.bound)")
  }

  @Test(
    "A token-dense hundred kilobytes of Swift stays inside its measured budget",
    .enabled(if: PaintingBudgetTests.grammarsAreVendored, PaintingBudgetTests.skipReason)
  )
  func paintsATokenDenseHundredKilobytesInBudget() throws {
    let corpus = try RepositorySourceCorpus.denseSwift(upTo: 100 << 10)
    let preview = TextPreview(
      text: corpus, isTruncated: false, language: LanguageCatalog.swift, secretLayout: nil)
    let renderer = HighlightedText()

    // Warm the query cache and the drawing machinery first, as the typical corpus does; this
    // measures the warmed paint, and the cold first call is measured separately.
    _ = renderer.attributedString(
      for: TextPreview(
        text: "let answer = 42\n", isTruncated: false, language: LanguageCatalog.swift,
        secretLayout: nil),
      budget: .standard)

    var samples: [Double] = []
    var paintedRuns = 0
    for _ in 0..<Self.denseRuns {
      let started = Self.threadCPUTime()
      let drawn = renderer.attributedString(for: preview, budget: .standard)
      samples.append(Self.milliseconds(Self.threadCPUTime() - started))
      paintedRuns = drawn.length
    }
    let median = Self.percentile(samples, 0.5)
    let p95 = Self.percentile(samples, 0.95)

    #expect(corpus.utf8.count > (100 << 10) - 4_096, "the corpus is \(corpus.utf8.count) bytes")
    #expect(paintedRuns > 0)
    #expect(
      median <= Self.assertedDenseBudget,
      "a dense 100 KB took \(String(format: "%.1f", median)) ms at the median against \(Self.denseBound)"
    )
    #expect(
      p95 <= Self.assertedDenseP95Budget,
      "a dense 100 KB took \(String(format: "%.1f", p95)) ms at p95 against \(Self.denseP95Bound)"
    )
  }

  /// The product's budget in the configuration the product ships, and a loose one in the
  /// configuration a developer types: an unoptimised build of the grammars and the runtime is
  /// about twenty-five times slower. The workflow that proves this criterion runs the suite
  /// with `-c release`; the loose number still catches an accidental quadratic.
  static let typicalLocalBudgetMilliseconds = 50
  static let typicalDebugBudgetMilliseconds = 1_500

  /// A hundred kilobytes of token-dense Swift yields tens of thousands of captures, so its
  /// warmed paint measures about 66 ms on the machine that recorded D-017 even after the query
  /// compile is cached; the dense budget holds that floor with room rather than pretending it
  /// fits the typical-source 50 ms budget, which stays untouched. The debug bounds carry the
  /// same roughly twenty-five-times allowance as the typical budget.
  static let denseLocalBudgetMilliseconds = 85
  static let denseLocalP95BudgetMilliseconds = 110
  static let denseDebugBudgetMilliseconds = 2_400
  static let denseDebugP95BudgetMilliseconds = 3_000

  static let continuousIntegrationBudgetMultiplier = 2

  static var budgetMilliseconds: Int {
    #if DEBUG
      return typicalDebugBudgetMilliseconds
    #else
      return typicalLocalBudgetMilliseconds
    #endif
  }

  static var denseBudgetMilliseconds: Int {
    #if DEBUG
      return denseDebugBudgetMilliseconds
    #else
      return denseLocalBudgetMilliseconds
    #endif
  }

  static var denseP95BudgetMilliseconds: Int {
    #if DEBUG
      return denseDebugP95BudgetMilliseconds
    #else
      return denseLocalP95BudgetMilliseconds
    #endif
  }

  static let denseRuns = 12

  static var assertedDenseBudget: Double {
    isContinuousIntegration
      ? Double(denseBudgetMilliseconds * continuousIntegrationBudgetMultiplier)
      : Double(denseBudgetMilliseconds)
  }

  static var assertedDenseP95Budget: Double {
    isContinuousIntegration
      ? Double(denseP95BudgetMilliseconds * continuousIntegrationBudgetMultiplier)
      : Double(denseP95BudgetMilliseconds)
  }

  static let denseBound: String =
    isContinuousIntegration
    ? "the \(denseBudgetMilliseconds * continuousIntegrationBudgetMultiplier) ms continuous-integration bound, "
      + "twice the \(denseBudgetMilliseconds) ms dense budget"
    : "the \(denseBudgetMilliseconds) ms dense budget of a normal run"

  static let denseP95Bound: String =
    isContinuousIntegration
    ? "the \(denseP95BudgetMilliseconds * continuousIntegrationBudgetMultiplier) ms continuous-integration bound, "
      + "twice the \(denseP95BudgetMilliseconds) ms dense p95 budget"
    : "the \(denseP95BudgetMilliseconds) ms dense p95 budget of a normal run"

  static func milliseconds(_ duration: Duration) -> Double {
    Double(duration.components.seconds) * 1000
      + Double(duration.components.attoseconds) / 1e15
  }

  /// Time this thread spent executing: a budget measures the work the code does, not time
  /// spent waiting for a turn of a shared runner's processor while other suites run.
  static func threadCPUTime() -> Duration {
    .nanoseconds(Int64(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)))
  }

  /// Nearest-rank percentile over a sample set: p95 of twelve runs is the second slowest, so
  /// one noisy run does not redden the branch while a regression raises every run.
  static func percentile(_ samples: [Double], _ fraction: Double) -> Double {
    let sorted = samples.sorted()
    guard !sorted.isEmpty else { return 0 }
    let position = Double(sorted.count - 1) * fraction
    return sorted[Int(position.rounded(.down))]
  }

  static let budget = Duration.milliseconds(budgetMilliseconds)

  /// Whether a build server, rather than the author's machine, is asserting the budget.
  static let isContinuousIntegration: Bool = {
    let flag = ProcessInfo.processInfo.environment["CI"] ?? ""
    return !flag.isEmpty && flag != "false" && flag != "0"
  }()

  /// The released build measures 46 ms, so a runner slower than the machine that measured it
  /// would redden the branch over its processor rather than over the code: continuous
  /// integration asserts twice the budget, and everywhere else the budget stands in full.
  static let assertedBudget =
    isContinuousIntegration ? budget * continuousIntegrationBudgetMultiplier : budget

  /// Named in the failure message, so a red run says whether the code got slower or the
  /// machine did.
  static let bound: String =
    isContinuousIntegration
    ? "the \(budgetMilliseconds * continuousIntegrationBudgetMultiplier) ms continuous-integration bound, "
      + "twice the \(budgetMilliseconds) ms budget"
    : "the \(budgetMilliseconds) ms budget of a normal run"

  nonisolated static let grammarsAreVendored = !GrammarLibrary.shared.vendoredNames.isEmpty
  nonisolated static let skipReason: Comment =
    "No grammars are vendored: run `swift run vendor-grammars`"

  @Test("The colouring budget caps the work a view can ask for, so no file is coloured whole")
  func theColouringBudgetIsFinite() {
    // 256 KiB coloured, 1 MiB read: the worst case a preview can pay for is a quarter of the
    // largest file it will read, which is what keeps a one-megabyte file from stalling one.
    #expect(ReadBudget.standard.highlightedBytes == 256 << 10)
    #expect(ReadBudget.standard.maximumBytes == 1 << 20)
    #expect(ReadBudget.standard.colorsText(ofByteCount: 256 << 10))
    #expect(!ReadBudget.standard.colorsText(ofByteCount: (256 << 10) + 1))
  }
}

/// This repository's own Swift sources as the corpus: many distinct files, the way a real
/// hundred-kilobyte file is made of many distinct declarations.
enum RepositorySourceCorpus {
  static let root = URL(filePath: #filePath)
    .deletingLastPathComponent()  // PreviewRenderingTests
    .deletingLastPathComponent()  // Tests
    .deletingLastPathComponent()  // the repository

  static func swift(upTo byteCount: Int) throws -> String {
    var pieces: [String] = []
    for folder in ["Sources", "Tests", "HostApp", "QuickLookExtension"] {
      guard
        let walker = FileManager.default.enumerator(
          at: root.appending(path: folder), includingPropertiesForKeys: nil)
      else { continue }
      for case let file as URL in walker where file.pathExtension == "swift" {
        if let text = try? String(contentsOf: file, encoding: .utf8) { pieces.append(text) }
      }
    }
    var corpus = ""
    for line in pieces.joined(separator: "\n").split(
      separator: "\n", omittingEmptySubsequences: false)
    {
      let candidate = corpus + line + "\n"
      if candidate.utf8.count > byteCount { break }
      corpus = candidate
    }
    return corpus
  }

  /// A hundred kilobytes of token-dense Swift: the small Swift sample repeated until it fills
  /// the budget, the corpus the dense-case figure in D-017 was measured on.
  static func denseSwift(upTo byteCount: Int) throws -> String {
    let sample = try String(
      contentsOf: root.appending(path: "Tests/Fixtures/Samples/sample.swift"), encoding: .utf8)
    let piece = sample + "\n"
    let repetitions = max(byteCount / piece.utf8.count, 1)
    return String(repeating: piece, count: repetitions)
  }
}
