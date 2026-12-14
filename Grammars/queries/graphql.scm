; Arcasiles Spacebar's own GraphQL highlight query.
;
; The joowani grammar — the one still generated in the format the runtime compiles — ships
; no `queries/` folder, so the project owns this one. It uses the same capture names every
; other grammar uses, which `SourceHighlighter` maps to the theme's token kinds; nothing here
; names a colour.
;
; Deliberately flat: a pattern that walks into a definition's children assumes an internal
; shape the grammar can change, and a query that stops compiling costs the whole language
; its colour.

(comment) @comment
(description) @comment

(string_value) @string
(int_value) @number
(float_value) @number
(boolean_value) @constant.builtin
(null_value) @constant.builtin
(enum_value) @constant

(name) @variable
(fragment_name) @variable
(variable) @variable

(named_type (name) @type)
(type_condition (named_type (name) @type))
(scalar_type_definition (name) @type)
(object_type_definition (name) @type)
(interface_type_definition (name) @type)
(union_type_definition (name) @type)
(enum_type_definition (name) @type)
(input_object_type_definition (name) @type)

(field (name) @property)
(object_field (name) @property)
(field_definition (name) @function)
(input_value_definition (name) @property)
(argument (name) @property)

(directive (name) @attribute)
(operation_type) @keyword

; The keywords themselves, which the grammar keeps as anonymous tokens: every literal below is
; one the grammar defines, because a literal it does not know stops the query compiling.
[
  "query"
  "mutation"
  "subscription"
  "fragment"
  "on"
  "type"
  "interface"
  "union"
  "enum"
  "input"
  "scalar"
  "schema"
  "extend"
  "implements"
  "directive"
  "repeatable"
] @keyword
(non_null_type) @punctuation
(list_type) @punctuation
