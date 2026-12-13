---
name: markdown-preview
description: Turns a Markdown file into the blocks and runs a native preview paints, without a document runtime.
allowed-tools: Read, Grep
version: 1.2.0
tags:
  - markdown
  - quicklook
  - native
owner: platform
reviewed: 2026-12-13
---

# Markdown preview

A preview of a Markdown file shows the words the file carries, in the order it carries them.
Nothing in the file is executed, fetched, or composed as markup: the parser answers a tree of
blocks, and the renderer draws those blocks with AppKit.

## When to use it

- A person presses the space bar on a `.md` file in Finder.
- A README, an `AGENTS.md`, a `SKILL.md` or a changelog is opened in the host app's own window.
- A file arrives from somewhere untrusted and someone wants to read it before running anything.

## What it guarantees

| Guarantee | How it is kept | Where it is proved |
| --- | --- | --- |
| No script runs | the model has no raw-HTML case | `MarkdownSecurityTests` |
| No image is loaded | an image is drawn as its alt text and path | `MarkdownDocumentTests` |
| No link is opened | a link keeps its destination as text | `MarkdownDocumentTests` |
| A hostile file cannot crash the preview | the parser bounds its own nesting | `FuzzTests`, `spacebar-fuzz` |
| Light and dark both read well | colours come from the system, never a palette | `SemanticThemeTests` |

## The pipeline

1. Read at most 1 MiB of the file, finishing on a character boundary.
2. Split the front matter off the top, if the file has any, and read it as key and value pairs.
3. Parse the rest as CommonMark with the GitHub extensions a README actually uses.
4. Copy the tree into the product's own model: headings, paragraphs, list items, quotes, tables,
   code, rules, formulas.
5. Render the model into attributed text, and the shapes — a code band, a quote bar, a table's
   header rule — as separate decorations the text view draws behind the glyphs.

> **Nesting is bounded.**
> A list or a quote can nest as deep as a file likes. Past six levels the text keeps its bullet
> or its bar and stops indenting, so a file cannot push its own words off the right edge of the
> panel.

### A worked example

```swift
let document = MarkdownParser().parse(text)
let preview = MarkdownRenderer().render(document, availableWidth: 640)
textView.show(preview)
```

The same call serves every file type: what changes is the content the extension hands over, not
the code path that draws it.

## Limits a person can see

- A formula is typeset with MathTypesetter; when its fonts are unavailable the source is shown.
- A Mermaid block is labelled and shown as source: no native renderer is mature enough yet.
- Front matter is a table of keys and values, flattened to one line per key.
