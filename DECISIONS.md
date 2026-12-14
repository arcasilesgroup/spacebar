# DECISIONS.md

One standing decision per block. Read the one that covers an area before changing it. To reverse a decision, add a new block that supersedes it. Do not edit the old block.

## D-001: {ai} Engineering governs this repo

Status: Accepted · Date: 2026-12-13

### Context

A repo with no contract leaves every agent to invent its own rules.

### Decision

{ai} Engineering 4.0.0 is installed: global skill canon, local receipts, git floor on.

### Consequences

- Init, doctor, and the chain are the contract.

### Alternatives considered

- **Per-repo copies of the skills:** they drift. Rejected.

## D-002: Swift is the stack, though the Arcasiles stack standard does not list it

Status: Accepted · Date: 2026-12-13

### Context

The prescribed stack for a new Arcasiles product is a web stack. A Quick Look extension cannot
be one: macOS loads a Quick Look preview only from a native bundle (`com.apple.quicklook.preview`)
inside an application, and since macOS 15 the older `.qlgenerator` plug-ins no longer load. The
spike in the plan measured that an HTML-returning extension does run, and that Quick Look renders
its HTML with JavaScript and network access enabled, so that road also gives up the promise this
product makes.

### Decision

Arcasiles Spacebar is written in Swift against the macOS SDK, with no third-party dependency in
F1. The plan records the reason required by the stack standard's deviation clause: Quick Look
only accepts native extensions.

### Consequences

- The repository's guardrails come from the Swift stack pack of `ai-eng`, not from the web packs.
- The product inherits AppKit's behaviour rather than a browser's, including that the preview
  must be drawn rather than composed in HTML.

### Alternatives considered

- **An HTML/data-based preview extension:** it renders in WebKit with JavaScript and network on,
  which is the one thing this product exists not to do. Rejected by the plan (D6).
- **A `.qlgenerator` plug-in:** no longer loaded from macOS 15. Impossible.

## D-003: The code is a Swift package; only the two bundles live in XcodeGen

Status: Accepted · Date: 2026-12-13

### Context

A Quick Look extension is an `.appex` embedded in an `.app`, and SwiftPM cannot build either
bundle. Everything else — the domain, the adapters, the rendering — is plain code that is faster
to build and test without Xcode, and that a reviewer can read without opening a project file.

### Decision

The four modules live in `Package.swift` with their tests. `project.yml` declares only the two
thin entry points, `HostApp` and `QuickLookExtension`, and consumes the package by path. The
`.xcodeproj` is generated from `project.yml` and never committed. Both `Info.plist` files and the
extension's entitlements are written by hand and reviewed in the diff, so what a bundle claims is
visible in the repository rather than hidden in build settings.

### Consequences

- `swift build` and `swift test` are the fast loop and need no Xcode project.
- The extension's capability list is one small file a reviewer can read; a test fails if a second
  entitlement appears.
- Changing a target's build settings means editing `project.yml`; editing the `.xcodeproj` by
  hand is a change the next generation throws away.

### Alternatives considered

- **A single committed `.xcodeproj` with libraries as Xcode targets:** the project file becomes a
  binary-ish merge conflict, and tests need Xcode to run. Rejected.
- **An Xcode workspace with a local package and test targets in the project:** the tests would
  then live in two places. Rejected.

## D-004: A project workflow builds the bundles until the Swift stack pack does

Status: Accepted · Date: 2026-12-13

### Context

`ai-eng init` detects Swift from `Package.swift` and generates a `macos-26` job that runs
`swift build` and `swift test`. That is exactly right for the four modules, and it cannot build
the app or the extension: they are bundles, and they come from the generated Xcode project. The
generated workflow is not ours to edit by hand, and `overrides.toml` switches guards off rather
than adding a build step.

### Decision

`.github/workflows/app.yml` is this project's own workflow: it installs XcodeGen pinned by version
and sha256, generates the project, and builds the app scheme with
`CODE_SIGNING_ALLOWED=NO`, which builds the extension it embeds. The generated
`ai-eng-check.yml` keeps its job untouched.

### Consequences

- Both halves are proved on `macos-26` before a change lands: the modules by the gate, the
  bundles by this workflow.
- XcodeGen is pinned in this workflow and nowhere else; the version in the README's
  requirements moves with it, as the workflow's own comment says.

### Alternatives considered

- **Turning the tree into an XcodeGen-only project, with the package in a subfolder:** the
  detected commands would then run `xcodebuild test`, and the Swift Testing suites would never
  run. Rejected.
- **Hand-editing the generated workflow:** `ai-eng update` overwrites it. Rejected.

## D-005: Plan §2.7 rules 2 to 6 land with the code they guard

Status: Accepted · Date: 2026-12-13

F1 enforced rule 1 only (the extension is entitled to the app sandbox and nothing else). F3, the
Markdown rendering phase, brings the rest of what a preview can reach:

- **Rule 2 and 3 (no WebKit, no JavaScriptCore, no network).** The extension's binary is read in
  `app.yml` with `otool -L` and the job fails if a web engine or `Network.framework` appears. The
  app sandbox already refuses outgoing connections, so the check pins the stronger claim: the
  code that could ask is not in the binary.
- **Rule 4 (nothing in the file is interpreted).** `BlockKind` still has no raw-HTML case, and
  `MarkdownSecurityTests` pins it from the other side: HTML arrives as the characters it was
  written with, an image is never loaded, a link is never opened, and a document of nothing but
  hostile markup is a document of paragraphs and code.
- **Rule 6 (fuzzing).** `spacebar-fuzz` feeds random, mutated and deeply nested Markdown to the
  parser and the renderer; the test suite runs 600 documents on every change and
  `.github/workflows/fuzz.yml` runs ten minutes of them every night. A failure names its seed
  and writes the input.
- **Rule 5 (masked `.env` values)** is not this phase's: it belongs to the file kinds that carry
  secrets, and lands with the type catalogue in F2.

Measured in F3: the app is 12 MB in a debug build, of which 7.1 MB is the typesetting font
bundle D-007 describes, and the site of every promise above is a test a reviewer can read.

## D-006: A table is tab stops and a drawn rule, not a grid of views

Status: Accepted · Date: 2026-12-13

### Context

A Markdown preview has to draw pipe tables — READMEs are full of them — inside a text view that
also has to stay selectable and copyable. TextKit 2, which the plan chose because it paints in
chunks instead of laying out a whole document, has no table blocks: `NSTextTable` belongs to
TextKit 1, and switching the preview to TextKit 1 to get it would trade a large-file budget for
one block kind.

### Decision

A table row is one paragraph whose cells end at tab stops the renderer computes: each column is
measured from the widest cell it holds, the columns are scaled to the panel when they do not fit,
and a cell's tab stop sits where its column's alignment says (left, centre, right). The shapes a
table needs — the rule under the header, the band behind front matter — are not characters but
decorations: `RenderedPreview` returns the text plus a list of ranges and kinds, and
`PreviewTextView` draws them behind the glyphs.

### Consequences

- Copying a table copies its cells separated by tabs, and copying a code block copies the code
  without the band.
- A column wider than its share wraps rather than scrolling sideways, which is what a preview
  panel has room for.
- A new block kind that needs a shape adds a decoration kind and a drawing case, not a view.

### Alternatives considered

- **`NSTextTable` with TextKit 1:** the table would be exact, and every file would be laid out in
  full before the first frame. Rejected.
- **One view per cell (`NSGridView` beside the text view):** nothing would be selectable across
  the table, and a table would stop being text. Rejected.
- **Padded ASCII cells (`| a | b |`):** always aligned, never typed as a table. Rejected.

## D-007: Formulas are typeset with SwiftMath, and fall back to their source

Status: Accepted · Date: 2026-12-13

### Context

The plan allows maths "with SwiftMath or as code", and macOS ships no LaTeX renderer. SwiftMath
(MIT) draws with Core Text and its own font bundle, so it needs neither WebKit nor a network —
the two things this product exists not to use. It costs 7.1 MB of bundled fonts and it renders
into an image, which is the one thing in a preview that cannot stay dynamic across light and dark.

### Decision

A `math` fence, a `latex` fence or a `$$…$$` paragraph is typeset by SwiftMath into an image at
the text's own colour, resolved for the appearance being drawn. The controller redraws the
document when the appearance changes, so a formula does not stay black on a dark background;
the text view inherits its appearance instead of being given one, or the change would never
reach it. If
the font bundle cannot be found, or the LaTeX is one the typesetter refuses, the block is drawn
as its source, labelled — a formula never silently disappears. `app.yml` fails the build if the
resource bundle stops being embedded in the extension, because that is the one way the fallback
would ever be needed at run time.

SwiftMath parses a formula by recursion, one call for every group, script, command argument,
`\left`, `\begin`, optional `[…]` argument, `\over` and table cell it is inside of, so a file could spend
the preview's stack on `{` or `\frac` repeated. `MathTypesetter.isWithinTypesettingBudget` runs
before the fonts are even looked for, and a formula past either of its two bounds is drawn as its
labelled source:

- **Depth, 64 levels** — the budget D-008 measured safe for a Markdown file on a 512 KiB thread.
  `FormulaNesting` measures it from the source by following the parser's own structure: a frame
  per open call, of separate kinds so `]` never closes a `{`, arguments counted per command so
  `\frac{a}\frac{a}…` nests and `\frac{a}{b}+\frac{a}{b}…` does not, and a frame for the cell
  of the table SwiftMath opens on its own around `&` or `\\`, which no `]` or `\right` inside
  it gets out of. Where it cannot tell
  whether the parser returned, it keeps the frame open, so it can over-estimate and never
  under-estimates: a command it does not know is taken to read four arguments, as many as
  `\mathchoice`, the most any SwiftMath command reads.
- **Length, 16 KiB** — so the measure and the layout stay cheap. A formula that long is a page of
  maths, well past anything a README holds in one block.

Both are pure functions of the text, so they are tested, and fuzzed against shapes whose depth
the generator knows, where no font bundle exists.

### Consequences

- A formula is an image: it cannot be selected as text and it is the one element that costs a
  redraw when the appearance changes.
- The extension carries 7.1 MB of fonts, which is most of the app's size today and part of the
  budget F2 measures against its 25 MB ceiling.
- Removing maths is one dependency and one block kind, and the fallback is already written.

### Alternatives considered

- **Maths as code, always:** nothing to carry. Rejected because a README with formulas is
  exactly the file this product is for.
- **KaTeX or MathJax:** they need WebKit and a network. Impossible here.
- **Typesetting LaTeX ourselves:** a maths engine is not this product's work. Rejected.
- **Counting the characters the parser recurses on:** sound, but a long, shallow formula — a
  12×12 matrix, a sum of a hundred fractions — holds hundreds of them and fell back to code.
  Rejected for measuring the depth itself.

## D-008: Nesting is bounded before the parser recurses

Status: Accepted · Date: 2026-12-13

### Context

`swift-markdown` converts cmark's events into its tree by recursion, so how deeply a file may
nest is bought with stack, and the stack belongs to whoever called the parser. The fuzzer found
this on its first run: four hundred nested quote markers take a preview down with a bus error on
a thread with the smaller stack a test runner hands out. Inline nesting costs the same stack:
a thousand asterisks either side of a word nest five hundred strong runs and take the preview
down too. A file that can take the preview down is exactly what rule 6 forbids.

### Decision

`NestingBudget.allows` parses the file with cmark first — its parser and its iterator use no
recursion — and walks every node of the tree cmark built up to the document, stopping as soon as
a node sits under more than `MarkdownLimits.maximumParsedNesting` (64) containers. Quotes, lists
and inline runs are measured alike, in whatever spelling CommonMark accepts them: behind
indentation, after a CRLF line, as ordered markers or after tabs. A file past the limit is shown
as the text it is: one paragraph, markers and all, nothing converted. Sixty-four levels were
measured safe on a 512 KiB thread.

### Consequences

- The parser answers a document for any input, which is what the renderer and the fuzzer assume.
- The bound is not the caller's stack: nothing is reserved, nothing is scheduled, nothing leaks.
- A pathological file loses its formatting and keeps its words, visibly and by design.
- The depth is measured, not guessed, so a wide file — a list of five hundred bold links — is
  never mistaken for a deep one. The price is that cmark parses a file twice, once to measure
  and once inside `swift-markdown`, which for the 1 MiB read budget is milliseconds.

### Alternatives considered

- **Estimating the depth from the text, line by line:** the first version did. Quote markers
  behind a space, CRLF line endings, ordered markers and tabs all slipped past it, and emphasis
  spans lines, so no line count bounds it without also rejecting ordinary READMEs. Rejected.

- **Only a big stack, on a thread the parser starts:** measured, and it leaked thread state fast
  enough to reach a gigabyte of RSS in twenty seconds of fuzzing. Rejected.
- **Refusing to preview a deeply nested file:** a preview that shows nothing is worse than one
  that shows text. Rejected.
- **Rewriting the file's markers to fit:** it edits what the person is reading. Rejected.

## D-009: Snapshots are committed text, taken over a corpus of real files

Status: Accepted · Date: 2026-12-13

### Context

The phase passes when a corpus of real Markdown renders the way it was recorded. `swift-snapshot-testing`
would render images, which are the hardest kind of artifact to review in a pull request and the
heaviest to keep in a repository of files that are read, not launched.

### Decision

`Tests/Fixtures/markdown/` holds thirty real files — this repository's own documents and the
READMEs, `AGENTS.md` and `SKILL.md` files of permissively licensed projects, each named with its
licence in `FIXTURES.md`. Files written for this repository to reach syntax the corpus rarely
uses live in `extras/`, are snapshotted the same way, and are never counted among the thirty.
`CorpusSnapshotTests` renders each one and compares it with a committed text file
in `Tests/PreviewRenderingTests/Snapshots/`: one line per block for what the parser made, one
line per paragraph and run for what the renderer drew, plus the shapes behind the text. A change
is a diff a reviewer reads; `SPACEBAR_UPDATE_SNAPSHOTS=1 swift test` records the new truth after
that review. No snapshot library is involved, so the check is the code in this repository.

### Consequences

- A rendering change arrives with a diff of the pages it changed, in words.
- The corpus is fixed: refreshing a README means fetching it again, not rewriting an expectation.
- Colours are named as the product means them (`label`, `secondaryLabel`), never as components,
  so a snapshot does not churn when AppKit changes a system colour's value.

### Alternatives considered

- **Image snapshots:** unreadable in a diff and fragile across macOS versions. Rejected for now;
  the light and dark pictures of the seal in F4 are a drawing, not a page of text.
- **A snapshot library:** one dependency, one recording format, no less truth. Rejected.

## D-010: Code blocks inside Markdown are plain monospace until F2 lands

Status: Accepted · Date: 2026-12-13

### Context

Markdown files contain code blocks, and F2 builds the tree-sitter highlighter that paints them.
F2 has not landed on `main`, so this phase cannot call it.

### Decision

`MarkdownRenderer` draws a fenced block in the preview's monospaced font, in the label colour,
inside its band and below its language label. When F2's highlighter lands, a fenced block asks it
for tokens and asks `SemanticTheme` for their colours; nothing else about the block changes.

### Consequences

- Markdown previews in this phase colour no code; plain-text previews do not colour either.
- The seams are one call site in `appendCodeBlock` and one dependency in `PreviewRendering`.

## D-011: The extension claims every type a Markdown file resolves to

Status: Accepted · Date: 2026-12-13

### Context

Quick Look hands a file to a preview extension only when the file's type is one the extension
names in `QLSupportedContentTypes`, exactly. A `.md` file is `net.daringfireball.markdown` on a
clean Mac, but an editor that exports its own Markdown type — iA Writer, Typora, the apps
QLMarkdown lists — can win that extension, and `.mdown`, `.mkd`, `.mkdn`, `.mdwn`, `.mdtext`,
`.mdtxt` and `.mdx` have no Markdown type at all: macOS gives each a dynamic `dyn.*` type.

### Decision

`MarkdownFileType` is the one place that names the types and the extensions. The host app
import-declares `com.arcasiles.spacebar.markdown`, conforming to `net.daringfireball.markdown`,
for the extensions macOS does not know. The extension claims the system's type first, the types
editors export for `.md` (`public.markdown`, `net.ia.markdown`, `io.typora.markdown`,
`com.unknown.md`), the imported type, and the dynamic types the imported extensions resolve to
before LaunchServices has registered the app. `MarkdownTypeClaimTests` reads both property lists
and holds them to `MarkdownFileType`; `MarkdownFileTypeTests` asks the system what each imported
extension resolves to and fails if that is a dynamic type the extension does not claim.

### Consequences

- The space bar reaches Spacebar for the system's Markdown type, the Markdown types other apps
  are known to export for `.md`, the imported type of the rarer extensions, and the `dyn.*`
  types those extensions resolve to until the app is registered. It does not reach a file whose
  extension another installed app has declared under a type of its own that this list does not
  name.
- The rest of the type catalogue — code, configuration, files without an extension — is F2's.
- A `dyn.*` identifier is derived from the extension alone, so it is the same on every Mac.

### Alternatives considered

- **Claiming only `net.daringfireball.markdown`:** a `.md` file another editor typed, and every
  rarer extension, would never reach the preview. Rejected.
- **Exporting the imported type:** this app does not own Markdown; importing lets the system's
  or another owner's declaration win where one exists. Rejected.

## D-012: The signature is painted into room it reserves, and its artwork is not Apache-2.0

Status: Accepted · Date: 2026-12-13

### Context

Plan §2.9 asks for the Arcasiles seal at the end of every preview — variant B, the logo and the
brand's amber AccentLine — with a budget of one millisecond of first paint, nothing selectable
or read aloud, and artwork that the Apache License cannot cover. Its files belong to the Brand
Kit, and the product must still build for a fork that does not want them.

### Decision

- **The seal is a view, not part of the document.** `PreviewSealView` is a sibling of the text
  view inside the scroll, given exactly the 99 points the seal needs and placed where the last
  line ends; `PreviewDocumentView` lays both out as the flipped view the scroll scrolls, and
  the controller only calls its `show(_:width:horizontalInset:)`. The text keeps exactly the
  characters the file had, so nothing about the brand can be selected, copied or read aloud, and
  no snapshot of the corpus moved: the renderer still knows nothing about a brand. Reserving the
  room with an empty tall paragraph was tried first and rejected: a trailing newline makes
  TextKit add an extra line fragment that doubles the reserve, so 99 points became 198.
- **Air is measured from the last line, not from the text view's edge.** The panel's 22-point
  bottom inset is the panel's; the seal's 40 points of air are its own, so the seal starts one
  inset above the text view's bottom edge, and the scroll ends where the seal's 24-point margin
  ends. That arithmetic is `PreviewDocumentLayout`, which `PreviewDocumentView` applies and a
  test holds, so the Xcode target sets no frame of its own.
- **The end of the text is the text view's own frame.** A TextKit 2 text view sizes itself to
  its text plus its insets, and refines that height as it lays out regions it had only
  estimated, so `PreviewDocumentView` places the seal again whenever the text view's frame changes.
  Asking the text view's `layoutManager` for the used rect was tried first and rejected: that
  one read switches the view to TextKit 1 for good, losing D-006's lazy layout and the code
  block, front matter and table decorations drawn from `textLayoutManager`. A test lays out a
  preview in a window and requires it to still be TextKit 2.
- **The artwork ships as vector PDFs in `Brand/`** at 24 points tall (36 wide), the two colours
  the canon draws the wordmark in: `#272727` on a light surface, `#e2e2e2` on a dark one, and
  amber `#f9be4a` for the line. `SealArtwork` rasterises each variant once per appearance and
  per display scale and keeps the bitmap: a preview scrolls, and scrolling repaints.
- **The seal is mounted after the text's first paint.** `PreviewDocumentView`, the view the
  extension scrolls and the budget test drives, asks for its signature only once the text has
  been drawn: `PreviewTextView.afterNextDraw` fires during that draw and the view mounts the
  seal on the next turn of the main queue. Only the current appearance's logo is rasterised,
  drawn once from the PDF page straight into a bitmap, once per process and display scale.
- **The seal lands on whole pixels.** Its centre is snapped to the display's pixel grid inside
  the seal view, which draws again when the panel moves to a display of another scale, and its
  top is rounded to a whole point where `PreviewDocumentView` lays it out after a text whose
  height is fractional: a whole point is a whole pixel at 1x and at 2x, whatever display the
  panel moves to, so neither axis resamples the logo's bitmap or blurs the AccentLine.
- **The anatomy is constants.** The 40, 24, 8, 3 and 24 points and the amber are fixed values of
  `PreviewSeal`, not options: another variant of the plan is a change of those constants.
- **The document is as wide as the clip view, not the panel.** A legacy scroller takes its
  width from the clip view, so the text, the seal and the scroll follow the clip view's width
  and are laid out again when it changes: the seal stays centred in what is visible.
- **Nothing is recoloured for Increase Contrast.** Both canon colours sit past 12:1 on the
  surface they belong to, and §2.9 makes the logo and the line decorative: VoiceOver skips
  them, and WCAG's 3:1 for graphics does not apply to a mark that carries no information.
- **`Brand/` is optional in `project.yml`**, and `SealArtwork(brandFolder:)` reads whatever
  the bundle's copy of it carries. A fork deletes the folder: the project generates, the app
  builds, and every preview is drawn without a seal, because `PreviewSignature` does not exist
  without artwork. A test points the lookup at a folder with no logo and holds that nothing is
  reserved or painted. The extension copies the folder with a script phase that skips a missing
  input, not as a folder resource: XcodeGen's `optional: true` lets the project generate, but
  still writes a reference Xcode fails to copy. `app.yml` generates and builds a copy of the
  tree without `Brand/`, which runs that promise instead of describing it. `BrandAssetTests` holds the folder's
  contents and the vector-ness of the PDFs, and `app.yml` fails if the built extension stops
  carrying the files. Every check of the artwork skips, saying why, in a tree without `Brand/`,
  and fails in a tree that has the folder but not the files.
- **The seal is drawn always.** There is no setting yet: D-013 explains why the switch waits
  for F4.

### Consequences

- Snapshot tests record the seal in light and dark at 1x and 2x, and a measured test reads the
  recorded pixels to hold the logo to rows 40 to 64 and the AccentLine to rows 72 to 75, so the
  picture is checked where it is drawn and not only where it was meant to go.
  `SignatureBudgetTests` drives `PreviewDocumentView` with the seal and without it in the same
  test, building each document from nothing. The text's first paint runs the same code with the
  seal and without it, and the test holds that the seal is not even asked for until that paint is
  over, so the seal adds nothing to it; timing that paint twice and subtracting gated only a
  shared CI runner's noise, 0.8 to 2.8 ms between two runs of identical code. What is timed is
  the seal's whole work — the mount step, called where the deferral calls it, and the seal's
  paint. Every signed run builds a new `SealArtwork` inside that mount, so every gated
  sample reads both PDFs and rasterises the logo from no cache inside the clock, and a slow read
  or a slow `rasterise` fails the test. A production process shares one artwork and its rasters
  across previews; the bench deliberately does not reuse it. After one warm-up run of each, the
  fastest run of each is compared, because a machine only ever slows a paint down. What the
  seal's mount and paint add after the text's paint must stay within a millisecond. The mount is called directly rather than waited for across a turn of the main
  queue, so that hop is not part of the number: it measured the runner's scheduler, not this
  product, and on a shared CI runner it alone sometimes cost more than the whole budget.
- Measured on an Apple silicon Mac: the text's first paint is unchanged within the test's noise
  (about 0.02 ms, either way), and reading, rasterising and painting the seal afterwards costs
  about 0.6 ms, 0.59 to 0.63 ms across runs. All of it is paid after the text has painted, so
  for a document shorter than the panel the seal appears that much after the text, below the
  last line, with no animation.
- A signed Quick Look process launch is not measured: it is not the seal's cost, and CI's ad hoc
  signature cannot launch one.
- A fork loses the brand and nothing else: no code path of the renderer depends on it.

### Alternatives considered

- **Appending the seal to `RenderedPreview.text`:** the seal would be text a person can select,
  copy and hear, and every corpus snapshot would move. Rejected.
- **A fixed footer pinned to the bottom of the panel:** it would sit on top of the document
  while reading, which §2.9 rules out. Rejected.
- **Drawing the PDF on every paint instead of rasterising it:** cheap to write, and it would be
  paid again on every frame of every scroll. Rejected.

## D-013: The signature has no switch until the app and the extension can share one

Status: Accepted · Date: 2026-12-13 · Decided by the supervisor (option B)

### Context

Plan §2.9 gives the signature a checkbox, "Show the Arcasiles signature", on by default and
stored in the App Group, so a person sharing a screen or recording can turn it off. D-012 ships
the seal itself.

A setting is written by the app and read by the Quick Look extension, which are two processes.
Measured on this machine:

- The only way to share one setting between them is `com.apple.security.application-groups` on
  both bundles. Inside the sandbox and without that key, `UserDefaults(suiteName:)` answers nil
  for the group's domain, whatever the app wrote there.
- With the key declared, `xcodebuild` refuses to build any configuration: *"requires a
  provisioning profile. Enable development signing and select a provisioning profile"*, for the
  app and for the extension. This Mac has no code-signing identity at all.
- That build status is the one `README` documents and D-004 relies on: an ad hoc signature and
  no Apple Developer account, so anyone who clones the repository can build it and see a preview.

CI survives the key only because `app.yml` passes `CODE_SIGNING_ALLOWED=NO`, which compiles the
bundles but produces an extension Quick Look will not load: a contributor could build and never
preview anything.

So a working switch and a buildable repository are, today, mutually exclusive: the switch needs
an entitlement that needs a signing team.

### Decision

The seal ships always on: every build that carries `Brand/` draws it, and no code reads a
setting. No bundle declares the App Group entitlement, so the ad hoc build in `README` and D-004
keeps working and the brand is in the first install.

The switch and the entitlement land together with F4, which already owns the app's preferences
and the onboarding, and with the signing step that gives them a team to sign with. Until then,
nothing in the product offers a control that cannot take effect.

### Consequences

- A preview carries the signature from the first version people install. Turning it off is F4's,
  together with the rest of the preferences: F4 adds the setting, the App Group entitlement and
  the signing that lets both bundles share it, and the preview reads it where it asks for a
  `PreviewSignature`.
- `PreviewSealView` takes its signature from the caller, so a preview that is told to draw none
  (a build without `Brand/`, D-012) already draws none: the plumbing is proved by tests, and only
  the transport from the app is missing.
- The repository keeps building and running with an ad hoc signature, which is the property that
  makes an Apache-2.0 previewer worth reading and improving.

### Alternatives considered

- **Declare the group now (plan §2.9 as written).** The switch works in every signed install,
  including today's ad hoc one, and costs the no-account build: `xcodebuild` fails without a
  provisioning profile, `README` has to say that running a preview needs an Apple account, and a
  fork can compile but not run. Rejected: the product's openness is worth more than the switch
  arriving a phase early.
- **The group in the Release configuration only.** Debug keeps the ad hoc build and Release
  carries the group, so the switch works where the product ships and is inert in every
  development build. Rejected: a preference that behaves differently in Debug than in Release is
  a trap for the next person, and it still needs a team to build Release.
