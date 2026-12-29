// What Cloudflare Pages does with the uploaded dist/ folder, shared by the local measurement
// server and the tests so both check the same behaviour: `_headers` is sent with every response,
// and an address without a file answers 404 with dist/404.html, never index.html and a 200.
import { createReadStream, existsSync, readFileSync, statSync } from "node:fs";
import { createServer } from "node:http";
import { extname, join, normalize, resolve } from "node:path";

export const contentTypes = {
  ".html": "text/html; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".webp": "image/webp",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".ico": "image/x-icon",
  ".woff2": "font/woff2",
  ".txt": "text/plain; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".xml": "application/xml; charset=utf-8",
};

/** The file Pages serves for a URL from dist/, or null when no file answers it. */
export function resolveStaticFile(distRoot, urlPath) {
  let decoded;
  try {
    decoded = decodeURIComponent(urlPath.split("?")[0]);
  } catch {
    return null;
  }
  const relative = normalize(decoded).replace(/^(\.\.[/\\])+/, "");
  const candidates = [];
  if (relative === "/" || relative === "\\" || relative === "") {
    candidates.push("index.html");
  } else {
    const clean = relative.replace(/^[/\\]+/, "");
    // Pages treats these root files as deployment rules, never as public files.
    if (clean === "_headers" || clean === "_redirects") return null;
    candidates.push(clean);
    if (!extname(clean)) candidates.push(`${clean}.html`, join(clean, "index.html"));
  }
  for (const candidate of candidates) {
    const fullPath = resolve(distRoot, candidate);
    if (!fullPath.startsWith(distRoot)) continue;
    try {
      if (statSync(fullPath).isFile()) return fullPath;
    } catch {
      // Try the next candidate.
    }
  }
  return null;
}

/** Parse a Pages `_headers` file into `{ pattern, headers }` rules, keeping later rules overrides. */
export function parseHeaderRules(text) {
  const rules = [];
  let current = null;
  for (const rawLine of text.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (line === "" || line.startsWith("#")) continue;
    if (!/^\s/.test(rawLine)) {
      current = { pattern: line, headers: {} };
      rules.push(current);
      continue;
    }
    if (current === null) continue;
    const colon = line.indexOf(":");
    if (colon <= 0) continue;
    current.headers[line.slice(0, colon).trim().toLowerCase()] = line.slice(colon + 1).trim();
  }
  return rules;
}

function matchesPattern(pattern, urlPath) {
  const escaped = pattern.replace(/[.+?^${}()|[\]\\]/g, "\\$&").replace(/\*/g, ".*");
  return new RegExp(`^${escaped}$`).test(urlPath);
}

/** Every header rule whose pattern matches the path, merged in file order. */
export function headersFor(rules, urlPath) {
  const path = urlPath.split("?")[0];
  const merged = {};
  for (const rule of rules) {
    if (matchesPattern(rule.pattern, path)) Object.assign(merged, rule.headers);
  }
  return merged;
}

function readHeaderRules(distRoot) {
  const headersFile = resolve(distRoot, "_headers");
  return existsSync(headersFile) ? parseHeaderRules(readFileSync(headersFile, "utf8")) : [];
}

/** A local HTTP server that answers like Cloudflare Pages serves dist/. */
export function createPagesServer(distRoot) {
  const rules = readHeaderRules(distRoot);
  const notFoundFile = resolve(distRoot, "404.html");
  return createServer((request, response) => {
    const urlPath = request.url ?? "/";
    const headers = headersFor(rules, urlPath);
    const file = resolveStaticFile(distRoot, urlPath);
    if (file === null) {
      const hasNotFoundPage = existsSync(notFoundFile);
      response.writeHead(404, {
        ...headers,
        "content-type": hasNotFoundPage ? contentTypes[".html"] : "text/plain; charset=utf-8",
        "cache-control": "no-store",
      });
      if (request.method === "HEAD") {
        response.end();
        return;
      }
      if (hasNotFoundPage) {
        createReadStream(notFoundFile).pipe(response);
      } else {
        response.end("Not found");
      }
      return;
    }
    response.writeHead(200, {
      ...headers,
      "content-type": contentTypes[extname(file)] ?? "application/octet-stream",
      "cache-control": "no-store",
    });
    if (request.method === "HEAD") {
      response.end();
      return;
    }
    createReadStream(file).pipe(response);
  });
}
