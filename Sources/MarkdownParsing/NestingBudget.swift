import cmark_gfm
import cmark_gfm_extensions

/// How deeply a Markdown file nests, measured before anything recursive reads it.
///
/// Markdown buys nesting with recursion — quote inside quote, list inside list, emphasis inside
/// emphasis — and recursion is bought with stack, so the depth has to be known before the tree
/// is converted rather than discovered when the stack runs out. Guessing the depth from the
/// text cannot be both safe and fair: a quote can hide behind indentation, a list behind a
/// number, emphasis across lines. So the file is parsed once by cmark itself, whose parser and
/// iterator use no recursion, and the tree it builds is measured: the depth counted is the depth
/// every recursive reader after it will meet. Nothing here interprets the text.
enum NestingBudget {
  /// Whether no node of the file's tree sits under more than `limit` containers, the document
  /// itself not counted.
  static func allows(_ markdown: String, limit: Int) -> Bool {
    cmark_gfm_core_extensions_ensure_registered()
    guard let parser = cmark_parser_new(CMARK_OPT_DEFAULT) else { return false }
    defer { cmark_parser_free(parser) }
    // The extensions swift-markdown attaches, so the tree measured is the tree it converts.
    for name in ["table", "strikethrough", "tasklist"] {
      cmark_parser_attach_syntax_extension(parser, cmark_find_syntax_extension(name))
    }
    cmark_parser_feed(parser, markdown, markdown.utf8.count)
    guard let document = cmark_parser_finish(parser) else { return false }
    defer { cmark_node_free(document) }
    guard let iterator = cmark_iter_new(document) else { return false }
    defer { cmark_iter_free(iterator) }

    while cmark_iter_next(iterator) != CMARK_EVENT_DONE {
      // A node is measured by walking up to the document, at most `limit` steps: the walk
      // stops as soon as the answer is known, so a deep file costs no more than a wide one.
      var containers = 0
      var ancestor = cmark_node_parent(cmark_iter_get_node(iterator))
      while let parent = ancestor, parent != document {
        containers += 1
        if containers > limit { return false }
        ancestor = cmark_node_parent(parent)
      }
    }
    return true
  }
}
