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

F1 enforces rule 1 only (the extension is entitled to the app sandbox and nothing else); rules 2 and 3 (no WebKit or JavaScriptCore linked into the extension, no Network or URLSession symbols) land with the rendering phase; rule 4 (nothing from the file is interpreted, never raw HTML) holds in F1 only by construction, since `BlockKind` has no raw-HTML case, and its enforcing test lands with the Markdown parser; and rules 5 and 6 (masked `.env` values, fuzzing of the parsers) land with the parsers.
