; Arcasiles Spacebar's Svelte injections: the code inside a component's `<script>` and
; `<style>`. See `html.scm` for why the project owns these.
;
; A script is coloured as TypeScript whether or not it says `lang="ts"`: TypeScript's grammar
; reads JavaScript too, and a query cannot ask for "an element with no `lang` attribute". A
; style is coloured as SCSS for the same reason: SCSS is a superset of CSS.

((script_element
  (raw_text) @injection.content)
  (#set! injection.language "typescript"))

((style_element
  (raw_text) @injection.content)
  (#set! injection.language "scss"))
