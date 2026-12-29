// Measure the built site with @arcasiles/web-quality.
//
// The quality engine probes same-origin links over HTTP, so a small static server
// serves `dist/` the way Cloudflare Pages does: `/privacy` resolves to
// `privacy.html` without a trailing-slash redirect, `_headers` is sent with every
// response, and a missing path answers 404 with `404.html`. The browser engine is
// the one pinned by web-quality; nothing here waives or configures a check.
import { spawn } from "node:child_process";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { createPagesServer } from "./cloudflare-pages.mjs";

const siteRoot = fileURLToPath(new URL("..", import.meta.url));
const distRoot = resolve(siteRoot, "dist");
const routes = ["/", "/privacy", "/security"];
const widths = ["320", "390", "820", "1440"];

const server = createPagesServer(distRoot);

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
