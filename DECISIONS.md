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

Status: Superseded by D-015 for rules 2, 3 and 5 · Date: 2026-12-13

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

Status: Superseded in part by D-022 · Date: 2026-12-13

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

Status: Accepted · Date: 2026-12-13 · Placement and mounting superseded by D-033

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
## D-014: The grammars are fetched at pinned commits, never committed

Status: Accepted · Date: 2026-12-13

### Context

Thirty-nine tree-sitter grammars compile into the extension. Their generated `parser.c`
files total 343 MB of table code. Committing that would make every clone and every diff
unreadable, and a vendored binary blob would make the repository's licence story a promise
nobody can check.

### Decision

`Grammars/grammars.json` pins each grammar to a commit (or, for Swift, to a release tarball
whose SHA-256 is recorded), names where inside the repository its `src/` and its highlight
query live, and names the runtime those parsers are compiled against.
`Sources/VendorGrammars/` — `swift run vendor-grammars` — fetches them into
`Grammars/vendor/`, which is ignored by git,
and writes three generated files: the C registry, the C string table of highlight queries,
and the provenance table. `Grammars/registry.c` is committed and is the empty registry, so a
clone that has not fetched anything still builds, still tests, and paints every language as
monospaced text.

Queries are compiled into the binary rather than read from a file at preview time: a
Quick Look extension runs in a sandbox, and a preview must not depend on a resource bundle
the host could fail to carry.

### Consequences

- `swift run vendor-grammars` is a required step before the extension is useful, and
  the `app` workflow runs it. The `ai-eng` gate does not need it: without grammars, the
  grammar-dependent tests are skipped rather than failed, which is why they are written as
  conditional suites.
- A grammar version is written in exactly one place. `Tests/ProjectRulesTests` compares the
  manifest with the Swift catalogue in both directions and compares the runtime pin with
  `Package.resolved`, so a parser cannot be compiled against a header of another version.
- The licence of every grammar travels with the fetch (`Grammars/licenses/<name>/LICENSE.txt`),
  its merged query is written to `Grammars/queries/vendored/<name>.scm` for a reader, and the
  table that names every commit is `Grammars/GRAMMARS.md`. `Grammars/vendor/` holds only what
  a compiler reads, so the C target has nothing in it SwiftPM has to be told to ignore.

### Alternatives considered

- **Commit the generated parsers:** 343 MB of C in the repository, and a diff nobody can
  review. Rejected.
- **A prebuilt XCFramework** (the plan's first sketch): a binary in the repository that nobody
  can rebuild from source, in a project whose promise is that you can read what runs.
  Rejected.
- **A SwiftPM build plug-in that fetches during the build:** it runs inside a sandbox, and
  Xcode refuses the network without an approval a person must give. Rejected.

## D-015: Plan §2.7 rules 2, 3 and 5 are enforced now, on the binary and in the tests

Status: Accepted · Date: 2026-12-13

### Context

D-005 deferred these to the phase that would need them. F2 is that phase: it draws code from
a grammar and it shows `.env` files.

### Decision

- **Rule 2, no web engine:** the guarantee is the `otool -L` step in
  `.github/workflows/app.yml`, run on the built extension, which fails if WebKit or
  JavaScriptCore appear. `ArchitectureRuleTests` also fails on the import in any module or
  entry point, but that is a tripwire, not the guarantee: it reads source text and cannot see
  what a dependency linked in.
- **Rule 3, no network:** the guarantee is the same job's `nm -u`, which fails on
  `NSURLSession`, `NSURLConnection` or the `nw_*` symbols in the built binary. The boundary
  rule's import list is the tripwire beside it.
- **Rule 5, `.env` values masked:** `PreviewCore.SecretMasker` replaces every value, and
  `TextPreview.withValuesHidden` is the step the preview pipeline calls before anything else
  reads the text, so a secret never reaches the highlighter, the renderer, or a log.
- **Rule 4** (nothing from the file is interpreted) stays by construction and its test
  arrives with the Markdown parser in F3; **rule 6** (fuzzing) arrives with the Markdown and
  type-detection parsers, as D-005 says.

### Consequences

- The extension's linked libraries and undefined symbols are part of the build's contract, not
  a paragraph in a document.
- Masking happens on the text, not on the drawing, so the value is absent from every
  representation the preview ever holds.

### Alternatives considered

- **Check the source only:** a dependency can bring a framework in without an `import` in this
  repository. Rejected on its own; the two checks are cheap and each catches what the other
  cannot.

## D-016: The extension claims the content types macOS measures, and declares none of its own

Status: Accepted · Date: 2026-12-13

### Context

Quick Look matches content types exactly; it does not look at a type's parents. A previewer
therefore has to name every type it answers to, and most of the interesting ones — `.rs`,
`.go`, `.kt`, `.svelte`, `.hcl` — have no declared type at all: LaunchServices mints a
dynamic `dyn.ah62…` identifier for them.

### Decision

`Sources/PreviewCore/ContentTypeCatalogue.swift` records what macOS 26.6.2 assigns to every
extension this product cares about, measured with `UTType(filenameExtension:)`, and the
extension claims those identifiers plus `public.data` (what an extensionless file such as
`Dockerfile` is typed as). It declares **no** exported types of its own. The host app imports the
types another application declares — TOML, TypeScript, INI, SQL, Protocol Buffers, the GLSL type
`.fs` carries for F#, and the Xcode project and build files read as INI, plist and XML — so those
names resolve on a Mac that does not have Xcode. `ContentTypeCatalogue.importedTypeExtensions` is
that list, and `TypeClaimParityTests` holds the plist to it.

### Consequences

- Installing the app changes no file's type on the machine, so removing it leaves nothing
  behind. LaunchServices does not clean up an exported declaration after an app is deleted,
  which the plan's own spike ran into.
- The measurement is committed as data, and a test re-measures the types macOS itself declares
  so a system release that renames one turns a test red instead of silently unpainting a
  language. Dynamic identifiers are not re-measured: they depend on which applications are
  installed.
- `.fs` is F# here and is typed as a GLSL fragment shader by an editor's declaration. Claiming
  that type is what makes F# reachable at all, so a GLSL shader saved as `.fs` is painted as
  F#. Only `.frag` files stay on the plain-text path.

### Alternatives considered

- **Export our own `com.arcasiles.spacebar.*` types:** it renames the file type of every
  matching file on the machine, wins or loses against the system's own preference with no
  documented rule, and outlives the app. Rejected; the dynamic identifiers reach the same
  files without touching anything.

## D-017: The colouring budget is measured, and the colour cap is enforced

Status: Superseded in part by D-029 · Date: 2026-12-13

### Context

Plan §2.6 set a budget it could not yet check: "first paint of a 100 KB file ≤ 50 ms
(tree-sitter is measured in F2)". F2 measured it, on this repository's own Swift sources —
many distinct files, the way a real hundred-kilobyte file is made of many declarations.

### Decision

The measured path is **the first paint, end to end**: the file becomes tokens (parse, query,
predicate resolution, normalisation) and the tokens become the oversized attributed string the
text view draws. On this machine (macOS 26.6.2, Apple silicon, release build) three numbers belong
together, and the budget is the first of them:

| 100 KB of Swift | Measured |
| --- | --- |
| typical source — this repository's own files, warmed | ≈ 46 ms |
| a deliberately token-dense file — one small sample repeated | ≈ 66 ms |
| the first call of a fresh process, which compiles the grammar's query | ≈ 135 ms |

**The fifty-millisecond budget covers typical source**, which is what a file somebody opens
looks like, and the test asserts it on that corpus. A token-dense file of the same size takes
about two thirds longer, because the captures a query yields grow with the operator and bracket
density of the code rather than with its size. The first call of a session pays the query
compilation once per grammar and never again; that is a start-up cost, not a per-file one, and it
is why `SourceHighlighter` caches a compiled query per process.

The measured warm figure was 43 ms when the test was written and reads 46 ms now that the corpus
grew with the Markdown phase's Swift. The test asserts 50 ms. The attribute application is measured with the tokenisation because a criterion about
what a person sees cannot stop at the parser — that was a recorded decision in review, and
`Tests/PreviewRenderingTests/PaintingBudgetTests.swift` is where it now lives. Keeping the spans
that nest inside one another, which is what makes an interpolation inside a string read as code,
costs nothing measurable: 44 ms with them against 43.5 without.

The snapshot that proves what is painted is the painted string itself, in both appearances: one
line per run of characters, with the colour the system resolved, the font, and the truncation
band. A snapshot built from the tokens would have missed every defect in how attributes are
applied, which is where the last one was found.

A debug build of the same C is about twenty-five times slower, so the test asserts a looser
number there and the `app` workflow runs the whole suite with `-c release`; that is the run that
proves the criterion.

The plan's other limit becomes enforced rather than documented: past `highlightedBytes`
(256 KiB) the preview shows monospaced text instead of asking a grammar to walk a quarter of
a megabyte, which bounds the worst case a view can pay for.

### Consequences

- The budget has a number from this machine and a test that fails when it regresses, in both
  configurations.
- A synthetic corpus (one sample repeated byte for byte) drives several grammars into
  quadratic parses and is not what the budget is measured on: that would measure the grammar's
  tolerance for degenerate input, not this product's cost.
- Protocol Buffers has a maintained grammar upstream whose published `parser.c` and header are
  out of step with the 0.25 runtime; since D-027 the vendoring tool regenerates the parser from
  `grammar.js`, and `.proto` files are coloured. INI got its own grammar in D-027 as well. Visual
  Basic, environment files and lock files are planned too, and are previewed as text because
  they have no grammar at all.

### Alternatives considered

- **Highlight only the visible range:** the honest fix for a very large file, and it needs the
  asynchronous re-highlighting that belongs with the app's own window in F4. Deferred.
- **Change the plan's 50 ms to 60 ms and move on:** it would have been a number chosen to fit
  the measurement. Measuring on realistic input first was the way to learn the estimate was
  only 15% off.

## D-018: The extension ships at 75 MiB, and the language list is 59.6 MiB of parse tables

Status: Accepted · Date: 2026-12-13

### Context

Plan §2.6 set the extension's size at "≤ 25 MB with all the grammars", to be measured in F2, and
that budget was for the whole extension. F2 measured the code engine on its own at **64 MiB**:
the thirty-seven grammars, the registry that names them, and the compiled Swift that calls them.
The Markdown phase's dependencies (swift-markdown, cmark and SwiftMath with its font bundle) then
joined them in the same bundle, and the `app` workflow measured what ships at **74 MiB**, the
figure it prints in the step summary on every run, against the 80 MiB guard. D-027 then added
INI and Protocol Buffers: with thirty-nine grammars the bundle measures **75 MiB**, built the
way the `app` workflow builds it, and the tables below are unchanged because both are small.

The sizes measured here are in mebibytes: `du -sm` prints the bundle in them, and the bytes
`size -m` reports are divided by 1 MiB to sit beside it. Where it goes, the twelve heaviest
grammars. The measurement is taken on this tree over each grammar's compiled sources: the
thirty-seven of them were 59.5 MiB of `__const` in all, and the thirty-nine are 59.6 MiB. The
optimization level does not change those bytes, because they are data:

| Grammar | Table size | | Grammar | Table size |
| --- | --- | --- | --- | --- |
| sql | 12.7 MiB | | cpp | 3.1 MiB |
| fsharp | 11.3 MiB | | ruby | 1.9 MiB |
| c-sharp | 6.8 MiB | | tsx | 1.3 MiB |
| objc | 4.9 MiB | | typescript | 1.3 MiB |
| kotlin | 3.7 MiB | | elixir | 1.2 MiB |
| swift | 3.2 MiB | | bash | 1.1 MiB |

### Decision

Ship every grammar, record the measured size, and hold the budget at the measured
size plus a margin — the bundle at 75 MiB, the guard at 80 MiB — so the CI step fails when the
set grows rather than in Finder.

**The measured size replaces the plan's 25 MB estimate.** The plan's number was written before
any grammar was compiled, and F2's pass criterion is that the size is measured and recorded, not
that it lands on the estimate. If size ever matters more than the language list, the lever is to
drop the heaviest grammars the table names, and that is not done today.

### Consequences

- The extension is the size of QLMarkdown's whole application, for a fraction of its
  dependencies: no web engine, no JavaScript, no network.
- The plan's 25 MB was a budget for the whole extension and the extension measures 75 MiB: this
  decision records what the language list costs and holds a guard above it, rather than meeting
  the plan's estimate.
- The measured size is printed in the `app` workflow's step summary on every run, so the
  number is always a fact of the build rather than a figure in a document.

### Alternatives considered

- **Compress the tables and decompress at load:** a tree-sitter language is a struct of
  pointers into static const data, and rebuilding that at launch is a parser patch nobody
  would maintain. Rejected.
- **One shared dylib per grammar inside the appex, loaded on demand:** the bytes are the same
  bytes in the same bundle. Rejected.
- **Swap the SQL grammar for a smaller one:** the alternatives are older, less accurate and
  do not publish a generated parser that compiles against this runtime. Rejected for now; it
  is the first thing to revisit if the extension's size is ever a problem.

## D-019: A file type is claimed only when the preview is the better one

Status: Superseded in part by D-023, narrowed by D-028 · Date: 2026-12-13

### Context

D-016 claimed a content type for every language in the catalogue. Review found the consequence:
a language with no grammar is drawn as monospaced text, and claiming its type takes the file
away from a preview that already draws it better. macOS shows a comma-separated file as a
table; this product would have shown it as grey text.

### Decision

A language contributes claims only when it has a tree-sitter grammar, or when it is one of the
named exceptions in `ContentTypeCatalogue.claimsWithoutGrammar` — `.env`, INI, lock files,
Protocol Buffers, Visual Basic and the plain-text dotfiles (INI and Protocol Buffers left the
set in D-027, when they got grammars) — each because macOS previews nothing
for it and two because they are what the masking promise is about. The set went from 115 claimed
types to 102. CSV, TSV, patch files, CMake, Gradle, solutions, Erlang, Haskell, OCaml, Clojure
and Scala claim no type of their own and, since D-023, are not in the catalogue either: a file of
theirs that arrives through `public.data` is shown as plain text, like any file no language
claims.

The environment file needed a second mechanism: `.env.local` is typed by its last suffix rather
than by `.env`, so the six suffix types (`local`, `development`, `production`, `test`, `example`,
`sample`) are claimed by `Language.claimedTypeIdentifiers` and the *name* still decides that the
file is an environment file and gets masked. `.envrc` is now one of those names, and it is no
longer classified as INI: a direnv file is a list of `export` assignments with values in it.

`.env.template` remains unreachable, and this is the same wall `.ts` hits: macOS gives the
`template` suffix to Apple's Pages document type. Claiming it would intercept Pages documents,
and an exported type loses to a declared one, so the honest outcome is to leave the suffix
alone and say so.

### Consequences

- The claim list, the plist and the catalogue are still compared by tests; what changed is which
  languages are allowed to contribute.
- A future grammar-less language cannot quietly start claiming: the rule is a test, and the
  exception list is a named constant with a reason per entry.

## D-020: The lock-file suffixes whose type nothing else owns are claimed

Status: Accepted · Date: 2026-12-13

### Context

D-019 left five names in the catalogue unable to reach the preview, because a file is typed by
its last suffix and no language claimed `.sum`, `.work`, `.resolved`, `.mod` or `.inc`. That is
a promise the documentation made and the code could not keep: `go.sum` is Go's lock file and
`Package.resolved` is SwiftPM's, and a lock file is the one thing this product exists for that
a person opens without an editor.

### Decision

Claim the suffixes nothing else wants and drop the names that would cost someone else their
preview:

- **Claimed:** `.sum` (`go.sum`), `.work` (`go.work`, `go.work.sum`) and `.resolved`
  (`Package.resolved`), each on the language whose file it is.
- **Dropped from the catalogue:** `go.mod` (`.mod` belongs to Fortran modules and tracker
  music) and `Makefile.inc` (`.inc` belongs to assembler and PHP includes). Those files keep
  the system preview, and the name lists stop claiming otherwise.

### Consequences

- 105 content types are claimed; the plist, the catalogue and the tests agree.
- The rule D-019 set still governs: a type is claimed for a language with a grammar, or for one
  of the named non-grammar exceptions, and only where macOS has nothing better to show.

### Alternatives considered

- **Claim `.mod` and `.inc` too:** it reaches `go.mod`, and takes every Fortran module and
  tracker module away from whatever previews them today. Rejected.
- **Leave all five unreachable and document it:** it would have been honest, and it would have
  left Go's and SwiftPM's lock files unpainted for no benefit to anyone else. Rejected.

## D-021: A preview degrades instead of waiting, and reads the two encodings Windows writes

Status: Accepted · Date: 2026-12-13

### Context

Review found two ways a promised file could reach the extension and get nothing useful, and one
way a preview could stop being a glance.

- Parsing had a size cap but no time cap. Some grammars parse certain repeated shapes
  quadratically — a generated file, a templated document, a dump — and a file well inside the
  256 KiB colour budget can still take seconds, on the main actor, before Quick Look draws
  anything.
- A NUL byte is what declines a binary, and every character of a UTF-16 file has one. Windows
  PowerShell 5.1 writes `.ps1` and `.psm1` as UTF-16LE with a byte-order mark by default, so a
  script from a Windows machine was claimed by the extension and then declined as binary.

### Decision

- **A parse has a deadline of one second.** A hundred kilobytes of ordinary code parses in about
  twenty milliseconds, so a second is two orders of magnitude past the normal case and anything
  slower is a shape the grammar cannot handle. When the deadline is missed the file is painted
  monospaced, the same fallback the colour cap already gives an oversized file.
- **A byte-order mark is read before the NUL sniff.** `FF FE` and `FE FF` decode as UTF-16 within
  the same 1 MiB reading budget. A UTF-16 file with no mark stays declined, and every file
  without a mark keeps the rule it had.
- **Dotfiles are `public.data`.** Measured with a real file, not assumed: a `.gitignore` has no
  extension, so the dynamic types the catalogue claimed for `gitignore`, `bashrc` and friends
  could never have matched it. Those extension claims are gone; the names stay, because a name
  is what reaches the language.

### Consequences

- A preview either arrives quickly or arrives in monospaced text; it never waits on a grammar.
- The encodings the product reads are UTF-8 and UTF-16 with a mark. Anything else with a NUL in
  it is still declined, and the README says so.
- 98 content types were claimed when this landed, down from 105, because seven decorative
  extension claims were the only thing standing between the catalogue and the truth about
  dotfiles. The plist carries 111 in all: those 98 for code, and the 13 Markdown types that
  `MarkdownTypeClaimTests` holds. `TypeClaimParityTests` holds the plist to the catalogue.

## D-022: A Markdown code block can be coloured now that the highlighter is here

Status: Accepted · Date: 2026-12-13

### Context

D-010 left a fenced code block inside Markdown in monospace, because the highlighter it should
use belonged to F2. F2 has landed: a fence carries an info string (`swift`, `yaml`, `tsx`), the
catalogue can answer which language that is, and the highlighter can colour the block.

### Decision

Wire it in the Markdown renderer as its own change rather than inside the code engine's. The
work is small but its blast radius is not: it changes the painted output of every Markdown
sample that contains a fence, which means re-recording the whole Markdown snapshot corpus and
reading each one, and it needs the info string to survive parsing into `MarkdownDocument`.

### Consequences

- Until then a fenced block is drawn in the same monospace D-010 chose, which is a plain
  preview rather than a wrong one.
- When it lands, the fence's language comes from the same catalogue the code preview uses, so a
  `swift` block and a `sample.swift` file are coloured by one grammar and one theme.

### Alternatives considered

- **Do it here:** the code engine's pass criteria do not include it, and it would have turned a
  rebase into a rewrite of another phase's snapshot corpus. Deferred.

## D-027: INI gets a grammar, Protocol Buffers gets a regenerated one, and the notices ship with the app

Status: Accepted · Date: 2026-12-14

### Context

Three review findings, each about a promise the product made and did not keep. INI and Protocol
Buffers are named in the plan's language list, and both were drawn monospaced; the Protocol
Buffers grammar's published `parser.c` and its published header disagree, so nothing compiled
them against this runtime. The 39 grammars' licences were fetched into a git-ignored folder and
never reached the app, so a built bundle shipped MIT and Apache-2.0 object code without their
notices. And a binary property list — most plists on a Mac — was declined for its NUL bytes
even though the plist type is one the extension claims.

### Decision

- **INI** comes from `justinmk/tree-sitter-ini`.
- **Protocol Buffers** comes from `mitchellh/tree-sitter-proto` at a pinned commit, and
  `grammars.json` marks it `generate: true`: the fetch checks the commit out and regenerates
  `parser.c` from `grammar.js` with the tree-sitter CLI pinned at 0.25.10, because the
  committed parser predates the runtime and no header of ours can make it compile. The output
  is pinned as well as the CLI: `grammars.json` records the SHA-256 of the generated
  `src/parser.c` and `src/tree_sitter/parser.h`, and the fetch fails, naming both digests, when
  a regeneration writes anything else.
- **The notices** are one generated file, `Grammars/THIRD_PARTY_LICENSES`: every grammar's name,
  commit, licence and the licence's own text, and the same for the tree-sitter runtime (MIT)
  and the SwiftTreeSitter binding (BSD-3-Clause) the grammars run on, at the versions
  `Package.resolved` pins and with the licence read from SwiftPM's checkout. It is written by
  `swift run vendor-grammars`, which stops when a checkout is missing rather than drop a
  licence, and copied into both bundles by `project.yml`. Tests hold it to the manifest and to
  `Package.resolved`, and the `app` workflow requires a non-empty copy in each built bundle.
- **A binary property list is decoded, not declined**: `bplist00` input is read within the same
  budget and re-serialised as XML before it is drawn, so the preview a person gets is the one
  they had, and better.

### Consequences

- Two more grammars compile in: 39 in all, and the bundle grows by their tables.
- `swift run vendor-grammars` now needs `npx` for the one grammar it regenerates; the CLI is
  pinned by version in the vendor tool.
- The notices file is committed and carried by the app and the extension, which is what MIT,
  Apache-2.0 and BSD-3-Clause ask for.
- A binary plist is previewed as text; a corrupted one is still declined.

## D-023: The catalogue names only the languages the plan promises

Status: Accepted · Date: 2026-12-13

### Context

D-019 stopped grammar-less languages from claiming content types, which left ten of them —
CMake, solutions, CSV, patches, Gradle, Erlang, Haskell, OCaml, Clojure and Scala — in the
catalogue with no way to change what a reader sees. Their extensions are claimed by nothing, so
those files never reach the extension; when one arrives through `public.data` it is drawn as
monospaced text, which is exactly what a file with no language gets. `Language.displayName` was
the only thing a name gave them, and nothing outside a test read it.

### Decision

Remove the ten languages, the rows of the measured type table that only they used, and
`Language.displayName`. The grammar-less languages that stay are the ones the plan names:
Visual Basic, environment files, lock files and plain text (INI and Protocol Buffers were among
them until D-027 gave both a grammar). The catalogue names forty-eight languages, forty-four of
them coloured.

### Consequences

- The claimed content types do not change: none of the ten claimed one.
- A `CMakeLists.txt` or a `.hs` file that reaches the preview is drawn as monospaced text, as
  before.
- A language returns when it has a grammar to colour it, as an entry in the catalogue and in
  `Grammars/grammars.json` together.

### Alternatives considered

- **Keep them for a future language label:** nothing draws a language's name today, and a list
  kept for a feature nobody has planned is one more list to keep in step. Rejected.

## D-024: A `.cfg` is read as INI and still arrives as `public.toml`

Status: Accepted · Date: 2026-12-13

### Context

A `.cfg` such as Python's `setup.cfg` is INI, and colouring it with the TOML grammar painted
its values as errors. macOS gives `.cfg` the type `public.toml`, but only because Xcode declares
that type with a `cfg` tag; the system's own type bundle does not. Dropping the tag from this
product's import would leave a `.cfg` on a Mac without Xcode with a dynamic type that the
extension does not claim, so Quick Look would never ask it for a preview.

### Decision

The INI language owns the `cfg` extension, and the host app keeps importing `public.toml` with
the `cfg` tag. The tag decides which type name macOS gives the file; the extension decides which
language paints it. The dynamic identifier a Mac with no declaration at all would mint for `cfg`
is not claimed yet: it cannot be measured on a machine with Xcode, because Xcode's declaration
is what this Mac answers with, and the LaunchServices call that mints a dynamic identifier is
not public. The clean-Mac check in F5 measures it and adds it to the INI language's
`claimedTypeIdentifiers`.

### Consequences

- A `setup.cfg` is previewed as INI text, with or without Xcode installed.
- Importing the tag repeats what Xcode already says about `.cfg`; it adds no new claim of its
  own to LaunchServices.
- Until F5, the import is the only path for `.cfg` on a Mac without Xcode.
- The same holds for every type Xcode declares that a claimed language needs: SQL, Protocol
  Buffers, the GLSL type `.fs` carries for F#, and the Xcode project files. Each is imported,
  and a type macOS declares itself is not; `ContentTypeTests` reads the system's type bundle
  and fails when a claimed type is on the wrong side of that line.

### Alternatives considered

- **Drop the tag from the import:** keeps this product from repeating Xcode's word on `.cfg`,
  but leaves the file unpreviewed wherever Xcode is missing. Rejected.
- **Compute the dynamic identifier now:** a value nobody measured is a guess in a table that
  only holds measurements. Deferred to F5.

## D-025: The script and the style inside a page are coloured in their own language

Status: Accepted · Date: 2026-12-13

### Context

HTML, Razor and Astro share the HTML grammar, and Vue and Svelte have grammars of their own,
but in all five the code inside a `<script>` or a `<style>` is one opaque run of text to the
grammar that parses the page. Review found the consequence in the snapshots: the TypeScript of
a Vue or Svelte component, which is most of the file, was drawn without colour.

### Decision

The highlighter runs a second query over the page, the injection query, which names the ranges
written in another language. Each range is parsed by that language's grammar and its spans are
shifted into the page's coordinates and painted over the page's. The queries are the project's
own, in `Grammars/queries/injections/`, compiled into the binary beside the highlight queries:

- HTML, Razor and Astro: a `<script>` is JavaScript and a `<style>` is CSS.
- Vue and Svelte: a `<script>` is TypeScript and a `<style>` is SCSS, whatever its `lang` says.
  Each is a superset of the other choice, and a query cannot ask for an element *without* a
  `lang` attribute.

The upstream Vue and Svelte injection queries are not used. They rely on Neovim predicates
(`lua-match?`, `gsub!`, `offset!`) that this runtime does not evaluate, and an unevaluated
predicate lets its pattern match everything: every attribute value would have been painted as
JavaScript.

### Consequences

- An injection names a language this build may not carry; such a range keeps the page's colours
  and nothing fails.
- One level deep: the script's own injections (a template literal of HTML inside it) are not
  followed.
- Recorded limits, not oversights: an Astro component's `---` frontmatter is not coloured, and
  neither is a template expression — Astro's `{ ... }`, Vue's `{{ ... }}`, Svelte's `{ ... }`.
  To the grammar that reads each file they are text, not a node an injection query can name.
- A Razor file's `@code { ... }` and `@{ ... }` blocks are not coloured as C#, and an injection
  query cannot change that: it needs a Razor grammar. The HTML grammar reads a block's C#
  generics as markup — `IReadOnlyList<WordCount>` opens a `WordCount` element — so the block is
  split across text nodes and tags, and no node spans the C# for a query to hand to the C#
  grammar. Injecting each text fragment would colour C# cut at every `<`. A Razor grammar is a
  manifest entry and a language mapping, outside this change.
- Painting cost: a second parse over the script and the style. The painting budget is measured
  on Swift, which injects nothing, so it is unchanged.

### Alternatives considered

- **Vendor the grammars' own injection queries:** correct for HTML, wrong for Vue and Svelte
  for the predicate reason above. Rejected.
- **SwiftTreeSitter's layered parser (`SwiftTreeSitterLayer`):** built for an editor's
  incremental reparse, with a second library product to link. A preview parses once, so a loop
  over the injected ranges does the same job. Rejected.

## D-026: Credential files are masked like a `.env`

Status: Accepted · Date: 2026-12-13

### Context

The extension claims `public.data`, which is how every extensionless file and dotfile reaches
it. Before this change it claimed only Markdown types, so a credential file was never shown.
Now `~/.netrc`, `~/.aws/credentials` or `~/.ssh/id_ed25519` arrives as text, and `.npmrc` and
`.yarnrc` were read as INI, so a registry token was drawn in clear. The reason `.env` values are
masked — a preview is what somebody sees when they turn the screen around — holds for these
files too.

### Decision

A file is masked when its name or its first line says it holds secrets, and it is read as the
environment language, which has no grammar. The renderer is unchanged.

- By name: `.npmrc`, `.yarnrc`, `.yarnrc.yml`, `.netrc`, `.pgpass`, `.pypirc` and
  `.git-credentials`, through `LanguageCatalog.isEnvironmentFileName`, the seam `.env` uses.
- By name and folder: `credentials` and `config` only inside `.aws`. On their own those two
  words name ordinary files, so the reader passes the folder the file sits in.
- By content: text that opens with `-----BEGIN `, past a byte-order mark a Windows editor may
  have written, is a PEM file — a private key needs no telling name.

Where a secret starts is a property of the file, not of the line, so it is not guessed. The
reader gives each preview a `SecretLayout` — from the PEM opening line, else from the credential
file's entry in `LanguageCatalog.credentialLayouts`, else `environment` for any other environment
file — and `SecretMasker` applies the one rule for that layout. No file name is matched inside the
masker, and a new credential file is one entry in that table.

A comment is the one place the two kinds of file differ. In an environment file a `#` line is a
note a person wrote, and it stays readable. In a credential file it is very often a token
somebody rotated and kept — `# //registry.npmjs.org/:_authToken=…`, `#db.example.com:5432:…` — so
a comment there is masked by the same rule as a live line, and `environment` is a layout of its
own rather than an option on `assignments`.

| Layout | Files | What stays | What goes |
| --- | --- | --- | --- |
| `environment` | `.env` and its variants | the key up to the first `=` or `:`; a `#` line stays readable as prose | everything after the separator on a live line |
| `assignments` | `.npmrc`, `.yarnrc.yml`, `.pgpass`, `.pypirc`, `.git-credentials`, `.aws/credentials`, `.aws/config` | the key up to the first `=` or `:` — `//registry.npmjs.org/:`, `npmAuthToken:`, `host:`, `https:`, `key =`, and a comment's `#` and key | everything after it, on a comment line as well as a live one |
| `keyThenValue` | `.yarnrc` (Yarn 1), which writes `key value` | the first word, `_authToken` or `"//registry.npmjs.org/:_authToken"` | everything after the space that ends it; a line of one word goes whole |
| `wholeLines` | `.netrc`, which writes `machine host login user password secret` | blank lines | every other line, whole |
| `pemBlock` | any file whose text opens with `-----BEGIN ` | the `-----BEGIN …-----` and `-----END …-----` lines, and blank lines | every other line, whole |

The first separator is safe only where it comes before the secret. A Yarn 1 `.yarnrc` and a
`.netrc` put a space there instead, so under the `assignments` rule the first `=` or `:` would be
one inside the secret — the padding of a base64 `_auth`, a colon in a password — and everything
before it would be shown. That is why they have layouts of their own. Nothing is declined.

### Consequences

- An AWS `config` or `credentials` file loses its `[profile]` headers too: a line with no
  separator that is not an upper-case bare key is masked, which is the rule failing closed.
- A public certificate that opens with `-----BEGIN CERTIFICATE-----` has its body hidden as
  well. Hiding something public costs nothing; telling the two apart is not worth a rule.
- Cost: the mask is still one linear pass before highlighting, and it runs only for the files
  above. `PaintingBudgetTests` measures Swift, which is not masked, so it does not move. The
  number to watch is that pass measured on a 100 KB environment file, and it has to stay inside
  the first paint's 50 ms budget.

### Alternatives considered

- **Decline credential files:** Quick Look would then show its own card, which says nothing
  about which keys a project expects. Rejected.
- **Mask by matching secret-looking values anywhere:** a heuristic that misses a token it does
  not recognise. Rejected for a name-and-folder rule that fails closed.

## D-028: A web page keeps the system's rendered preview

Status: Accepted · Date: 2026-12-14

### Context

The catalogue claimed `public.html` and `public.xhtml`, the types `.html`, `.htm` and `.xhtml`
carry. Quick Look hands a claimed type to this previewer and to nobody else, so pressing space
on `index.html` in Finder drew the page's source where macOS had rendered the page itself.
D-019's rule — a file type is claimed only when the preview is the better one — answers it: a
rendered page is the better preview of a page. This is the one claim this change adds that takes
away something richer rather than replacing grey text with coloured text, so it narrows D-019
instead of contradicting it: the rule stays, and a web page is what the rule withholds.

### Decision

`ContentTypeCatalogue.withheldIdentifiers` names the types the product declines to claim, with
the reason beside them, and `claims(for:)` subtracts that set from every language's claims. So
the extension's `QLSupportedContentTypes` carries neither `public.html` nor `public.xhtml`, and
`.html`, `.htm` and `.xhtml` go back to the system's own preview. The set is the one place a
withheld type is recorded: no language withholds a claim of its own.

Only the claim is withheld. The HTML grammar stays, because the source of a page is still this
product's to colour wherever the page is part of another document: a raw HTML block in a
Markdown file is painted as source, an `html` fence is painted as source, and the markup Svelte,
Vue, Astro and Razor carry is HTML. A name ending in one of the three extensions still resolves
to the HTML language, so any path that does hand such a file over reads it correctly.

### Consequences

- The claim list drops from 111 types to 109, 96 of them for code, and the README's counts
  follow.
- `TypeClaimParityTests` holds the plist to the catalogue, so the two entries cannot come back
  by accident, and `ContentTypeTests` fails if either is claimed or if HTML loses its grammar.
- A page's source is no longer one keystroke away; opening it in an editor is. Rendering the
  page here would need a web engine, which the security rule this phase owes forbids on the
  binary.
- HTML inside another document is unaffected: that path never consults a content type.

### Alternatives considered

- **Claim HTML and render it:** a web engine in the extension, which D-015 forbids on the
  binary. Rejected.
- **Claim `.xhtml` and not `.html`:** an XHTML file is a page too, and the same trade applies to
  it, so both types are withheld. Rejected.

## D-029: The highlight queries are prepared when the extension loads, and the dense paint has its own budget

Status: Accepted · Date: 2026-12-15

### Context

F2's gate measured the first call of a fresh process at about 135-174 ms on a hundred kilobytes
of Swift: tree-sitter compiles each grammar's highlight query on its first use, and the Swift
query alone costs about 80 ms (`ts_query_new` analysis on the three-megabyte parse table). Warm
paint was 46 ms on typical source and 66 ms on a token-dense sample, against a 50 ms budget that
was measured on typical source only. The dense case was documented rather than held by a test,
and the cold query compilation stayed inside the first paint because `GrammarLibrary` only
compiled on demand.

### Decision

`GrammarLibrary.prepare(names:)` compiles and caches chosen highlight queries ahead of a preview,
and `PreviewRenderer.prepareForPreviews()` compiles the Swift query first, paints a tiny Swift
string once to prime AppKit and the parser, then compiles the rest of the vendored grammars one
at a time. The Quick Look extension starts it on a background queue when its view controller is
loaded, once per process. `GrammarLibrary` now compiles outside its lock and tracks in-flight
grammars with an `NSCondition`, so a preview that asks for a grammar while preparation is
compiling it waits for that one compile instead of starting a second. `GrammarLibrary.isPrepared`
exposes whether a query is cached for tests and diagnostics.

`PaintingBudgetTests` gains a token-dense 100 KB Swift corpus: `Tests/Fixtures/Samples/sample.swift`
repeated to fill the budget, measured after warm-up over twelve runs with a median and a p95
assertion. Its budget is 85 ms median and 110 ms p95 in release (twice those on CI; 2_400 / 3_000
ms in debug), which holds the measured 66 ms floor with room for a slower machine. The typical
corpus keeps its 50 ms budget untouched.

Measured on the F2 machine (macOS 26.6.2, Apple silicon, release, all 39 grammars), before ->
after: warm typical p50/p95 45.8/47.2 -> 45.7/46.7 ms; warm dense p50/p95 65.8/67.0 -> 65.7/66.1
ms; cold first call in a fresh process 161 ms typical / 174 ms dense -> 47 ms typical / 68 ms
dense after extension preparation, or 152 ms dense if the preview arrives while Swift is still
compiling. Preparation itself takes about 0.8 s of one background core for all grammars once per
process; the Swift query is ready in about 80 ms and the tiny warm-up adds about 27 ms.

### Consequences

- A preview that arrives after the extension has loaded finds its query compiled; one that races
  the load waits only for the compile already in flight, which is shorter than the old cold call
  and never runs twice.
- The dense corpus is now measured and held at its real floor instead of drifting silently; the
  typical 50 ms budget still governs what a person usually previews.
- The remaining cold cost is `ts_query_new`: tree-sitter 0.25 exposes no serialized compiled
  query, so the compiled form cannot be persisted across launches without patching the runtime.
- Preparing every vendored grammar costs about 0.8 s of background CPU per extension process and
  compiles queries for languages a person may never preview; it yields to a live preview because
  it runs one grammar at a time off the main thread.

### Alternatives considered

- **Compile all grammars in parallel at load:** measured 283 ms wall but saturated the cores; a
  preview that arrived during preparation took 200 ms instead of 173 ms. Rejected.
- **Persist compiled queries across launches:** no tree-sitter API serialises `TSQuery`, and
  patching a pinned third-party runtime is out of scope. Rejected.
- **Hold the dense corpus to 50 ms:** it cannot meet it without changing what the product paints;
  the honest floor is asserted instead. Rejected.

## D-030: F4 gives the host app the preference store, its own preview window and the seal switch

Status: Accepted · Date: 2026-12-15

### Context

F4 delivers the host app experience the plan promises: onboarding with a diagnosis of whether the
Quick Look extension is active, switched off, not registered or covered by another previewer;
the "Show the Arcasiles signature" preference, on by default and shared with the preview (D-013
deferred the switch to this phase); an own window for `.ts`, `.mts` and large files Quick Look
cannot deliver to the extension (plan §2.4); a Services entry with an assignable keyboard
shortcut; and the seal toggle wired into both render paths.

The App Group plan §2.9 names is not available on an ad hoc build. Measured on macOS 26.6.2:

- Xcode's signing step refuses `com.apple.security.application-groups` without a provisioning
  profile, and this repository has no Apple Developer account (D-013, D-004).
- Signing the entitlement ad hoc with `codesign` gets past Xcode's check, but macOS then routes
  reads through the group container and the process blocks indefinitely in `cfprefsd` waiting on
  the container; the built app hung at launch before its window existed. Apple requires a macOS
  group container identifier to begin with the team identifier, which an ad hoc signature does
  not have.

The catalogue must also keep refusing to claim `.ts` and `.mts` as Quick Look types
(`typescriptIsNotClaimable`), because macOS types them as MPEG-2 video; the app's own window
still has to colour them as TypeScript.

### Decision

- **Preferences.** A new `PreviewPreferences` module owns one key (`showsSignature`, default true)
  and the host app's own preference domain, `com.arcasiles.spacebar`, which is also the host's
  bundle identifier. The host app writes it with `UserDefaults(suiteName:)`; the sandboxed
  extension reads the same domain through the narrow exception
  `com.apple.security.temporary-exception.shared-preference.read-only`. Measured on macOS
  26.6.2, a sandboxed ad hoc app with that exception reads a value an unsandboxed app wrote to
  the domain, and Xcode's ad hoc signing accepts the exception with no provisioning profile.
  A process that cannot open the domain passes nil and gets standard defaults, where the
  signature stays on. `PreviewCanvasView.refreshSignature()` re-asks the caller's signature
  closure, so an open app window hides or mounts the seal immediately; the extension reads the
  preference when it mounts a preview's seal.
- **Rendering path shared by both entry points.** `PreviewContentLoader` reads, masks and parses
  a file once (`PreviewResolution`, `.show` or `.decline`) and names `.ts`/`.mts` as TypeScript
  for its caller; `PreviewCanvasView` owns the scroll view, TextKit document, signature mounting
  and relayout on width/appearance changes. `QuickLookExtension.PreviewViewController` shrinks to
  the loader and a canvas; `HostApp.PreviewWindowController` uses the same canvas and loader, with
  an AppKit window that takes focus into the text view, closes on Escape or ⌘W, and pages with
  Space and Shift-Space. The host app carries the same optional `Brand/` copy as the extension so
  its window draws the same seal, and `PreviewSignatureSource` reads the artwork once per process.
  `PreviewDocumentView.layout()` asks TextKit 2 to lay the text out again after the window has
  given the text view its height: without that, the first paint drew the decorations and the seal
  and no characters (caught by a bitmap test of the document's glyphs).
- **Diagnosis and fixes.** A new `ExtensionDiagnosis` module parses `pluginkit`'s table and reads
  each extension's `Info.plist` (`QLSupportedContentTypes`, names) as injectable data. Status is
  `.active`, `.disabled`, `.notRegistered`, or `.covered` when another enabled third-party
  extension claims any of the same content types; Apple's own extensions are excluded. The
  onboarding offers the one `pluginkit` invocation per state (`-e use -i`, `-e ignore -i`, `-a`)
  and opens the Login Items & Extensions or Keyboard Settings pane. `HostApp/Info.plist` declines
  to own the default for any file: it declares macOS's two video UTIs for `.ts`/`.mts` at
  `LSHandlerRank: Alternate`, and an `NSServices` entry (`previewWithArcasiles`) that Finder hands
  selected file URLs; `PreviewServiceProvider` opens them in the app's own windows. The Keyboard
  Settings instructions for assigning a shortcut to the service are shown in the onboarding.

### Consequences

- The seal toggle is one constant, one preference domain and one key; tests cover the default
  on, immediate persistence in the store, and a document view with no signature when the
  preference is off. The extension and the host window both read `PreviewPreferences.shared`
  through the same `PreviewSignatureSource`, so they cannot drift.
- The extension and the host app share the reading and drawing code (`PreviewContentLoader`,
  `PreviewCanvasView`), so a `.ts` opened in the app's window is painted by the same renderer and
  ends with the same seal as a Finder preview.
- No bundle declares the App Group entitlement: the documented ad hoc build keeps working and
  the app launches with no signing team. The extension gains only read access to one named
  preference domain, and `ExtensionEntitlementsTests` holds the entitlement list to exactly the
  sandbox and that exception. If a later release (F5/F7) moves to App Groups with a real team,
  the change is inside `PreviewPreferences`; the rest of the product reads one API.
- The app's own window is a plain `NSWindowController` over the shared canvas; it handles Finder
  open events, command-line file arguments, the Open panel (⌘O) and the Services provider.
- The `.ts`/`.mts` claim rule in `PreviewCore` is untouched, so Quick Look cannot start treating
  video files as TypeScript; only the app's own window reads those extensions.

### Alternatives considered

- **Declare the App Group entitlement and sign it with a script.** Rejected: measured to block
  the app at launch in `cfprefsd` on macOS 26 when signed without a team, and a team is F7.
- **Drop shared preferences and keep the seal always on.** Rejected: F4's acceptance requires the
  seal to be disabled by a persisted preference, and plan §2.9 names a shared store for it.
- **Give the host app its own second rendering implementation for `.ts` windows.** Rejected: it
  would duplicate the loader, layout and seal wiring and let the two preview paths drift.

## D-031: F5 ships the release from a tag, ad hoc signed, with its SBOM and attestation verified before publishing

Status: Accepted · Date: 2026-12-15

### Context

F5 is the release without Apple Developer enrollment (plan §4.4): an ad-hoc signed app in a
zip, its SHA-256, an SBOM, a build-provenance attestation and a GitHub Release, with the
Homebrew formula in `arcasilesgroup/homebrew-tap` as the follow-up that consumes them. The
repository already builds the app and the extension ad hoc in `project.yml`
(`CODE_SIGN_IDENTITY: "-"`, Manual) and runs its CI on `macos-26`. The release must not need a
secret, and it must not publish artifacts whose tag, version, signature or provenance disagree.

### Decision

- **One tag-driven workflow.** `.github/workflows/release.yml` runs on a `v*` tag push and on
  `workflow_dispatch` with `tag`. Before building it requires the tag to name the checked-out
  commit, the commit to be an ancestor of `origin/main`, and the tag to equal
  `v<MARKETING_VERSION>` from `project.yml`; a mismatch stops the run before anything compiles.
  The publish job refuses an already published release (a draft a failed run left behind is
  resumed and published once its assets are attached), a tag that no longer names the built commit, a
  digest that differs from the build job's output, an unverified attestation, or an app or
  extension that is not ad hoc signed or carries `get-task-allow`.
- **Ad hoc signing is the project's own.** `xcodebuild` signs with the settings `project.yml`
  already declares; nothing re-signs with `codesign --deep`. The workflow proves the result
  with `codesign --verify --deep --strict` and reads `Signature=adhoc` from both bundles.
  `HostApp` now sets `CODE_SIGN_INJECT_BASE_ENTITLEMENTS: NO` in its Release configuration, the
  same way `QuickLookExtension` already did: measured on macOS 26, Xcode injected
  `get-task-allow` into the ad-hoc host app Release build, which would have shipped the debugger
  entitlement to every user.
- **Actions pinned, no long-lived secrets.** Every new action is pinned by full commit SHA
  (checkout v7.0.1, attest-build-provenance v4.2.2, upload-artifact v7.0.2, download-artifact
  v8.0.2). Permissions are per job: the build job holds `contents: read`,
  `id-token: write` and `attestations: write`; the publish job holds `contents: write` and
  nothing else. Tags are pushed by the release owner, never by a workflow using `GITHUB_TOKEN`.
- **SBOM as a Swift tool, not a script or an action.** `ReleaseSBOM` (`Sources/ReleaseSBOM`)
  and the `generate-sbom` executable (`Tools/ReleaseSBOM`) read `Package.resolved` and
  `Grammars/grammars.json` and write CycloneDX 1.5 JSON: Spacebar itself (Apache-2.0), the five
  SwiftPM pins with version, revision and SPDX licence, and the thirty-nine grammars with
  their pins and licences. `Package.resolved` carries no licences, so the five are a table in
  the module and a pin with no entry fails the SBOM instead of shipping a blank licence.
- **Verification runs before publishing.** The build job attests the zip with
  `actions/attest-build-provenance` and passes its SHA-256 as a job output; the publish job
  re-checks the digest against that output, runs `sha256sum -c SHA256SUMS`, verifies the
  attestation with `--signer-workflow` and `--deny-self-hosted-runners`, then creates the
  release as a draft, uploads the zip, SBOM and checksums, and publishes it. The publish job has
  no checkout, so it names the repository through `GH_REPO` and the explicit API paths.
- **Release notes live in `.github/release-notes.md`** with a `{{VERSION}}` placeholder, so the
  text the user reads is reviewable in the repository. `docs/releasing.md` records how to cut
  a release, what the artifacts are, the verification commands and the manual-zip install with
  its quarantine caveat.

### Consequences

- `docs/releasing.md` is the one place a release is documented; README points to it and lists
  the fourth workflow.
- `ReleaseSBOMTests` holds the document to the real `Package.resolved` and `grammars.json`, and
  to the licences README.md records for the five pins. The workflow action pins stay checked by
  review and actionlint rather than by a source-text test.
- The Homebrew formula stays out of this repository; it will read the zip and `SHA256SUMS` this
  workflow publishes. Until it ships, the zip on the release is the alternative channel.
- No tag is pushed and no release is published from a feature branch; the first release is cut
  after this lands.

### Alternatives considered

- **An existing SBOM action or `cyclonedx` CLI:** a third-party action adds a supply-chain
  dependency to the job that packages the app, and the CLI is not on the runner. The Swift tool
  ships with the repository, runs with `swift run`, and is covered by tests.
- **A Python script for the SBOM:** smaller, but outside the repository's language, unlinted and
  untested by the Swift suite. Rejected in favour of a SwiftPM executable like `vendor-grammars`.
- **Re-signing the built app with `codesign -s - --force --deep`:** `--deep` signing is
  discouraged by Apple and would discard the entitlements Xcode already applied from
  `project.yml`. Rejected: build with the project's own ad hoc settings and verify them.
- **`subject-checksums` for the attestation:** attesting the checksums file would also cover the
  SBOM, but the plan and the documented command verify the zip (`gh attestation verify
  Spacebar-<version>.zip`). The zip is attested directly; the SBOM is covered by `SHA256SUMS`
  against the build job's digest-checked zip.

## D-032: Arcasiles Spacebar ships a real app icon and one friendly name in every build

Status: Accepted · Date: 2026-12-15

### Context

The v0.1.0 release zip carried `Spacebar.app` with `CFBundleDisplayName` `Arcasiles Spacebar`
and no app icon at all: `project.yml` declared no asset catalog and no
`ASSETCATALOG_COMPILER_APPICON_NAME`, so the bundle held neither `AppIcon.icns` nor `Assets.car`
and macOS drew the generic application icon. A Spotlight screenshot from the captain showed that
generic icon beside two stale Debug builds named `SpacebarApp.app`, produced by an earlier
generated project whose product name was never pinned. The captain asked for a real logo and a
friendlier, consistent name.

### Decision

- **The icon is one vector drawing, rendered per size.** `Tools/AppIcon/GenerateAppIcon.swift`
  draws the macOS icon grid (an 824 pt superellipse squircle on a 1024 pt canvas) in the
  Arcasiles palette — amber `#f9be4a` and its ramp, ink `#272727`, paper `#ffefd0`, with the
  intermediate stops blended from those tokens — and writes the ten PNG renditions and
  `Contents.json` into `HostApp/Assets.xcassets/AppIcon.appiconset`. The motif is a spacebar
  keycap with the brand's amber accent line curved into a smile: friendly at 512 and 1024 px,
  readable at 16 px, no baked text. The Brand Kit ships no star asset and Alcachofil is a
  detailed green character that disappears at 16 px, so neither carries the icon; the amber and
  ink pairing is the brand's own.
- **The catalog is wired into the build.** `project.yml` lists `HostApp/Assets.xcassets` as a
  resource and sets `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`, so Xcode compiles
  `AppIcon.icns` and `Assets.car` into the bundle and writes `CFBundleIconName: AppIcon` into
  the built `Info.plist` in Debug and Release alike. No SVG rasteriser is needed to regenerate
  it: the generator is a Swift script using CoreGraphics and ImageIO, tools every Mac with the
  Xcode command line has.
- **The name is `Arcasiles Spacebar` where a person reads it and `Spacebar` where the system
  locates it.** `HostApp/Info.plist` sets `CFBundleDisplayName` to `Arcasiles Spacebar` for
  Finder, Spotlight, the Dock and the app window, and keeps `CFBundleName` `$(PRODUCT_NAME)`
  with `PRODUCT_NAME: Spacebar` for `Spacebar.app`, its executable, the command line and the
  macOS application menu, which macOS 26 titles from `CFBundleName` (measured: setting
  `NSApp.mainMenu`'s first item title alone leaves the menu bar drawing the short name). The
  release zip, the SBOM and the Homebrew formula caveats keep naming `Spacebar.app`; the GitHub
  Release title names the product `Arcasiles Spacebar <version>`.
- **Built bundles are checked, not assumed.** `Tests/ProjectRulesTests/AppIdentityTests.swift`
  holds the plist display and bundle names, every icon rendition's filename and pixel size to
  the catalog contract, and that the committed catalog is what the generator draws. Both
  `.github/workflows/app.yml` and `.github/workflows/release.yml` inspect the built app for
  `AppIcon.icns`, `Assets.car`, `CFBundleIconName: AppIcon`,
  `CFBundleDisplayName: Arcasiles Spacebar` and `CFBundleName: Spacebar` before a release can
  be packed or published.

### Consequences

- `Spacebar.app` ships with the same icon and display name in Debug and Release; a build without
  `Brand/` still builds, carrying the icon from `HostApp/Assets.xcassets` and no preview seal
  (`TRADEMARKS.md` says a fork replaces the catalog and the generator that draws it).
- The stale `SpacebarApp.app` builds in `~/Library/Developer/Xcode/DerivedData` were pre-F4
  DerivedData from a project that pinned no product name; the current project pins `Spacebar`
  once for both configurations.
- Regenerating the icon is one command (`swift Tools/AppIcon/GenerateAppIcon.swift`), so the
  F6 site can reuse the same artwork or export new sizes without a design-tool round trip.
- A drawing change that is not regenerated into the committed catalog fails `swift test`,
  because the identity test runs the generator and compares every output byte for byte.

### Alternatives considered

- **A source SVG rasterised with `rsvg-convert` or `qlmanage`:** needs a tool outside the
  toolchain or a fragile Quick Look shell-out on every Mac. The Swift generator reproduces every
  size with the same tools the app already builds with.
- **Hand-exported PNGs committed with no generator:** cheap once, unrepeatable at the next size
  or palette tweak. Rejected.
- **Renaming the bundle to `Arcasiles Spacebar.app`:** the zip, the Homebrew formula, the
  command-line docs and `docs/releasing.md` all name `Spacebar.app`, and macOS conventions put
  the long name in `CFBundleDisplayName`. Keeping the bundle short and the display name
  friendly matches every other Mac app.
- **Recolouring or drawing the Arcasiles wordmark into the icon:** the Brand Kit withholds
  drawing or reconstructing the logo, and a wordmark cannot read at 16 px. The palette and the
  accent line carry the brand instead.

## D-033: The signature is a fixed band at the bottom of the preview, and the scroll ends above it

Status: Accepted · Date: 2026-12-15

### Context

D-012 followed plan §2.9, which put the Arcasiles seal after the last line of the document,
never fixed, inside the scroll. The captain previewed a short `sample.md` in the app's own
window and rejected that placement: the text ended near the top and the seal floated in the
middle of the panel — "el logo de la spacebar tiene que estar siempre en el bottom". The brand
is the product's signature and belongs at the bottom of every preview, whether the file is
three lines or thirty pages. D-012's artwork, anatomy, deferral and whole-pixel rules stand; its
placement rule is superseded here.

### Decision

- **The seal is a band at the bottom of the canvas, outside the scroll.** `PreviewCanvasView`
  owns `PreviewSealView` and lays the canvas out in two rects (`PreviewCanvasLayout`): the scroll
  view from the top down to the band, and the band — the seal's own 99 points: 40 of air, the
  24-point logo, 8, the 3-point amber AccentLine and 24 of bottom margin — at the bottom edge,
  full width, centred. The seal never scrolls, never rides the document's height and is painted
  from the raster it already cached, so no scroll frame pays for it and D-012's ≤ 1 ms
  first-paint budget is unchanged.
- **The scroll ends where the band begins, so the text is never under the seal.** The scroll
  view's frame is the canvas minus the band, not an overlay: no line can pass behind the logo,
  the scroller ends at the top of the band, and the document view is exactly as tall as its text
  plus the panel's own inset, so the last line of a long file scrolls above the seal instead of
  under it. `PreviewDocumentView` no longer knows about a signature at all.
- **With no signature the band is nothing.** Turning the preference off (D-013, D-030) or a
  build without `Brand/` gives the seal height zero: the band collapses and the scroll takes the
  whole canvas back at once.
- **A canvas too short for the band plus text hides the seal.** The band takes its 99 points
  only when the canvas is at least 219 points tall — the seal plus 120 points of text. A
  shorter canvas gives the seal height zero and the text the whole canvas, so the logo is never
  clipped and the scroll never drops below 120 points while the seal is shown.
- **The deferral and the artwork are D-012's, moved one view up.** The canvas still asks for its
  signature only after the text's first paint (`PreviewTextView.afterNextDraw`), rasterises each
  variant once per appearance and scale, snaps the seal's centre to the pixel grid, and listens
  to nothing on scroll.
- **No chrome of its own.** The band is the panel's own background: no divider, no fill, no
  shadow. It reads as a quiet footer on light and dark, on a narrow Quick Look panel and a wide
  window alike.

### Consequences

- `PreviewCanvasLayout` is the layout arithmetic and `SealPlacementTests` holds it: band and
  scroll rects on short and long canvases and on a panel below the 219-point threshold, a short document
  with the seal at the bottom, a long document whose last line scrolls to the top of the band,
  the seal centred at every panel size, and the toggle off and on. `SignatureBudgetTests` drives
  the canvas instead of the document view and still requires the seal's mount and paint to add
  no more than a millisecond after the text's first paint.
- A preview no longer carries empty page below its last line: the scroll ends at the text's
  bottom inset.
- The host app's preference copy, `Welcome.md`, the README and this record say the seal is at the
  bottom of the preview, not after the last line.

### Alternatives considered

- **A bottom inset on the scroll view with the seal overlaid:** the text would scroll behind the
  logo and show through the transparent band, or need an opaque strip over it — background
  chrome this product does not have. Rejected.
- **Keeping the seal after the last line and centring the text vertically:** the seal would
  still drift with the document's length and vanish while scrolling a long file. Rejected.

## D-034: Quick Look registers the app it opens, and the install recommends /Applications

Status: Accepted · Date: 2026-12-18

### Context

On macOS 26.6.2 the Quick Look extension did not appear in
`pluginkit -m -p com.apple.quicklook.preview` when Spacebar came from Homebrew at
`/opt/homebrew/opt/spacebar/Spacebar.app`, while `/Applications/Spacebar.app` registered and
`qlmanage` launched SpacebarPreview. Read-only probes and a scratch, ad-hoc signed copy of the
app with distinct bundle identifiers showed what registration actually needs: a copy sitting in
`/tmp` stayed out of `pluginkit`; opening that copy (LaunchServices registration) made its appex
appear, opening it through an `opt`-style symlink registered the resolved `Cellar` path, and
`pluginkit -a <appex>` registered it without opening. A location in `/Applications` is not a
PlugInKit requirement; the app being opened once, or its extension explicitly registered, is.
The Homebrew path still matters: `brew install` never opens the app, and its versioned `Cellar`
path is replaced on every upgrade, so a registration made from it goes stale.

### Decision

- Recommend keeping `Spacebar.app` in `/Applications` as the documented install location; the
  Homebrew formula still installs under `$(brew --prefix spacebar)/Spacebar.app` until the tap
  moves from the formula to a cask that installs there, removes the quarantine attribute and
  registers the embedded appex with `pluginkit -a` in its `postflight` (the tap change is a
  cross-repo follow-up recorded in the PR body). The docs tell a Homebrew user to copy
  `Spacebar.app` to `/Applications` and copy it again after each `brew upgrade`, leaving the
  Homebrew copy in place for the update and verification commands.
- `AppInstallLocation` classifies the running bundle as an Applications folder, a Homebrew
  prefix, elsewhere or unknown. `ExtensionDiagnosis.registrationAdvice` gives a
  location-specific title and detail for `.notRegistered`, naming the concrete step: copy
  `Spacebar.app` to `/Applications` and open it there, leaving the Homebrew copy in place, or
  click Register Extension. The onboarding offers `Show App in Finder` for a copy outside
  `/Applications`.
- README, the site's install steps, `.github/release-notes.md` and `docs/releasing.md` state
  that the formula installs `Spacebar.app` under `$(brew --prefix spacebar)/Spacebar.app`,
  recommend copying it to `/Applications`, opening it there and copying it again after each
  upgrade, and explain that macOS automatically registers the extension of the app it opens
  while `pluginkit -a` can register the embedded extension directly.

### Consequences

- `ExtensionDiagnosisTests` covers the four location kinds and that only `.notRegistered` gives
  advice; the site discovery test asserts the formula's open command, the Homebrew prefix note
  and the `/Applications` recommendation.
- Until the tap follow-up lands, the formula installs under the Homebrew prefix: the docs and
  the onboarding tell the person to copy the app to `/Applications` and leave the Homebrew copy
  in place.

### Alternatives considered

- **Say macOS requires `/Applications`:** false; a scratched signed copy opened from `/tmp`
  registered. Rejected in favour of the accurate requirement and the stale-prefix reason.
- **Keep the formula and only call `pluginkit -a`:** registers the current `Cellar` path, which
  the next upgrade deletes. Rejected.
