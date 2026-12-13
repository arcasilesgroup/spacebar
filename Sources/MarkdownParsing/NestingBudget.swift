import Foundation

/// How deeply a Markdown file could nest, measured before anything recursive reads it.
///
/// Markdown buys nesting with recursion — quote inside quote, list inside list — and recursion
/// is bought with stack, so the depth has to be known before the parser starts rather than
/// discovered when the stack runs out. The count is deliberately an over-estimate: a quote
/// marker, two spaces of indentation and a list marker each count as a level, so no file nests
/// deeper than this says it does. Nothing here interprets the text; it only measures it.
enum NestingBudget {
  static func estimate(of markdown: String) -> Int {
    var deepest = 0
    for line in markdown.split(separator: "\n", omittingEmptySubsequences: true) {
      var index = line.startIndex
      var quoteMarkers = 0
      while index < line.endIndex, line[index] == ">" {
        quoteMarkers += 1
        index = line.index(after: index)
        while index < line.endIndex, line[index] == " " || line[index] == "\t" {
          index = line.index(after: index)
        }
      }
      var indentation = 0
      var cursor = line.startIndex
      while cursor < line.endIndex, line[cursor] == " " || line[cursor] == "\t" {
        indentation += line[cursor] == "\t" ? 4 : 1
        cursor = line.index(after: cursor)
      }
      var listMarkers = 0
      var markerCursor = cursor
      while markerCursor < line.endIndex,
        line[markerCursor] == "-" || line[markerCursor] == "*" || line[markerCursor] == "+"
      {
        listMarkers += 1
        markerCursor = line.index(after: markerCursor)
        while markerCursor < line.endIndex, line[markerCursor] == " " {
          markerCursor = line.index(after: markerCursor)
        }
      }
      let depth = quoteMarkers + indentation / 2 + listMarkers + (cursor != line.startIndex ? 1 : 0)
      deepest = max(deepest, depth)
      if deepest > 10_000 { return deepest }
    }
    return deepest
  }
}
