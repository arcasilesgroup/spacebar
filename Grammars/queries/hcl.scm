; Arcasiles Spacebar's own HCL and Terraform highlight query.
;
; The tree-sitter-hcl grammar ships no `queries/` folder, so the project owns this one. It
; uses the same capture names every other grammar uses, which `SourceHighlighter` maps to
; the theme's token kinds; nothing here names a colour.
;
; Deliberately flat: a pattern that walks into a block's children assumes an internal shape
; the grammar can change, and a query that stops compiling costs the whole language its
; colour. Each node type below is captured on its own.

(comment) @comment

(numeric_lit) @number
(bool_lit) @constant.builtin
(null_lit) @constant.builtin

(string_lit) @string
(quoted_template_start) @string
(quoted_template_end) @string
(template_literal) @string
(heredoc_identifier) @string
(heredoc_start) @string
(heredoc_template) @string

(block_start) @punctuation.bracket
(block_end) @punctuation.bracket
(tuple_start) @punctuation.bracket
(tuple_end) @punctuation.bracket
(object_start) @punctuation.bracket
(object_end) @punctuation.bracket
(ellipsis) @punctuation.special

(template_interpolation_start) @punctuation.special
(template_interpolation_end) @punctuation.special
(template_directive_start) @keyword
(template_directive_end) @keyword

; The keywords and operators themselves, never the expressions that hold them: a capture on a
; container paints every uncaptured character inside it, a `.` or a bound name included.
[
  "for"
  "endfor"
  "in"
  "if"
  "else"
  "endif"
] @keyword

[
  "!"
  "!="
  "%"
  "&&"
  "*"
  "+"
  "-"
  "/"
  "<"
  "<="
  "=="
  ">"
  ">="
  "||"
  "?"
  ":"
  "=>"
] @operator
; The key of an attribute is a bare identifier; the key of an object element is wrapped in the
; expression the grammar calls a variable reference. Capturing the key rather than the whole
; element is what keeps the `=` and the whitespace around it punctuation, and what stops the
; `(variable_expr (identifier) @variable)` capture below from painting an object key as a
; variable — on the same characters the more specific role is the one that survives.
(attribute
  (identifier) @property)
; A block's own identifier is its type — `terraform`, `resource`, `variable` — and its labels
; are the strings beside it, already captured above.
(block
  (identifier) @type)
(object_elem
  key: (expression
    (variable_expr
      (identifier) @property)))

(variable_expr (identifier) @variable)
(function_call (identifier) @function.call)
(get_attr (identifier) @property)
