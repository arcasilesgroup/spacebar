// The site carries the design system's generated files verbatim. This check fails when one of
// them is edited by hand, when the recorded version is not 3.0.0, or when any source file uses a
// token name the generated tokens do not define (an old name left behind, or a typo).
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync, readdirSync } from "node:fs";
import { join, relative, resolve } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

const siteRoot = fileURLToPath(new URL("..", import.meta.url));
const sourceRoot = resolve(siteRoot, "src");
const designSystemRoot = resolve(sourceRoot, "design-system");
const manifest = JSON.parse(readFileSync(resolve(designSystemRoot, "version.json"), "utf8"));

const sha256 = (path) => createHash("sha256").update(readFileSync(path)).digest("hex");

function sourceFiles(directory) {
  const files = [];
  for (const entry of readdirSync(directory, { withFileTypes: true })) {
    const path = join(directory, entry.name);
    if (entry.isDirectory()) files.push(...sourceFiles(path));
    else if (/\.(astro|css|ts|mjs|js)$/.test(entry.name)) files.push(path);
  }
  return files;
}

test("the copied design system is version 3.0.0 and unedited", () => {
  assert.equal(manifest.version, "3.0.0");
  const copied = sourceFiles(designSystemRoot)
    .map((file) => relative(designSystemRoot, file).replaceAll("\\", "/"))
    .filter((file) => file !== "version.json")
    .sort();
  assert.deepEqual(copied, Object.keys(manifest.files).sort(), "every copied file is listed in version.json");
  for (const [file, expected] of Object.entries(manifest.files)) {
    assert.equal(sha256(resolve(designSystemRoot, file)), expected, `${file} differs from the generated copy`);
  }
});

test("every --arc-* token used in site/src is defined by the generated tokens", () => {
  const tokens = readFileSync(resolve(designSystemRoot, "styles/tokens.css"), "utf8");
  const defined = new Set([...tokens.matchAll(/(--arc-[a-z0-9-]+)\s*:/g)].map((match) => match[1]));
  assert.ok(defined.has("--arc-accent"), "the generated token file defines its variables");
  const unknown = new Set();
  for (const file of sourceFiles(sourceRoot)) {
    const text = readFileSync(file, "utf8");
    for (const match of text.matchAll(/var\(\s*(--arc-[a-z0-9-]+)/g)) {
      if (!defined.has(match[1])) unknown.add(`${relative(siteRoot, file)}: ${match[1]}`);
    }
  }
  assert.deepEqual([...unknown], []);
});
