// Print every visible string of the built site, page by page, for the brand gate.
// It reads dist/*.html and keeps headings, paragraphs, links, buttons, captions,
// footer copy, image alt text and ARIA labels; scripts and styles are not copy.
import { readdirSync, readFileSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";

const distRoot = resolve(fileURLToPath(new URL("..", import.meta.url)), "dist");
const entityMap = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " " };

function decodeEntities(text) {
  return text.replace(/&(#x?[0-9a-fA-F]+|[a-zA-Z]+);/g, (whole, entity) => {
    if (entity.startsWith("#")) {
      const code = entity.startsWith("#x") ? Number.parseInt(entity.slice(2), 16) : Number.parseInt(entity.slice(1), 10);
      return Number.isFinite(code) ? String.fromCodePoint(code) : whole;
    }
    return entityMap[entity] ?? whole;
  });
}

function visibleCopy(html) {
  const head = [];
  for (const match of html.matchAll(/<title>([\s\S]*?)<\/title>/g)) head.push(match[1]);
  for (const match of html.matchAll(/<meta\s+name="description"\s+content="([^"]*)"/g)) head.push(match[1]);
  for (const match of html.matchAll(/\b(?:alt|aria-label)="([^"]*)"/g)) head.push(match[1]);
  const body = html
    .replace(/<script[\s\S]*?<\/script>/gi, " ")
    .replace(/<style[\s\S]*?<\/style>/gi, " ")
    .replace(/<[^>]+>/g, "\n");
  return decodeEntities([...head, body].join("\n"))
    .split("\n")
    .map((line) => line.replace(/\s+/g, " ").trim())
    .filter((line) => line.length > 0)
    .join("\n");
}

const files = readdirSync(distRoot).filter((name) => name.endsWith(".html")).sort();
for (const file of files) {
  process.stdout.write(`\n===== ${file} =====\n`);
  process.stdout.write(visibleCopy(readFileSync(resolve(distRoot, file), "utf8")));
  process.stdout.write("\n");
}
