# Markdown fixtures

The corpus the snapshot tests read. Thirty real Markdown files, so a rendering change is proved
against the syntax people actually write rather than against the syntax a test invents. The
files written for this repository live in `extras/`: they are snapshotted too, and are not among
the thirty.

Each real file is stored as it was published, or as its published beginning where the table
below says so; none of them is edited by hand.

## Files from this repository (Apache-2.0)

| File | Source |
| --- | --- |
| `spacebar-agents.md` | this repository's `AGENTS.md` |
| `spacebar-decisions.md` | this repository's `DECISIONS.md` |
| `spacebar-readme.md` | this repository's `README.md` |

## Extras: files written for this repository (Apache-2.0)

| File | What it exercises |
| --- | --- |
| `extras/skill-front-matter.md` | a `SKILL.md` shape: YAML front matter with a list, a quote, a table, a fenced code block |
| `extras/edge-cases.md` | deep lists, loose lists, nested quotes, tilde and indented code, five table shapes, escapes, entities, inline and block HTML, every heading level |
| `extras/math-and-diagrams.md` | `$$` display maths, a fenced `math` block, a Mermaid fence, and a formula the typesetter refuses |

## Files from other repositories

Every one is under a licence that allows redistribution with attribution, checked with
`gh api repos/<repository>/license`. The file is the repository's `README.md` at the default
branch unless the table names another path, fetched once and committed so the test reads no
network. Where a source file is longer than 12 KiB, only its beginning is kept, cut at the last
line that fits, and the table says so in its last column.

| File | Repository | Licence | Kept |
| --- | --- | --- | --- |
| `swift-markdown.md` | swiftlang/swift-markdown | Apache-2.0 | whole file |
| `swift-argument-parser.md` | apple/swift-argument-parser | Apache-2.0 | whole file |
| `swift-collections.md` | apple/swift-collections | Apache-2.0 | first 12 KiB |
| `swift-syntax.md` | swiftlang/swift-syntax | Apache-2.0 | whole file |
| `swift-format.md` | swiftlang/swift-format | Apache-2.0 | first 12 KiB |
| `swift-nio.md` | apple/swift-nio | Apache-2.0 | first 12 KiB |
| `swift-log.md` | apple/swift-log | Apache-2.0 | whole file |
| `swift-testing.md` | swiftlang/swift-testing | Apache-2.0 | whole file |
| `swiftmath.md` | mgriebling/SwiftMath | MIT | first 12 KiB |
| `swiftlint.md` | realm/SwiftLint | MIT | first 12 KiB |
| `swift-snapshot-testing.md` | pointfreeco/swift-snapshot-testing | MIT | first 12 KiB |
| `xcodegen.md` | yonaskolb/XcodeGen | MIT | whole file |
| `tree-sitter.md` | tree-sitter/tree-sitter | MIT | whole file |
| `markdown-it.md` | markdown-it/markdown-it | MIT | whole file |
| `vite.md` | vitejs/vite | MIT | whole file |
| `tailwindcss.md` | tailwindlabs/tailwindcss | MIT | whole file |
| `ruff.md` | astral-sh/ruff | MIT | first 12 KiB |
| `gum.md` | charmbracelet/gum | MIT | first 12 KiB |
| `react.md` | facebook/react | MIT | whole file |
| `uv.md` | astral-sh/uv | Apache-2.0 | whole file |
| `fd.md` | sharkdp/fd | Apache-2.0 | first 12 KiB |
| `bat.md` | sharkdp/bat | Apache-2.0 | first 12 KiB |
| `hexyl.md` | sharkdp/hexyl | Apache-2.0 | whole file |
| `ripgrep.md` | BurntSushi/ripgrep | Unlicense (public domain dedication) | first 12 KiB |
| `glow.md` | charmbracelet/glow | MIT | whole file |
| `superpowers-systematic-debugging.md` | obra/superpowers, `skills/systematic-debugging/SKILL.md` | MIT | whole file |
| `codex-rollout-trace-agents.md` | openai/codex, `codex-rs/rollout-trace/AGENTS.md` | Apache-2.0 | whole file |

The READMEs carry their own badges and links, which a preview shows as text and never fetches:
the corpus is also the proof that a file full of remote images costs no network request.
