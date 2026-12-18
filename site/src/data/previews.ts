// The files the interactive Quick Look demo previews. Every image is a frame drawn by Spacebar's
// own `PreviewCanvasView` at 720×600 points and 2× scale, in macOS light and dark appearance,
// with the Arcasiles seal in its band at the bottom of the panel.

export const appearances = ["light", "dark"] as const;
export type Appearance = (typeof appearances)[number];

export const previewCanvas = { width: 1440, height: 1200 } as const;
const imageWidths = [720, 1440] as const;

export interface PreviewFile {
  id: string;
  fileName: string;
  kind: string;
  sizeLabel: string;
  shows: string;
}

export const previewFiles: PreviewFile[] = [
  {
    id: "releasing-md",
    fileName: "RELEASING.md",
    kind: "Markdown",
    sizeLabel: "522 bytes",
    shows:
      "front matter as a table, headings, a task list with two items ticked, a pipe table, a quote and a shell code block",
  },
  {
    id: "word-counter-swift",
    fileName: "WordCounter.swift",
    kind: "Swift",
    sizeLabel: "487 bytes",
    shows: "Swift keywords, types, functions, numbers and a string coloured by its tree-sitter grammar",
  },
  {
    id: "word-list-tsx",
    fileName: "WordList.tsx",
    kind: "TSX",
    sizeLabel: "829 bytes",
    shows: "a React component in TSX with its imports, types, hooks and JSX tags coloured",
  },
  {
    id: "cargo-toml",
    fileName: "Cargo.toml",
    kind: "TOML",
    sizeLabel: "443 bytes",
    shows: "TOML tables, keys, strings, arrays and inline tables coloured",
  },
  {
    id: "compose-yaml",
    fileName: "compose.yaml",
    kind: "YAML",
    sizeLabel: "323 bytes",
    shows: "a Compose file's services, ports, environment variables and volumes coloured",
  },
  {
    id: "env",
    fileName: ".env",
    kind: "Environment",
    sizeLabel: "283 bytes",
    shows: "every key and comment readable and every value replaced by six dots",
  },
];

export function previewSource(id: string, appearance: Appearance, width: number): string {
  return `/demo/${id}-${appearance}-${width}.webp`;
}

export function previewSrcset(id: string, appearance: Appearance): string {
  return imageWidths.map((width) => `${previewSource(id, appearance, width)} ${width}w`).join(", ");
}

export function previewAlt(file: PreviewFile, appearance: Appearance): string {
  return `Spacebar's preview of ${file.fileName} in ${appearance} appearance: ${file.shows}, with the Arcasiles seal anchored in its band at the bottom of the panel.`;
}

export function findPreviewFile(id: string): PreviewFile {
  const file = previewFiles.find((candidate) => candidate.id === id);
  if (!file) throw new Error(`No preview file with id ${id}`);
  return file;
}
