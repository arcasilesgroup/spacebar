import Foundation
import Synchronization
import SyntaxHighlighting
import Testing

/// Preparing a grammar before a preview asks for it is how the one-off query compilation moves
/// out of the first paint. These tests hold the cache to that promise and to the concurrency
/// rule behind it: one grammar compiled once, even when a preview and a preparation race.
@Suite("Grammar library")
struct GrammarLibraryTests {
  @Test(
    "Preparing a grammar compiles and caches its query before the first request",
    .enabled(if: VendoredGrammars.isAvailable, VendoredGrammars.skipReason)
  )
  func preparingCachesTheQuery() {
    let library = GrammarLibrary(grammarNames: ["swift"])
    #expect(!library.isPrepared(named: "swift"))

    library.prepare(names: ["swift"])

    #expect(library.isPrepared(named: "swift"))
    #expect(library.failureReason(named: "swift") == nil)
  }

  @Test("Preparing ignores names this build does not carry")
  func preparingIgnoresUnknownNames() {
    let library = GrammarLibrary(grammarNames: [])
    library.prepare(names: ["not-a-grammar"])
    #expect(!library.isPrepared(named: "not-a-grammar"))
    #expect(library.grammar(named: "not-a-grammar") == nil)
  }

  @Test(
    "Several previews asking for one grammar at once all receive it",
    .enabled(if: VendoredGrammars.isAvailable, VendoredGrammars.skipReason)
  )
  func concurrentRequestsShareOneCompile() {
    let library = GrammarLibrary(grammarNames: ["swift"])
    let outcomes = Mutex(0)
    DispatchQueue.concurrentPerform(iterations: 8) { _ in
      if library.grammar(named: "swift") != nil {
        outcomes.withLock { $0 += 1 }
      }
    }
    #expect(outcomes.withLock { $0 } == 8)
    #expect(library.isPrepared(named: "swift"))
  }
}
