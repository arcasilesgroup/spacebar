// The questions people ask before they install, each answered in a block that stands on its own.
// The home page shows them, the FAQPage structured data and llms-full.txt repeat them word for
// word, so an answer engine quotes exactly what a visitor reads. Code is marked with backticks
// (see inline-code.ts).
import { catalogue, coloredLanguageCount, grammarCount } from "./product";
import { extensionSettingsPath, installCommands, site } from "./site";

export interface FaqEntry {
  /** A stable fragment id, so an answer can be linked to. */
  id: string;
  question: string;
  answer: string;
}

export const faq: readonly FaqEntry[] = [
  {
    id: "what-is-spacebar",
    question: `What is ${site.name}?`,
    answer: `A free, open-source Quick Look extension for ${site.minimumMacOS}. Select a file in Finder and press the space bar: Markdown is typeset, and source code in ${catalogue.languageCount} languages, ${coloredLanguageCount} of them coloured by ${grammarCount} tree-sitter grammars. AppKit and TextKit draw the preview, with no web view and no network.`,
  },
  {
    id: "how-is-it-different",
    question: "How is it different from other Quick Look previewers?",
    answer:
      "Spacebar links no web engine and no network client, so a previewed file cannot run a script, load a remote image or call a server, and CI checks the built extension for both. It takes over code and Markdown only. If another previewer, such as QLMarkdown, already claims a file type, the Spacebar app says so and shows the one step that fixes it.",
  },
  {
    id: "does-it-send-data",
    question: "Does Spacebar send any data?",
    answer:
      "No. The app and its extension have no accounts and no telemetry, and the extension links no network framework. It reads at most 1 MB of the file you press Space on, and the sandbox gives it no access to your other files.",
  },
  {
    id: "how-to-install",
    question: "How do I install it?",
    answer: `Run \`${installCommands.install}\`, which installs \`Spacebar.app\` under \`$(brew --prefix spacebar)/Spacebar.app\`, then open it once with \`${installCommands.open}\` so macOS registers its extension. Copying \`Spacebar.app\` to \`/Applications\` first and opening \`/Applications/Spacebar.app\` is recommended: each \`brew upgrade\` replaces the versioned Cellar folder the Homebrew prefix points into, so a registration made from the prefix goes stale. After \`brew upgrade spacebar\`, copy the updated \`Spacebar.app\` to \`/Applications\` again and open it once from there. macOS automatically registers the extension of the app it opens and does not scan a Homebrew prefix or a download folder; the app's Register Extension button runs \`pluginkit -a\` on the embedded extension directly. The app is only needed once to register the extension, and after that for onboarding and preferences; closing its last window quits it, and Quick Look previews keep working while it is closed. Press Space on a code or Markdown file in Finder. If the old preview still appears, switch Spacebar on in ${extensionSettingsPath}.`,
  },
  {
    id: "keep-app-running",
    question: "Do I need to keep the Spacebar app running?",
    answer:
      "No. Closing the app's last window quits it, and the Quick Look extension handles previews from Finder while the app is closed. Open the app again for onboarding, the signature preference, or `.ts`, `.mts` and large files in its own window; the Preview with Arcasiles… service launches it when invoked.",
  },
  {
    id: "is-it-free",
    question: "Is Spacebar free?",
    answer: `Yes. Spacebar is free and open source under the ${site.licenseName} licence, with no account to create. Each release publishes its zip with SHA-256 checksums, a CycloneDX SBOM and a build attestation on GitHub.`,
  },
  {
    id: "env-files",
    question: "Is it safe to preview a .env file?",
    answer:
      "Yes. Keys and comments in a `.env` file stay readable, and every value becomes six dots before anything is drawn. Credential files such as `.npmrc`, `.pgpass` and `.aws/credentials` are masked the same way, and so is the body of a PEM private key.",
  },
  {
    id: "typescript-files",
    question: "Why does a .ts file not open in Quick Look?",
    answer:
      "macOS types `.ts` and `.mts` files as MPEG-2 video, and Quick Look never hands them to a preview extension. Open them in the Spacebar app instead: press ⌘O, drop them on its Dock icon, or use the Preview with Arcasiles… service. `.tsx`, `.cts` and `.jsx` files preview from Finder.",
  },
  {
    id: "what-it-does-not-do",
    question: "What does Spacebar not do?",
    answer: `It runs only on ${site.minimumMacOS}. It shows files and never edits them. Rendered HTML pages, notebooks, images and PDFs stay with the macOS previewers, which already draw them well. A file over 1 MB shows its first 1 MB and ends with a line saying so.`,
  },
];
