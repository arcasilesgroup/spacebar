// The launch site reads the product from the repository instead of restating it:
// the language list comes from `Sources/PreviewCore/LanguageDefinitions.swift`
// (the same list the Quick Look extension uses), the Markdown extensions from
// `Sources/MarkdownParsing/MarkdownFileType.swift`, and the version comes from
// `project.yml`, which is the one place a release tag is checked against.
import { existsSync, readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";

export interface LanguageEntry {
  id: string;
  displayName: string;
  grammar: string | null;
  fileExtensions: string[];
  fileNames: string[];
}

export interface LanguageFamily {
  title: string;
  languages: LanguageEntry[];
}

// Names the catalogue's ids in words a visitor reads. The ids themselves and the
// set of languages are never listed here: a language added or removed in Swift
// changes the page without touching this map.
const DISPLAY_NAMES: Record<string, string> = {
  shell: "Shell",
  make: "Make",
  dockerfile: "Dockerfile",
  rust: "Rust",
  go: "Go",
  toml: "TOML",
  yaml: "YAML",
  json: "JSON",
  jsonc: "JSON with comments",
  lockfile: "Lock files",
  ini: "INI",
  dotenv: ".env",
  plist: "Property list",
  xml: "XML",
  msbuild: "MSBuild projects",
  python: "Python",
  ruby: "Ruby",
  javascript: "JavaScript and JSX",
  typescript: "TypeScript",
  tsx: "TSX",
  html: "HTML",
  razor: "Razor",
  astro: "Astro",
  css: "CSS",
  scss: "SCSS",
  svelte: "Svelte",
  vue: "Vue",
  c: "C",
  cpp: "C++",
  objc: "Objective-C",
  swift: "Swift",
  java: "Java",
  kotlin: "Kotlin",
  csharp: "C#",
  fsharp: "F#",
  "visual-basic": "Visual Basic",
  php: "PHP",
  sql: "SQL",
  graphql: "GraphQL",
  protobuf: "Protocol Buffers",
  lua: "Lua",
  dart: "Dart",
  elixir: "Elixir",
  zig: "Zig",
  nix: "Nix",
  powershell: "PowerShell",
  hcl: "HCL and Terraform",
  "plain-text": "Plain text",
};

// Renames a catalogue `// MARK:` title that reads as a note to developers rather than a heading
// for visitors. Titles not listed here are shown as written.
const FAMILY_TITLES: Record<string, string> = {
  "Everything else with a grammar": "More languages",
};

// The built page executes from Astro's prerender chunk folder, so the repository
// root is found by walking up from the working directory (site/) to the folder
// that holds project.yml and Sources/PreviewCore. A build outside the repository
// fails loudly instead of reading a stale copy.
function findRepositoryRoot(start: string): string {
  let current = resolve(start);
  while (true) {
    if (
      existsSync(resolve(current, "project.yml")) &&
      existsSync(resolve(current, "Sources/PreviewCore/LanguageDefinitions.swift"))
    ) {
      return current;
    }
    const parent = dirname(current);
    if (parent === current) {
      throw new Error(
        `Could not find the Spacebar repository root above ${start}; run the site build from the repository checkout.`,
      );
    }
    current = parent;
  }
}

const repositoryRoot = findRepositoryRoot(process.cwd());

function readRepositoryFile(relativePath: string): string {
  return readFileSync(resolve(repositoryRoot, relativePath), "utf8");
}

function displayNameFor(id: string): string {
  const known = DISPLAY_NAMES[id];
  if (known) return known;
  return id
    .split("-")
    .map((part) => part.charAt(0).toUpperCase() + part.slice(1))
    .join(" ");
}

function readStringArray(text: string, key: string): string[] {
  const match = text.match(new RegExp(`${key}:\\s*\\[([\\s\\S]*?)\\]`));
  if (!match) return [];
  return [...match[1].matchAll(/"([^"]*)"/g)].map((entry) => entry[1]);
}

function parseLanguageEntry(text: string): LanguageEntry | null {
  const id = text.match(/\bid:\s*"([^"]+)"/)?.[1];
  if (!id) return null;
  const grammarMatch = text.match(/\bgrammar:\s*(nil|"([^"]+)")/);
  const grammar =
    grammarMatch === null
      ? null
      : grammarMatch[1] === "nil"
        ? null
        : (grammarMatch[2] ?? null);
  return {
    id,
    displayName: displayNameFor(id),
    grammar,
    fileExtensions: readStringArray(text, "fileExtensions"),
    fileNames: readStringArray(text, "fileNames"),
  };
}

function parseLanguageFamilies(source: string): LanguageFamily[] {
  const families: LanguageFamily[] = [];
  let currentFamily: LanguageFamily | null = null;
  let currentEntry: string | null = null;

  const flushEntry = () => {
    if (currentEntry === null) return;
    const entry = parseLanguageEntry(currentEntry);
    if (entry) {
      if (currentFamily === null) {
        currentFamily = { title: "Languages", languages: [] };
        families.push(currentFamily);
      }
      currentFamily.languages.push(entry);
    }
    currentEntry = null;
  };

  for (const line of source.split("\n")) {
    const mark = line.match(/^\s*\/\/ MARK: -\s*(.+?)\s*$/);
    if (mark) {
      flushEntry();
      currentFamily = { title: FAMILY_TITLES[mark[1]] ?? mark[1], languages: [] };
      families.push(currentFamily);
      continue;
    }
    if (/^\s*public static let \w+ = Language\(/.test(line)) {
      flushEntry();
      currentEntry = line;
      continue;
    }
    if (currentEntry !== null) currentEntry += `\n${line}`;
  }
  flushEntry();
  return families.filter((family) => family.languages.length > 0);
}

const languageFamilies = parseLanguageFamilies(
  readRepositoryFile("Sources/PreviewCore/LanguageDefinitions.swift"),
);
const languages = languageFamilies.flatMap((family) => family.languages);

if (languages.length === 0) {
  throw new Error(
    "No language parsed from Sources/PreviewCore/LanguageDefinitions.swift; the catalogue parser must be fixed rather than falling back to a hand-typed list.",
  );
}
const duplicateIds = languages
  .map((language) => language.id)
  .filter((id, index, ids) => ids.indexOf(id) !== index);
if (duplicateIds.length > 0) {
  throw new Error(`Duplicate language ids parsed from the catalogue: ${duplicateIds.join(", ")}`);
}

const grammarsManifest = JSON.parse(readRepositoryFile("Grammars/grammars.json")) as {
  grammars?: unknown[];
};

const versionMatch = readRepositoryFile("project.yml").match(
  /^\s*MARKETING_VERSION:\s*"([^"]+)"/m,
);
if (!versionMatch) {
  throw new Error("project.yml does not declare MARKETING_VERSION, so the site cannot name a version");
}

// Markdown is its own engine, so its extensions live beside the parser, not in the catalogue.
const markdownSource = readRepositoryFile("Sources/MarkdownParsing/MarkdownFileType.swift");
const markdownExtensionLists = [
  /importedExtensions: Set<String> = \[([\s\S]*?)\]/,
  /fileExtensions = importedExtensions\.union\(\[([\s\S]*?)\]\)/,
].map((pattern) => markdownSource.match(pattern)?.[1] ?? "");
const markdownExtensions = markdownExtensionLists
  .flatMap((list) => [...list.matchAll(/"([^"]+)"/g)].map((entry) => entry[1]))
  .sort((left, right) => left.length - right.length || left.localeCompare(right));
if (!markdownExtensions.includes("md")) {
  throw new Error("No Markdown extension parsed from Sources/MarkdownParsing/MarkdownFileType.swift");
}

export const version = versionMatch[1];
export const markdown = { fileExtensions: markdownExtensions };
export const grammarCount = grammarsManifest.grammars?.length ?? 0;
export const coloredLanguageCount = languages.filter((language) => language.grammar !== null).length;
export const textOnlyLanguageCount = languages.length - coloredLanguageCount;
export const catalogue = {
  families: languageFamilies,
  languageCount: languages.length,
};
