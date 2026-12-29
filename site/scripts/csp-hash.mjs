// The sha256 hashes of the executable inline scripts Astro writes into the built pages. The
// content policy in public/_headers names them in script-src, so the copy, demo and language
// filter scripts run while any other inline script is refused. data blocks (JSON-LD and the
// demo's application/json) are not executable and never governed by script-src, so they are
// skipped. Run after `npm run build` and paste the printed list into script-src:
//   node scripts/csp-hash.mjs
// website-standard.test.mjs compares this output with public/_headers on every test run.
import { createHash } from "node:crypto";
import { globSync, readFileSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";

const siteRoot = fileURLToPath(new URL("..", import.meta.url));
const scriptPattern = /<script\b([^>]*)>([\s\S]*?)<\/script>/g;
const typePattern = /\btype\s*=\s*["']([^"']+)["']/i;

function isExecutable(type) {
  return type === null || type === "module" || /^(?:text|application)\/javascript$/i.test(type);
}

/** The sorted `'sha256-...'` sources for every inline executable script in dist/. */
export function inlineScriptHashes(distRoot = resolve(siteRoot, "dist")) {
  const hashes = new Set();
  for (const file of globSync("**/*.html", { cwd: distRoot }).sort()) {
    const html = readFileSync(resolve(distRoot, file), "utf8");
    for (const match of html.matchAll(scriptPattern)) {
      const body = match[2];
      if (body.trim() === "") continue;
      const type = match[1].match(typePattern)?.[1] ?? null;
      if (!isExecutable(type)) continue;
      hashes.add(`'sha256-${createHash("sha256").update(body, "utf8").digest("base64")}'`);
    }
  }
  return [...hashes].sort();
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const hashes = inlineScriptHashes();
  if (hashes.length === 0) {
    console.error("csp-hash: no built pages with inline scripts in dist/; run `npm run build` first.");
    process.exit(1);
  }
  console.log(hashes.join(" "));
}
