// Measure the built site with @arcasiles/web-quality.
//
// The quality engine probes same-origin links over HTTP, so a small static server
// serves `dist/` the way Cloudflare Pages does: `/privacy` resolves to
// `privacy.html` without a trailing-slash redirect. The browser engine is the one
// pinned by web-quality; nothing here waives or configures a check.
import { createReadStream, statSync } from "node:fs";
import { createServer } from "node:http";
import { extname, join, normalize, resolve } from "node:path";
import { spawn } from "node:child_process";
import { fileURLToPath } from "node:url";

const siteRoot = fileURLToPath(new URL("..", import.meta.url));
const distRoot = resolve(siteRoot, "dist");
const routes = ["/", "/privacy", "/security"];
const widths = ["320", "390", "820", "1440"];
const contentTypes = {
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

function resolveFile(urlPath) {
  const decoded = decodeURIComponent(urlPath.split("?")[0]);
  const relative = normalize(decoded).replace(/^(\.\.[/\\])+/, "");
  const candidates = [];
  if (relative === "/" || relative === "\\" || relative === "") {
    candidates.push("index.html");
  } else {
    const clean = relative.replace(/^[/\\]+/, "");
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

const server = createServer((request, response) => {
  const file = resolveFile(request.url ?? "/");
  if (file === null) {
    response.writeHead(404, { "content-type": "text/plain; charset=utf-8" });
    response.end("Not found");
    return;
  }
  const type = contentTypes[extname(file)] ?? "application/octet-stream";
  response.writeHead(200, {
    "content-type": type,
    "cache-control": "no-store",
  });
  if (request.method === "HEAD") {
    response.end();
    return;
  }
  createReadStream(file).pipe(response);
});

await new Promise((resolveListen, rejectListen) => {
  server.once("error", rejectListen);
  server.listen(0, "127.0.0.1", resolveListen);
});

const address = server.address();
if (address === null || typeof address === "string") {
  server.close();
  throw new Error("the local static server did not report a port");
}
const base = `http://127.0.0.1:${address.port}`;
const cli = new URL(
  "./dist/cli.js",
  import.meta.resolve("@arcasiles/web-quality/package.json"),
);

const exitCode = await new Promise((resolveRun) => {
  const child = spawn(
    process.execPath,
    [fileURLToPath(cli), "--base", base, "--routes", ...routes, "--widths", ...widths],
    { stdio: "inherit" },
  );
  child.once("error", (error) => {
    console.error(error);
    resolveRun(2);
  });
  child.once("close", (code) => resolveRun(code ?? 2));
});

server.close();
process.exitCode = exitCode;
