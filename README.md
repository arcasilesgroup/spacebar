# Arcasiles Spacebar

Native Quick Look previews for code and Markdown on macOS. The preview is drawn with AppKit
and TextKit, not with a web view: a previewed file cannot run a script, load a remote image or
call a server, because nothing in the extension speaks HTML or the network.

This repository is at **F5 of the build plan: the release without Apple Developer
enrollment**. Pressing the space bar on a code or configuration file previews it with its
syntax coloured; pressing it on a `.md` file renders that file — headings, lists, task lists,
pipe tables, quotes, code blocks, YAML front matter as a table, Mermaid as a labelled block,
and formulas — by AppKit drawing text, with no document runtime in between. By default every
preview keeps the Arcasiles signature — the logo and the brand's amber line — at the bottom of
the panel, in its own band below the text: the seal stays in view, whether the file ends near
the top or a long one scrolls, whenever the panel has room for the 99-point band plus 120
points of text (a shorter panel hides it and gives the text the whole canvas), and no line ever
sits under it; the host app's preference turns it off and gives the band back to the text.

The host app shows whether the Quick Look extension is active, switched off or covered by another
previewer (such as QLMarkdown), with the one step that fixes it and a button to the relevant
System Settings pane. It carries the “Show the Arcasiles signature” preference in its own
preference domain, which the extension reads under a read-only sandbox exception, and opens `.ts`,
`.mts` and large files in its own window — files Quick Look will never hand to a preview
extension — reachable from Finder, the command line and a macOS Services entry with an assignable
keyboard shortcut. The app is needed once to register the extension, and after that for
onboarding, preferences and those own-window files: closing its last window quits it instead of
leaving it in the Dock, and the Quick Look extension keeps previewing while the app is closed.
The Services entry launches the app when the service is invoked. The app builds as `Spacebar.app`
and shows itself as **Arcasiles Spacebar**, with its amber keycap icon, in Finder, Spotlight, the
Dock and the app window; the macOS application menu keeps the short name **Spacebar**. The
release workflow builds the ad-hoc signed zip with its SHA-256, SBOM and build-provenance
attestation ([docs/releasing.md](docs/releasing.md)); the Homebrew formula in
`arcasilesgroup/homebrew-tap` consumes them, and the launch site lives in `site/` (the F6
deliverable, served by Cloudflare Pages at spacebar.arcasiles.com).

## Install

Spacebar is `Spacebar.app` with the Quick Look extension embedded inside it. The Homebrew formula
in `arcasilesgroup/homebrew-tap` installs `Spacebar.app` under
`$(brew --prefix spacebar)/Spacebar.app`:

```sh
brew install arcasilesgroup/tap/spacebar
open "$(brew --prefix spacebar)/Spacebar.app"
```

macOS automatically registers the extension of the app it opens; it does not scan a Homebrew
prefix, a build folder or a download folder for extensions. `pluginkit -a` can also register the
embedded extension directly without opening the app. Copying `Spacebar.app` to `/Applications`
first and opening `/Applications/Spacebar.app` is recommended for a stable registration: opening
a copy under a Homebrew prefix points the registration at the versioned `Cellar` folder, which
the next `brew upgrade` replaces. After `brew upgrade spacebar`, copy the updated `Spacebar.app`
to `/Applications` again and open it once from there. The onboarding window says when the
extension is not registered and whether the app is running from such a location; its **Register
Extension** button runs `pluginkit -a` on the embedded extension and works for the copy as it
stands.

After registration the extension keeps previewing with the app closed. Turn it on, if needed,
under **System Settings › General › Login Items & Extensions › Quick Look**. The zip on each
GitHub Release is the alternative channel; [docs/releasing.md](docs/releasing.md) has its
verification commands and the Gatekeeper caveat.

## Requirements

- macOS 15 or later (the deployment target).
- Xcode 26 or later to build the app and the extension: SwiftPM can build the modules but not a
  bundle.
- XcodeGen 2.49.1 to generate the Xcode project from `project.yml`.

## Build and test

The grammars are not in this repository — thirty-nine generated parsers are 343 MB of table
code — so the first step of a fresh clone fetches them at the commits `Grammars/grammars.json`
pins:

```sh
swift run vendor-grammars
```

That writes `Grammars/vendor/`, which git ignores and which can always be rebuilt from the
manifest. Everything after it needs nothing but the toolchain:

```sh
swift build
swift test
```

Without the fetch the tree still builds and tests: `Grammars/registry.c` is the empty
registry, every language is painted as monospaced text, and the suites that need a real
grammar report themselves as skipped. That is what keeps a fresh clone green.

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

That scheme builds the host app and the extension it embeds, so one command proves both. It signs
ad hoc, with no Apple Developer account: the extension's one shared-preference exception is
accepted by Xcode's ad hoc signing, so the documented build works on any Mac (`DECISIONS.md`
D-030).

The app's icon is `HostApp/Assets.xcassets/AppIcon.appiconset`, drawn from the brand palette by
`Tools/AppIcon/GenerateAppIcon.swift`. The review sheet at 1024, 128, 32 and 16 px on light and
dark, [docs/app-icon-preview.png](docs/app-icon-preview.png), is exported by hand from those
renditions and refreshed with them when the drawing changes; `swift test` holds the catalog to
the generator byte for byte. After changing the drawing, write every size the catalog needs
again:

```sh
swift Tools/AppIcon/GenerateAppIcon.swift
```

## What it previews

Forty-eight languages by name, of which forty-four are coloured by a thirty-nine-grammar
tree-sitter set and four are shown as text with their structure intact. The list is data, not
prose: it lives in `Sources/PreviewCore/LanguageDefinitions.swift` (grouped and ordered by its
`// MARK:` family markers), and the site in `site/` is generated from it rather than copied
from here.

| Family | Languages |
| --- | --- |
| Shell and build | Shell (`sh`, `bash`, `zsh`, shebangs), Make, Dockerfile |
| Systems | Rust, Go, C, C++, Objective-C, Swift, Zig, Nix |
| JVM and .NET | Java, Kotlin, C#, F#, Visual Basic, MSBuild projects |
| Web | JavaScript and JSX, TypeScript, TSX, HTML, Razor, Astro, CSS, SCSS, Svelte, Vue |
| Data and config | TOML, YAML, JSON, JSON with comments, INI, `.env`, property lists, XML |
| Scripting and data tooling | Python, Ruby, PHP, Lua, SQL, GraphQL, Protocol Buffers, HCL and Terraform, PowerShell, Dart, Elixir |
| Text that is not code | Plain text, lock files, licence and notice files |

Three things are worth knowing:

- **`.ts` and `.mts` cannot be previewed from Finder at all.** macOS types them as MPEG-2
  video before any application is asked, and Quick Look will not hand them to a preview
  extension. `.cts`, `.tsx` and `.jsx` all work. The app opens `.ts` and `.mts` in its own
  window instead: drag the file onto the Dock icon, choose Open With › Spacebar, press ⌘O in the
  app, drop it on the app's icon, or assign a shortcut to the “Preview with Arcasiles…” service
  in System Settings › Keyboard › Keyboard Shortcuts › Services. The same window opens large
  files and anything else the app is asked to preview. The plan records the three techniques that
  were tried for Quick Look.
- **`.env` files show their keys and hide their values**, always, because a preview is what
  somebody sees when they turn the screen around. The credential files kept beside them are
  masked the same way: `.npmrc`, `.yarnrc.yml`, `.pgpass`, `.pypirc`, `.git-credentials`, and
  `credentials` and `config` inside `.aws`. A commented-out assignment in one of those is masked
  too, since a rotated token somebody kept is still a token, while a `#` line in a `.env` stays
  readable because there it is a note. A Yarn 1 `.yarnrc` writes `key value`, so it keeps
  each line's first word and hides the rest. A `.netrc` puts no separator before its password,
  so every line of it that is not blank is hidden whole. A PEM file — a private key such as
  `id_ed25519` — shows its `-----BEGIN …-----` and `-----END …-----` lines and hides the body
  between them.
- **The third-party notices ship with the app.** `Grammars/THIRD_PARTY_LICENSES` carries every
  grammar's name, commit, licence and licence text, is written by `swift run vendor-grammars`,
  and is copied into both bundles, which is what MIT and Apache-2.0 ask for. A binary property
  list is decoded to XML before it is drawn, so a `~/Library/Preferences` file still previews.

An extensionless file — `Dockerfile`, `Makefile`, `LICENSE`, `Procfile` — is previewed too: the
file's name decides the language, then its `#!` line, and a file holding bytes a text renderer
cannot draw is declined in under five milliseconds so Quick Look shows its own card instead.

Not every one of those languages claims its file type. A language with no grammar is drawn as
monospaced text, and taking a type away from a preview that already draws it better is a
regression: macOS shows a comma-separated file as a table, so a grammar-less language leaves
its type to the system, and one the plan does not name is not in the catalogue at all. The
exceptions are the files nothing else previews — environment files (which the mask needs to
reach), lock files and Visual Basic. 96 content types are claimed for code,
the lock-file suffixes whose type belongs to nothing else among them; with the 13 Markdown types,
109 are claimed in all. A web page is the one type claimed by neither: macOS renders it, which is
the better preview of a page, so `public.html` and `public.xhtml` stay with the system although
HTML is still coloured inside another document. `DECISIONS.md` D-016, D-019, D-020, D-024 and
D-028 are the rule.

A file is read as UTF-8, or as UTF-16 when it starts with a byte-order mark — Windows PowerShell
writes its scripts that way — and anything else with a NUL byte in it is declined. Colouring has
a deadline as well as a size cap: a file whose grammar takes more than a second to parse is
painted monospaced rather than made to wait.

## How the code is arranged

A target can only import what it declares, so the dependency graph is the architecture rule and
the compiler is most of its enforcement.

```
PreviewCore            the pure domain: file kinds, languages, content types, reading budgets
  ↑        ↑                 PreviewPreferences  the preference domain both entry points share
SyntaxHighlighting    MarkdownParsing     adapters: text and Markdown become tokens and blocks
  ↑        ↑                 ExtensionDiagnosis  the host app's Quick Look diagnosis
PreviewRendering       the only module that knows AppKit: tokens and blocks become text
  ↑
QuickLookExtension     HostApp            two thin entry points, declared in project.yml
```

| Module | Holds | May import |
| --- | --- | --- |
| `PreviewCore` | `ReadBudget`, the 1 MiB and 256 KiB limits; `Language`, `LanguageCatalog`, `ContentTypeCatalogue`, `PreviewReader`, `SecretMasker` | Foundation |
| `PreviewPreferences` | the host app's preference domain the host writes and the preview reads: `showsSignature` | Foundation |
| `ExtensionDiagnosis` | whether the preview extension is active, disabled, not registered or covered, where the app is installed, the registration advice and the `pluginkit` fixes | Foundation, MarkdownParsing, PreviewCore |
| `SyntaxHighlighting` | `Token`, `TokenKind`, `TokenKindMapping`, `GrammarLibrary`, `SourceHighlighter`, and the rule that spans are painted outer-first | Foundation, Grammars, PreviewCore, SwiftTreeSitter |
| `MarkdownParsing` | `MarkdownParser`, `MarkdownBlock`, `MarkdownInline`, front matter, which files are Markdown | Foundation, Markdown, cmark_gfm, cmark_gfm_extensions, PreviewCore, UniformTypeIdentifiers |
| `PreviewRendering` | `PreviewRenderer`, `MarkdownRenderer`, `HighlightedText`, `TableLayout`, `PreviewTextView`, `PreviewDocumentView`, `PreviewCanvasView`, `PreviewContentLoader`, `PreviewSignatureSource`, `SemanticTheme`, the signature (`PreviewSignature`, `SealArtwork`, `PreviewSealView`) | AppKit, Foundation, MarkdownParsing, PreviewCore, SwiftMath, SyntaxHighlighting |
| `MarkdownFuzzing` | random documents, and the invariants every one of them must keep | Foundation, MarkdownParsing, PreviewCore, PreviewRendering |
| `GrammarManifest` | the pinned grammar list, `grammars.json`, as types | Foundation |
| `VendorGrammars` | `swift run vendor-grammars`: fetches the pinned grammars and writes the registry | Foundation, GrammarManifest |
| `ReleaseSBOM` | the release's CycloneDX 1.5 bill of materials: Spacebar, the `Package.resolved` pins and the grammars, with versions and licences | Foundation, GrammarManifest |
| `QuickLookExtension` | the Finder entry point, in `project.yml` | AppKit, Foundation, PreviewCore, PreviewPreferences, PreviewRendering, QuickLookUI |
| `HostApp` | the app's entry point, in `project.yml` | AppKit, ExtensionDiagnosis, Foundation, PreviewCore, PreviewPreferences, PreviewRendering, SwiftUI |

`Grammars` is the one C target: the fetched parsers, the registry that names them, and the
highlight queries compiled into the same binary. Nothing in Swift sees a tree-sitter type
outside `GrammarLibrary`, so the rest of the product speaks tokens.

`Tests/ProjectRulesTests` reads the repository as data and fails on any import the table does
not allow, any module under `Sources/` the rule does not list, any entitlement beyond the app
sandbox and the read-only preference exception, any extension-claimed or host-imported content
type that no catalogue lists, any grammar pinned in the manifest that no language names, and
any app icon rendition whose file or pixel size disagrees with its catalog name or whose bytes
differ from what the generator draws. `Tools/AppIcon/GenerateAppIcon.swift` draws the icon and
writes the catalog.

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

# Render the snapshots again — the Markdown corpus and the painted code samples — after
# reviewing the diff a change produced.
SPACEBAR_UPDATE_SNAPSHOTS=1 swift test
```

`Tests/Fixtures/markdown/` holds thirty real files and `FIXTURES.md` names each one's licence;
the files written for this repository live in `extras/`, are snapshotted too, and are not among
the thirty.
The suite also runs 600 random documents on every `swift test`, so a regression does not wait for
the nightly workflow (`.github/workflows/fuzz.yml`).

## What the tests guarantee

The product's promises are tests in this repository, not paragraphs in a document, because a
promise nobody runs is a promise that drifts.

- The extension is entitled to `com.apple.security.app-sandbox` and to read the host app's own
  preference domain through the sandbox's read-only shared-preference exception, and to nothing
  else. Any other key fails `ExtensionEntitlementsTests`, and both sides name the domain through
  one constant in `PreviewPreferences`.
- No module imports WebKit, JavaScriptCore or a network framework, and the built extension's
  `otool -L` and `nm -u` are checked in CI for the same thing.
- The extension's claimed content types, and the host app's imported ones, match the catalogues
  in both directions. The two video types the host app opens for `.ts` and `.mts` are separate
  document types the catalogue deliberately does not claim.
- Every language with a grammar has a sample in `Tests/Fixtures/Samples/`, and the *painted*
  preview of each is recorded twice — once in light and once in dark — in
  `Tests/PreviewRenderingTests/__Snapshots__/`: every run of characters the text view is handed,
  with the colour it resolved to, the font it is set in, and the truncation band. Taking the
  snapshot from the painted string rather than from the tokens is what catches a colour applied
  in the wrong order or a span that stopped being painted. `theme.txt` beside them says which
  colour each role resolves to in each appearance. Re-record with
  `SPACEBAR_UPDATE_SNAPSHOTS=1` after a deliberate change, and read what you recorded.
- A hundred kilobytes of this repository's own Swift is coloured inside fifty milliseconds in a
  release build, and a ten-megabyte binary is declined inside five.
- An environment file's values are absent from the drawn text, not merely invisible.
- Nothing in a Markdown file is interpreted: the block model has no HTML case, HTML arrives as
  its own characters, an image is never loaded and a link is never opened. `MarkdownSecurityTests`
  pins it over hostile documents.
- No random document can take the preview down: `FuzzCheck` runs in the suite and for ten
  minutes nightly.
- `PreviewCore` imports no UI framework; `PreviewRendering`, the extension and the host app are
  the only code that imports AppKit. The host app's onboarding diagnosis is fixture-tested
  against `pluginkit` output and extension property lists, and the seal follows the shared
  preference in tests, on and off: the band it keeps at the bottom of the panel becomes the
  text's when the setting is off.
- The signature's band and the scroll's rect are one layout (`SealPlacementTests`): the band
  collapses on a panel too short for it, and the last line of a long file scrolls above it
  instead of under it.
- Thirty real Markdown files render exactly the way they were recorded, in text a diff shows.
- The app carries its identity in the built bundle: the icon catalog has every macOS rendition
  at the pixel size it names, and CI and the release workflow check `AppIcon.icns`, `Assets.car`,
  `CFBundleIconName: AppIcon`, `CFBundleDisplayName: Arcasiles Spacebar` and `CFBundleName:
  Spacebar` in `Spacebar.app`.

## The numbers

Measured on macOS 26.6.2 (25G83) on Apple silicon, release build, with all thirty-nine
grammars compiled in. Sizes are mebibytes, the unit `du -sm` prints the bundle in.

| Measure | Budget | Measured |
| --- | --- | --- |
| First paint, 100 KB of typical Swift (tokens + attributed string) | ≤ 50 ms | ≈ 46 ms |
| Declining a 10 MiB binary | < 5 ms | < 1 ms |
| Extension bundle, all grammars and Markdown | ≤ 80 MiB | 75 MiB |
| Read | 1 MiB | 1 MiB |
| Coloured | 256 KiB | 256 KiB |

The first-paint figure is the whole path a preview waits on: the file becomes tokens (parse,
query, predicate resolution, normalisation) and the tokens become the attributed string the text
view draws. It is measured on this repository's own Swift sources, which is what a file somebody
opens looks like, and these numbers belong together:

| 100 KB of Swift, release build | Measured |
| --- | --- |
| typical source, the repository's own files, warmed (p50 / p95) | 46 / 47 ms |
| a deliberately token-dense file — one small sample repeated, warmed (p50 / p95) | 66 / 67 ms |
| first paint after extension preparation: typical / dense | 47 / 68 ms |
| first paint when the preview arrives while Swift is still compiling | 152 ms (dense) |
| cold first call in a fresh process before preparation existed | 161 ms (typical), 174 ms (dense) |

The fifty-millisecond budget covers typical source, and the test for it is unchanged. A
token-dense file of the same size takes about two thirds longer, because ten kilobytes of source
produce hundreds of tree-sitter captures and a hundred kilobytes of operator-heavy code produce
tens of thousands; that capture work is a hard floor of about 66 ms, so the dense corpus has its
own budget in `PaintingBudgetTests` (85 ms median and 110 ms p95 on an ordinary run, twice those
when `CI` is set) instead of being held to a number it cannot meet.

The tree-sitter queries compile once per grammar per process and are the expensive part of that
first call: the Swift query alone measures about 80 ms, and all thirty-nine together about 0.8 s.
The extension now starts compiling them when it loads, off the main thread: the Swift query and a
tiny Swift paint are warmed first, then the rest of the grammars one at a time so background
preparation does not take the cores a live preview paints on. A preview that arrives while its
grammar is still compiling waits for that compile rather than starting a second, and once
preparation has finished every language paints warm. The remaining cost for a preview arriving
at the same instant as the extension is the query compile itself, which cannot be persisted
because tree-sitter offers no compiled-query serialisation.

A debug build of the same C is about twenty-five times slower, which is why the `app` workflow
runs the whole suite with `-c release`: that is the configuration the budgets are about. There
the typical budget is asserted in full on an ordinary run and at twice it, one hundred
milliseconds, when `CI` is set: 46 ms against a 50 ms budget leaves a runner slower than the
machine that measured it failing over its processor rather than over the code, and the number it
measured is printed either way.

The size is what thirty-nine tree-sitter grammars cost: their parse tables are 59.6 MiB, and
the code engine alone, with thirty-seven of them, measured 64 MiB before the Markdown phase's
dependencies joined it in the same bundle.
Plan §2.6 guessed 25 MB for the whole extension before any grammar was compiled; `DECISIONS.md`
D-018 records what it measured instead, with the per-grammar table.

## Continuous integration

Five GitHub Actions workflows, all green before a change lands:

- `ai-eng-check.yml`, generated by `ai-eng init`: the ai-engineering gate. `swift build`,
  `swift test` and both linters on `macos-26`, plus the security scans on Linux.
- `app.yml`, this project's own: it fetches the grammars, generates the project, and builds the
  app scheme with the extension it embeds — release, because the budgets are about what ships. It
  builds a second copy of the tree without `Brand/` and generates and builds that too, and it
  checks what the built extension carries: its content types, the fonts it typesets with, the
  signature's artwork, the frameworks it must not link and its undefined symbols, and its size.
  Then it runs every suite, in release, with the grammars present, which is the only place the
  painted snapshots, the grammar coverage and the performance budget are proved at all. It
  disappears when the Swift stack pack in ai-engineering builds a tree that has both a
  `Package.swift` and a `project.yml`.
- `fuzz.yml`, nightly: ten minutes of random Markdown through the parser and the renderer.
- `site.yml`, on changes to `site/`, the language and Markdown catalogues, the grammar manifest or `project.yml`:
  installs the site from its lockfile, runs `astro check`, builds it, runs its discovery tests
  (`npm test`) and measures it with `@arcasiles/web-quality` at 320–1440 px. On `main` it also
  publishes `site/dist` to the `spacebar` Cloudflare Pages project when the Cloudflare secrets
  exist and pings IndexNow when its key is set; see [site/README.md](site/README.md).
- `release.yml`, on a pushed `v*` tag or dispatched with one: builds the app scheme in release
  with ad-hoc signing, verifies the signature and that no bundle carries `get-task-allow`, packs
  `Spacebar-<version>.zip`, writes the CycloneDX SBOM and `SHA256SUMS`, attests the zip's build
  provenance, verifies it, and publishes the GitHub Release. The tag and `MARKETING_VERSION`
  must agree, and the tagged commit must be on `main`.

## Releasing

A `v*` tag publishes the app. [docs/releasing.md](docs/releasing.md) has how to cut one, what
artifacts are produced, the verification commands (`sha256sum -c SHA256SUMS`, `gh attestation
verify`, `codesign -dv`), and the manual-zip install notes with the quarantine caveat.

## Dependencies

Five, all pinned in `Package.swift`:

- [`swift-markdown`](https://github.com/swiftlang/swift-markdown) (Apache-2.0) — CommonMark and
  the GitHub extensions into a tree. It never produces HTML for us.
- [`swift-cmark`](https://github.com/swiftlang/swift-cmark) (BSD-2-Clause) — the C parser
  swift-markdown is built on, used directly to measure how deeply a file nests without
  recursion, before swift-markdown converts it recursively (D-008).
- [`SwiftMath`](https://github.com/mgriebling/SwiftMath) (MIT) — LaTeX typeset with Core Text.
- [`tree-sitter`](https://github.com/tree-sitter/tree-sitter) (MIT) — the parsing runtime the
  grammars are compiled against.
- [`swift-tree-sitter`](https://github.com/tree-sitter/swift-tree-sitter) (BSD-3-Clause) — the
  runtime's Swift binding, used only inside `GrammarLibrary`.

## Licence

Apache-2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).

The grammars compiled into the extension are MIT and Apache-2.0. Each one's commit is recorded
in `Grammars/GRAMMARS.md`, its licence is fetched to `Grammars/licenses/<name>/LICENSE.txt`, and
the highlight query that shipped with it is written to `Grammars/queries/vendored/<name>.scm`.
The tree-sitter runtime and its Swift binding are MIT and BSD-3.

"Arcasiles" and "Arcasiles Spacebar" are trademarks of Arcasiles Group, and the Apache License
grants no right to them. A fork carries its own name. `Brand/` holds the signature's artwork, and
it is not Apache-2.0: it belongs to the Arcasiles Brand Kit, under its own licence in
[`Brand/LICENSE`](Brand/LICENSE), which is why `NOTICE` excludes it and
[`TRADEMARKS.md`](TRADEMARKS.md) explains what a fork does with it. Remove the folder and the
product builds without a signature.
