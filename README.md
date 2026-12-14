# Arcasiles Spacebar

Native Quick Look previews for code and Markdown on macOS. The preview is drawn with AppKit
and TextKit, not with a web view: a previewed file cannot run a script, load a remote image or
call a server, because nothing in the extension speaks HTML or the network.

This repository is at **F3 of the build plan: native Markdown**. Pressing the space bar on a
`.md` file now gets that file rendered — headings, lists, task lists, pipe tables, quotes, code
blocks, YAML front matter as a table, Mermaid as a labelled block, and formulas — by AppKit
drawing text, with no document runtime in between. Every preview ends with the Arcasiles
signature — the logo and the brand's amber line, in the room it reserves after the last line.
Code files are still monospaced text: syntax highlighting and the file types beyond Markdown
arrive in F2, the onboarding UI and the setting that hides the signature in F4.

## Requirements

- macOS 15 or later (the deployment target).
- Xcode 26 or later to build the app and the extension: SwiftPM can build the modules but not a
  bundle.
- XcodeGen 2.49.1 to generate the Xcode project from `project.yml`.

## Build and test

The modules are a Swift package, so they need nothing but the toolchain:

```sh
swift build
swift test
```

Swift Testing ships inside Xcode's toolchain and not inside the Command Line Tools, so on a
machine whose `xcode-select -p` is `/Library/Developer/CommandLineTools`, `swift test` cannot
find the `Testing` module. Point that command at Xcode instead of switching the whole machine:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
```

The linters, run as CI runs them. Lint before building, or delete `.build` first: swift format
lints `.build` too, and that folder is the toolchain's code, not the project's.

```sh
swift format lint --strict --recursive .
swiftlint --strict
```

The app and the extension are bundles, so they come from a project generated out of
`project.yml`. The `.xcodeproj` is never committed.

```sh
xcodegen generate
xcodebuild -project Spacebar.xcodeproj -scheme HostApp -destination 'platform=macOS' build
```

That scheme builds the host app and the extension it embeds, so one command proves both.

## How the code is arranged

A target can only import what it declares, so the dependency graph is the architecture rule and
the compiler is most of its enforcement.

```
PreviewCore            the pure domain: how much of a file may be read, and how much coloured
  ↑        ↑
SyntaxHighlighting    MarkdownParsing     adapters: text and Markdown become tokens and blocks
  ↑        ↑
PreviewRendering       the only module that knows AppKit: tokens and blocks become text
  ↑
QuickLookExtension     HostApp            two thin entry points, declared in project.yml
```

| Module | Holds today | May import |
| --- | --- | --- |
| `PreviewCore` | `ReadBudget`, the 1 MiB and 256 KiB limits | Foundation |
| `SyntaxHighlighting` | `TokenKind`, `Token`, and the rule that spans never overlap | Foundation, PreviewCore |
| `MarkdownParsing` | `MarkdownParser`, `MarkdownBlock`, `MarkdownInline`, front matter, which files are Markdown | Foundation, Markdown, cmark_gfm, cmark_gfm_extensions, PreviewCore, UniformTypeIdentifiers |
| `PreviewRendering` | `PreviewRenderer`, `MarkdownRenderer`, `TableLayout`, `PreviewTextView`, `PreviewDocumentView`, `SemanticTheme`, the signature (`PreviewSignature`, `SealArtwork`, `PreviewSealView`) | AppKit, Foundation, MarkdownParsing, PreviewCore, SwiftMath, SyntaxHighlighting |
| `MarkdownFuzzing` | random documents, and the invariants every one of them must keep | Foundation, MarkdownParsing, PreviewCore, PreviewRendering |
| `QuickLookExtension`, `HostApp` | the entry points, in `project.yml` | PreviewRendering, PreviewCore, AppKit, QuickLookUI, SwiftUI |

`Tests/ProjectRulesTests` reads the modules under `Sources/` and fails on any import the table
does not allow them, or on a folder under `Sources/` the rule does not list. The entry points are
not scanned.

## How a Markdown file becomes a preview

1. The extension reads at most 1 MiB of the file and keeps the text.
2. `MarkdownFileType` decides whether it is Markdown, from the system's type database first and
   the file extension second.
3. `MarkdownParser` splits off YAML front matter, then reads the rest as CommonMark with the
   GitHub extensions a README uses, into this product's own blocks and runs.
4. `PreviewRenderer` turns blocks into attributed text and into decorations: a code block's band,
   a quote's bar, a table's header rule, a thematic break's line, the band behind front matter.
5. `PreviewTextView` draws the shapes behind the glyphs, so nothing added by the preview can be
   selected or copied and nothing in the file can ask for anything.

Three limits are visible on purpose, and each is a decision in [DECISIONS.md](DECISIONS.md):
tables are tab stops rather than a grid of views (D-006), a formula is typeset into an image and
falls back to its source (D-007), and a file nested past 64 levels is shown as the text it is
rather than being parsed (D-008).

## Fuzzing and snapshots

Two commands a change to the parser or the renderer is expected to run.

```sh
# Ten minutes of random Markdown, the pass criterion of F3. Names its seed on failure.
swift run -c release spacebar-fuzz --minutes 10

# Render the corpus again after reviewing the diff a change produced.
SPACEBAR_UPDATE_SNAPSHOTS=1 swift test --filter CorpusSnapshotTests
```

`Tests/Fixtures/markdown/` holds thirty real files and `FIXTURES.md` names each one's licence;
the files written for this repository live in `extras/`, are snapshotted too, and are not among
the thirty.
The suite also runs 600 random documents on every `swift test`, so a regression does not wait for
the nightly workflow (`.github/workflows/fuzz.yml`).

## What the tests guarantee

The product's security promises are tests in this repository, not paragraphs in a document,
because a promise nobody runs is a promise that drifts.

- The extension is entitled to `com.apple.security.app-sandbox` and to nothing else. Any other
  key fails `ExtensionEntitlementsTests`.
- The extension links no web engine and no `Network.framework`; `app.yml` reads the built binary
  with `otool -L` and fails the job on either.
- Nothing in a file is interpreted: the block model has no HTML case, HTML arrives as its own
  characters, an image is never loaded and a link is never opened. `MarkdownSecurityTests` pins
  it over hostile documents.
- No random document can take the preview down: `FuzzCheck` runs in the suite and for ten
  minutes nightly.
- `PreviewCore` imports no UI framework, and only `PreviewRendering` imports AppKit.
- Every token kind has a colour of its own, and prose and code are not shown verbatim by the
  same rule.
- Thirty real Markdown files render exactly the way they were recorded, in text a diff shows.

## Continuous integration

Three GitHub Actions workflows:

- `ai-eng-check.yml`, generated by `ai-eng init`: the ai-engineering gate. `swift build`,
  `swift test` and both linters on `macos-26`, plus the security scans on Linux.
- `app.yml`, this project's own: `xcodegen generate`, an `xcodebuild` of the app scheme, a
  second build of a copy of the tree without `Brand/`, and four checks on what the built
  extension carries — its content types, the fonts it typesets with, the signature's artwork,
  and the frameworks it must not link. It disappears when the Swift stack pack in
  ai-engineering builds a tree that has both a `Package.swift` and a `project.yml`.
- `fuzz.yml`, nightly: ten minutes of random Markdown through the parser and the renderer.

## Dependencies

Three, all pinned in `Package.swift`:

- [`swift-markdown`](https://github.com/swiftlang/swift-markdown) (Apache-2.0) — CommonMark and
  the GitHub extensions into a tree. It never produces HTML for us.
- [`swift-cmark`](https://github.com/swiftlang/swift-cmark) (BSD-2-Clause) — the C parser
  swift-markdown is built on, used directly to measure how deeply a file nests without
  recursion, before swift-markdown converts it recursively (D-008).
- [`SwiftMath`](https://github.com/mgriebling/SwiftMath) (MIT) — LaTeX typeset with Core Text.

## Licence

Apache-2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).

"Arcasiles" and "Arcasiles Spacebar" are trademarks of Arcasiles Group, and the Apache License
grants no right to them. A fork carries its own name. `Brand/` holds the signature's artwork, and
it is not Apache-2.0: it belongs to the Arcasiles Brand Kit, under its own licence in
[`Brand/LICENSE`](Brand/LICENSE), which is why `NOTICE` excludes it and
[`TRADEMARKS.md`](TRADEMARKS.md) explains what a fork does with it. Remove the folder and the
product builds without a signature.
