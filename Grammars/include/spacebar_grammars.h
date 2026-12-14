/*
  The grammar registry's interface, and the only header the Swift side sees.

  A grammar's sources are not in this repository: the thirty-nine generated parsers are
  343 MB of table code together, which no review can read. `swift run vendor-grammars`
  fetches the commits that `grammars.json` pins, unpacks them into `vendor/`, and writes the
  registry that answers this header's four calls. Without `vendor/` the registry is empty and
  every language falls back to monospaced text, so a fresh clone still builds and tests.

  `TSLanguage` is declared here rather than imported: this header is the seam between the
  project's C and the tree-sitter runtime, and neither side needs to know the other's
  headers to compile.
*/

#ifndef SPACEBAR_GRAMMARS_H
#define SPACEBAR_GRAMMARS_H

#include <stddef.h>

typedef struct TSLanguage TSLanguage;

/* The grammar registered under `name`, or NULL when it is not vendored. Names are the
   `name` fields of `grammars.json`: "rust", "c-sharp", "tsx". */
const TSLanguage *spacebar_grammar(const char *name);

/* Every vendored grammar's name, in manifest order, with `count` set to how many there
   are. A test walks this to prove each one parses its own sample. */
const char *const *spacebar_grammar_names(size_t *count);

/* The highlight query for `name`: the grammar's own `queries/` file, with the grammars it
   inherits already merged in. Compiled into the binary rather than read from a file at
   preview time, because a preview must not depend on a resource bundle the host could fail
   to carry. NULL when the grammar is not vendored. */
const char *spacebar_highlight_query(const char *name);

/* The injection query for `name`: which ranges of a document are written in another language,
   and which. The project's own, from `Grammars/queries/injections/`. NULL when the grammar
   has none or is not vendored. */
const char *spacebar_injection_query(const char *name);

#endif
