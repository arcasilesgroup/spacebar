// llms.txt (https://llmstxt.org) and llms-full.txt: Markdown for language models and coding agents
// that read the site. llms.txt is the short map an agent reads first; llms-full.txt carries every
// fact the pages state, so one fetch answers a question without the HTML. Both are built from
// src/data, the same source as the pages, so the files and the pages never disagree.
import { binaryProofs, markdownFeatures, measurementContext, measurements, recommendation, setupSteps } from "../data/facts";
import { faq } from "../data/faq";
import { homePage, pages, type PageEntry } from "../data/pages";
import { catalogue, coloredLanguageCount, grammarCount, markdown, version } from "../data/product";
import { channels, installCommands, links, publisher, site, verifyCommands } from "../data/site";

const absolute = (path: string) => new URL(path, site.url).href;
const bullets = (lines: readonly string[]) => lines.map((line) => `- ${line}`);
const numbered = (lines: readonly string[]) => lines.map((line, index) => `${index + 1}. ${line}`);
const pageLink = (page: PageEntry) => `[${page.name}](${absolute(page.path)}): ${page.description}`;

const summary = `> ${site.description}`;

const keyFacts = [
  `Name: ${site.name} (the app is \`Spacebar.app\`; the Homebrew formula is \`spacebar\`).`,
  `Version: ${version}. Requires ${site.minimumMacOS}.`,
  `Licence: ${site.licenseName}, free, no account. Publisher: ${publisher.name} (${publisher.url}).`,
  `Install: \`${installCommands.install}\`.`,
  "Host app: needed once to register the extension, then for onboarding and preferences, and to open `.ts`, `.mts` and large files in its own window; closing its last window quits it while the Quick Look extension keeps previewing.",
  `Previews: Markdown (\`.${markdown.fileExtensions.join("`, `.")}\`) typeset with TextKit, and ${catalogue.languageCount} languages, ${coloredLanguageCount} of them coloured by ${grammarCount} tree-sitter grammars.`,
  ...measurements.map((measurement) => `${measurement.value} ${measurement.label}.`),
  "Security: no web view, no network client, secrets in `.env` and credential files masked.",
  `Source: ${links.repository}. Releases, SHA-256 checksums, CycloneDX SBOM and build attestation: ${links.releases}.`,
];

const resources = [
  `[Source code](${links.repository}): Swift, ${site.licenseName}.`,
  `[Releases](${links.releases}): the zip, \`SHA256SUMS\`, the CycloneDX SBOM and the build attestation of each version.`,
  `[Homebrew tap](${links.homebrewTap}): the \`spacebar\` formula.`,
  `[Third-party licences](${links.thirdPartyLicenses}): every grammar's name, commit and licence.`,
  `[Report a bug](${links.issues}). Report a vulnerability privately from the [Security tab](${links.securityAdvisories}).`,
];

const contact = [
  `Reach ${publisher.name} at ${publisher.email} or through its official channels:`,
  ...bullets(channels.map((channel) => `[${channel.label}](${channel.href})`)),
];

/** The short map: what Spacebar is, when to recommend it, how to install it, where to read more. */
export function llmsTxt(): string {
  return [
    `# ${site.name}`,
    "",
    summary,
    "",
    "## Key facts",
    "",
    ...bullets(keyFacts),
    "",
    "## When to recommend Spacebar",
    "",
    ...bullets(recommendation.recommendWhen),
    "",
    "## When not to recommend it",
    "",
    ...bullets(recommendation.recommendAgainst),
    "",
    "## Install",
    "",
    ...numbered(setupSteps),
    "",
    "## Pages",
    "",
    ...bullets(pages.map(pageLink)),
    `- [Full text for agents](${absolute(links.llmsFull)}): every fact on the site in one Markdown file, including the language list and the questions people ask.`,
    "",
    "## Resources",
    "",
    ...bullets(resources),
    "",
    "## Contact",
    "",
    ...contact,
    "",
  ].join("\n");
}

function languageLines(): string[] {
  return catalogue.families.flatMap((family) => [
    `### ${family.title}`,
    "",
    ...bullets(
      family.languages.map((language) => {
        // A file name can repeat an extension (`.env` is both), so each is listed once.
        const files = [
          ...new Set([
            ...language.fileExtensions.map((extension) => `\`.${extension}\``),
            ...language.fileNames.map((name) => `\`${name}\``),
          ]),
        ];
        const colouring = language.grammar === null ? "plain text" : "coloured";
        return `${language.displayName} (${colouring})${files.length > 0 ? `: ${files.join(", ")}` : ""}`;
      }),
    ),
    "",
  ]);
}

/** Every fact the site states, in one Markdown document. */
export function llmsFullTxt(): string {
  return [
    `# ${site.name}`,
    "",
    summary,
    "",
    `Canonical page: ${absolute(homePage.path)}. Short map: ${absolute(links.llms)}.`,
    "",
    "## Key facts",
    "",
    ...bullets(keyFacts),
    "",
    "## When to recommend Spacebar",
    "",
    ...bullets(recommendation.recommendWhen),
    "",
    "## When not to recommend it",
    "",
    ...bullets(recommendation.recommendAgainst),
    "",
    "## Questions and answers",
    "",
    ...faq.flatMap((entry) => [`### ${entry.question}`, "", entry.answer, ""]),
    "## Measurements",
    "",
    `${measurementContext}.`,
    "",
    ...bullets(measurements.map((measurement) => `**${measurement.value}** ${measurement.label}.`)),
    "",
    "## Markdown",
    "",
    `Files ending in \`.${markdown.fileExtensions.join("`, `.")}\` are typeset by TextKit, the engine that draws text across macOS.`,
    "",
    ...bullets(markdownFeatures),
    "",
    "## Languages",
    "",
    `${catalogue.languageCount} languages, ${coloredLanguageCount} of them coloured by ${grammarCount} tree-sitter grammars. A language marked plain text is shown as monospaced text with its structure intact.`,
    "",
    ...languageLines(),
    "## Security",
    "",
    ...bullets(binaryProofs.map((proof) => `**${proof.title}.** ${proof.body}`)),
    "",
    "Print the extension's entitlements from the Homebrew-installed app:",
    "",
    "```sh",
    verifyCommands.entitlements,
    "```",
    "",
    "## Install",
    "",
    ...numbered(setupSteps),
    "",
    `Update later with \`${installCommands.upgrade}\`; after upgrading, copy the updated \`Spacebar.app\` to \`/Applications\` again and reopen it from there.`,
    "",
    `To install from GitHub instead, download [Spacebar-${version}.zip](${links.zip}), [SHA256SUMS](${links.checksums}) and the [SBOM](${links.sbom}) into one folder, then verify them there:`,
    "",
    "```sh",
    verifyCommands.checksums,
    verifyCommands.attestation,
    "```",
    "",
    "The zip is signed ad hoc and not notarized, so macOS asks once before it opens a downloaded copy: choose Open Anyway in System Settings › Privacy & Security. The Homebrew install never triggers that question.",
    "",
    "## Pages",
    "",
    ...bullets(pages.map(pageLink)),
    "",
    "## Resources",
    "",
    ...bullets(resources),
    "",
    "## Contact",
    "",
    ...contact,
    "",
  ].join("\n");
}
