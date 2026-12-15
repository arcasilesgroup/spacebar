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
    "Concurrent previews and preparation share one compiled grammar",
    .enabled(if: VendoredGrammars.isAvailable, VendoredGrammars.skipReason)
  )
  func concurrentRequestsShareOneCompile() {
    let library = GrammarLibrary(grammarNames: ["swift"])
    let results = Mutex<[CompiledGrammar?]>(Array(repeating: nil, count: 8))
    DispatchQueue.concurrentPerform(iterations: 9) { index in
      if index == 0 {
        library.prepare(names: ["swift"])
      } else {
        let grammar = library.grammar(named: "swift")
        results.withLock { $0[index - 1] = grammar }
      }
    }
    let grammars = results.withLock { $0 }
    #expect(grammars.count == 8)
    guard let reference = grammars.first ?? nil else {
      Issue.record("no concurrent caller received a grammar")
      return
    }
    #expect(grammars.allSatisfy { $0 === reference })
    #expect(library.isPrepared(named: "swift"))
  }
}
