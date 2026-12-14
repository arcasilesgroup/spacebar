/*
  The empty grammar registry: what a clone builds before `swift run vendor-grammars` has
  fetched anything, and what it still builds afterwards.

  Both halves are always compiled. When the grammars have been vendored, the generated sources
  in `Grammars/vendor/` define these functions strongly, and a weak
  definition loses to a strong one at link time — so the binary carries one of each and the
  build does not care which order the fetch and the build happened in. Making the fallback
  conditional on a header being findable was the first attempt, and it broke the ordinary path
  of cloning, building, then fetching: the second build reused a compile that had not seen the
  header and the binary ended up with two of every symbol.

  An empty registry is not a broken preview: `SourceHighlighter` sees no grammar for a language
  and paints its text monospaced, which is what Quick Look does with code before an extension
  claims it.
*/

#include "spacebar_grammars.h"

__attribute__((weak)) const TSLanguage *spacebar_grammar(const char *name) {
  (void)name;
  return NULL;
}

__attribute__((weak)) const char *const *spacebar_grammar_names(size_t *count) {
  *count = 0;
  return NULL;
}

__attribute__((weak)) const char *spacebar_highlight_query(const char *name) {
  (void)name;
  return NULL;
}

__attribute__((weak)) const char *spacebar_injection_query(const char *name) {
  (void)name;
  return NULL;
}
