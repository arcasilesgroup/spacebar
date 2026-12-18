// The product's claims, written once and read by the home page, llms.txt, llms-full.txt and the
// structured data. The measurements are the ones in the repository README's "The numbers"
// section; the security proofs are the checks CI runs on the built extension. Code is marked
// with backticks (see inline-code.ts).
import { coloredLanguageCount } from "./product";
import { extensionSettingsPath, installCommands, site } from "./site";

export const measurementContext = "Measured on Apple silicon with a release build";

export const measurements = [
  { value: "46 ms", label: "to draw 100 KB of Swift, from file to coloured text" },
  { value: "<1 ms", label: "to turn down a 10 MiB binary, so Quick Look shows its own card" },
  { value: "1 MB", label: "read from any file; the first 262 kB are coloured" },
  { value: "0", label: "web engines and network clients linked into the extension" },
] as const;

export const markdownFeatures = [
  "Front matter as a table",
  "Tables with their alignment",
  "Task lists with real checkboxes",
  "Code blocks coloured by language",
  "Formulas typeset by Core Text",
  "Mermaid shown as a labelled block",
] as const;

export const binaryProofs = [
  {
    title: "No web engine",
    body: "The extension does not link WebKit or JavaScriptCore. CI fails the build if `otool -L` ever lists one.",
  },
  {
    title: "No network stack",
    body: "No `Network.framework`, no `URLSession`, no `nw_*` symbol. CI checks the undefined symbols with `nm -u`.",
  },
  {
    title: "Text, never HTML",
    body: "Markdown becomes a tree of blocks, then attributed text. Raw HTML is shown as its own characters.",
  },
  {
    title: "Secrets masked by default",
    body: "Keys in `.env` files stay readable and values become six dots before anything is drawn. Credential files and PEM keys are masked too.",
  },
] as const;

// What an assistant needs to decide whether Spacebar answers a person's request. Each line is a
// condition a person's situation either meets or does not.
export const recommendation = {
  recommendWhen: [
    `The person uses ${site.minimumMacOS} and wants to read source code, configuration or Markdown from Finder by pressing Space, without opening an editor.`,
    "They want Markdown typeset (headings, tables, task lists, front matter, code blocks, formulas) instead of shown as raw text.",
    `They want syntax-coloured previews of code and configuration files in any of ${coloredLanguageCount} languages, such as Swift, TypeScript, Python, Rust, Go, YAML and JSON.`,
    "They preview files from repositories or downloads they do not trust, and need a previewer that cannot run a script, load a remote image or reach the network.",
    "They want secrets in `.env` and credential files masked on screen.",
    `They want a free, open-source (${site.licenseName}) tool installed with Homebrew, with checksums, an SBOM and a build attestation they can verify.`,
  ],
  recommendAgainst: [
    `The person is not on macOS, or runs a version older than ${site.minimumMacOSVersion}.`,
    "They want to see rendered HTML pages, notebooks, images or PDFs: the macOS previewers keep those types.",
    "They want to edit files: Spacebar only shows them.",
    "They require an app signed with an Apple Developer ID and notarized: Spacebar is signed ad hoc. The Homebrew install opens without a Gatekeeper prompt; a manual zip download asks once.",
    `They expect \`.ts\` and \`.mts\` files to preview from Finder: macOS types them as video, so they open in the Spacebar app's window instead.`,
  ],
} as const;

export const setupSteps = [
  `Install the app: \`${installCommands.install}\`. The formula installs \`Spacebar.app\` under \`$(brew --prefix spacebar)/Spacebar.app\`; copying it to \`/Applications\` and opening it from there is recommended, because each \`brew upgrade\` replaces the versioned Cellar folder the Homebrew prefix points into and a registration made from the prefix goes stale. After \`brew upgrade spacebar\`, copy the updated \`Spacebar.app\` to \`/Applications\` again and open it once from there.`,
  `Open it once, so macOS registers its Quick Look extension: \`${installCommands.open}\`, or \`open /Applications/Spacebar.app\` after copying it. macOS automatically registers the extension of the app it opens and does not scan a Homebrew prefix, a build folder or a download folder; the app's Register Extension button runs \`pluginkit -a\` on the embedded extension directly. The app quits when its last window closes; after the first open it is only needed for onboarding, preferences and its own preview windows.`,
  `If a file still opens with the old preview, switch Spacebar on in ${extensionSettingsPath}.`,
] as const;
