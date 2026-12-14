; Arcasiles Spacebar's HTML injections: the code inside a page's `<script>` and `<style>`.
;
; The project owns these rather than vendoring the grammars' own: the Vue and Svelte upstream
; queries lean on Neovim predicates (`lua-match?`, `gsub!`, `offset!`) that this runtime does
; not evaluate, and an unevaluated predicate lets a pattern match everything — every attribute
; value would be painted as JavaScript. Every pattern here uses only `#set!`.
;
; HTML, Razor and Astro share this grammar, so these are their injections too.

((script_element
  (raw_text) @injection.content)
  (#set! injection.language "javascript"))

((style_element
  (raw_text) @injection.content)
  (#set! injection.language "css"))
