import Foundation
import PreviewCore
import SyntaxHighlighting

extension PreviewRenderer {
  /// Compiles and caches the highlight queries a preview may ask for, and primes the text
  /// machinery a first paint otherwise pays for.
  ///
  /// Compiling the tree-sitter queries is the one-off cost of a fresh process: the Swift query
  /// alone takes around eighty milliseconds, and all the grammars together most of a second.
  /// The Quick Look extension runs this when it loads, so a preview that arrives afterwards
  /// finds the queries compiled instead of paying for them in its first paint.
  ///
  /// The Swift query and a tiny Swift paint are warmed first, because Swift is the language
  /// this repository's source and budget are measured on; the rest of the grammars follow.
  ///
  /// The grammars compile on the calling thread, so preparation can run off the main thread;
  /// the warm paint touches AppKit's font and attributed-text machinery, which previews only
  /// ever use on the main thread, and is run there whatever thread calls this.
  public static func prepareForPreviews() {
    let library = GrammarLibrary.shared
    let swiftGrammar = LanguageCatalog.swift.grammar
    if let swiftGrammar, library.hasGrammar(named: swiftGrammar) {
      library.prepare(names: [swiftGrammar])
    }
    warmTextRenderingOnMainThread()
    let remaining = library.vendoredNames.filter { $0 != swiftGrammar }.sorted()
    library.prepare(names: remaining)
  }

  /// The first real preview pays for AppKit's attribute machinery and the parser's own
  /// one-time setup unless something has painted first; a tiny Swift string does that once, on
  /// the thread the previews paint on.
  private static func warmTextRenderingOnMainThread() {
    if Thread.isMainThread {
      MainActor.assumeIsolated { warmTextRendering() }
    } else {
      Task { @MainActor in warmTextRendering() }
    }
  }

  @MainActor
  private static func warmTextRendering() {
    _ = HighlightedText().attributedString(
      for: TextPreview(
        text: "let answer = 42\n", isTruncated: false, language: LanguageCatalog.swift,
        secretLayout: nil),
      budget: .standard)
  }
}
