// The website standard (ARC-67) points spacebar needs beyond the crawler checks in
// discovery.test.mjs: a real 404 page, the five security headers with a content policy that
// allows no outside address, a version file naming the published change, an IndexNow key the
// site serves, and the promise that the site collects nothing.
import assert from "node:assert/strict";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join, relative, resolve } from "node:path";
import { after, before, describe, test } from "node:test";
import { fileURLToPath } from "node:url";
import { createPagesServer, headersFor, parseHeaderRules } from "../scripts/cloudflare-pages.mjs";
import { inlineScriptHashes } from "../scripts/csp-hash.mjs";
import { isValidKey, pingPayload, sitemapUrls } from "../scripts/indexnow.mjs";

const siteRoot = fileURLToPath(new URL("..", import.meta.url));
const distRoot = resolve(siteRoot, "dist");
const siteUrl = "https://spacebar.arcasiles.com";
const siteOrigin = new URL(siteUrl).origin;

assert.ok(existsSync(distRoot), "dist/ is missing: run `npm run build` first");

const read = (file) => readFileSync(resolve(distRoot, file), "utf8");

function builtFiles(directory, extensions) {
  const found = [];
  for (const entry of readdirSync(directory, { withFileTypes: true })) {
    const path = join(directory, entry.name);
    if (entry.isDirectory()) found.push(...builtFiles(path, extensions));
    else if (extensions.some((extension) => entry.name.endsWith(extension))) found.push(path);
  }
  return found;
}

const htmlFiles = builtFiles(distRoot, [".html"]);
const scriptFiles = builtFiles(distRoot, [".js"]);
const cssFiles = builtFiles(distRoot, [".css"]);

let server;
let base;

before(async () => {
  server = createPagesServer(distRoot);
  await new Promise((resolveListen, rejectListen) => {
    server.once("error", rejectListen);
    server.listen(0, "127.0.0.1", resolveListen);
  });
  const address = server.address();
  if (address === null || typeof address === "string") {
    server.close();
    throw new Error("the local Pages server did not report a port");
  }
  base = `http://127.0.0.1:${address.port}`;
});

after(
  () =>
    new Promise((resolveClose) => {
      server.close(resolveClose);
    }),
);

function visibleText(html) {
  return html
    .replace(/<(script|style)[\s\S]*?<\/\1>/g, " ")
    .replace(/<[^>]+>/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

describe("a wrong address answers 404 with a short page that leads home", () => {
  for (const path of ["/this-page-does-not-exist", "/missing/nested/address", "/%E0%A4%A"]) {
    test(`${path} answers 404 with dist/404.html`, async () => {
      const response = await fetch(`${base}${path}`);
      assert.equal(response.status, 404);
      assert.match(response.headers.get("content-type") ?? "", /^text\/html; charset=utf-8$/);
      assert.equal(await response.text(), read("404.html"));
    });
  }

  test("the 404 page is short, says it is not indexed and leads home", () => {
    const html = read("404.html");
    assert.match(html, /<meta name="robots" content="noindex">/);
    assert.match(html, /<html lang="en">/);
    assert.match(html, /<h1[^>]*>Page not found<\/h1>/);
    assert.match(html, /<a[^>]*href="\/"[^>]*>/);
    assert.doesNotMatch(html, /<link rel="canonical"/, "a 404 page names no canonical address");
    assert.doesNotMatch(html, /application\/ld\+json/, "a 404 page carries no structured data");
    const main = html.match(/<main[^>]*>([\s\S]*?)<\/main>/)?.[1] ?? "";
    const words = visibleText(main).split(" ").length;
    assert.ok(words <= 55, `the 404 page stays short; it has ${words} words`);
  });
});

describe("the security headers set the standard asks for", () => {
  const rules = parseHeaderRules(read("_headers"));
  const pageHeaders = headersFor(rules, "/");

  test("are the same file the site publishes", () => {
    assert.equal(read("_headers"), readFileSync(resolve(siteRoot, "public/_headers"), "utf8"));
    assert.deepEqual(
      rules.map((rule) => rule.pattern),
      ["/*"],
      "one rule pattern covers every page and file",
    );
  });

  test("the content policy allows no address other than this site", () => {
    const policy = pageHeaders["content-security-policy"];
    assert.ok(policy, "content-security-policy is declared");
    const directives = new Map();
    for (const directive of policy.split(";").map((part) => part.trim()).filter(Boolean)) {
      const [name, ...sources] = directive.split(/\s+/);
      directives.set(name, sources);
    }
    const allowedSources = new Set(["'self'", "'none'", "'unsafe-inline'", "data:"]);
    const hashSource = /^'sha256-[A-Za-z0-9+/=]+'$/;
    for (const [name, sources] of directives) {
      for (const source of sources) {
        const isAllowed = allowedSources.has(source) || (name === "script-src" && hashSource.test(source));
        assert.ok(isAllowed, `${name} allows an address or source the policy does not need: ${source}`);
      }
    }
    assert.deepEqual(directives.get("default-src"), ["'none'"]);
    const scriptSources = directives.get("script-src") ?? [];
    assert.equal(scriptSources[0], "'self'");
    assert.deepEqual(
      scriptSources.slice(1).sort(),
      inlineScriptHashes(distRoot),
      "script-src names exactly the inline scripts built into the pages",
    );
    assert.deepEqual(directives.get("style-src"), ["'self'", "'unsafe-inline'"]);
    assert.deepEqual(directives.get("img-src"), ["'self'", "data:"]);
    assert.deepEqual(directives.get("font-src"), ["'self'"]);
    assert.deepEqual(directives.get("object-src"), ["'none'"]);
    assert.deepEqual(directives.get("base-uri"), ["'none'"]);
    assert.deepEqual(directives.get("form-action"), ["'none'"]);
    assert.deepEqual(directives.get("frame-ancestors"), ["'none'"]);
    assert.equal(directives.get("connect-src"), undefined, "network connections fall back to default-src 'none'");
  });

  test("strict transport security, nosniff, referrer policy and permissions policy are declared", () => {
    assert.match(pageHeaders["strict-transport-security"] ?? "", /^max-age=31536000; includeSubDomains$/);
    assert.equal(pageHeaders["x-content-type-options"], "nosniff");
    assert.equal(pageHeaders["referrer-policy"], "strict-origin-when-cross-origin");
    assert.equal(
      pageHeaders["permissions-policy"],
      "camera=(), microphone=(), geolocation=(), payment=(), usb=()",
    );
  });

  test("are served on every route, file and unknown address", async () => {
    const required = [
      "strict-transport-security",
      "content-security-policy",
      "x-content-type-options",
      "referrer-policy",
      "permissions-policy",
    ];
    for (const path of ["/", "/privacy", "/security", "/robots.txt", "/version.txt", "/not-a-page"]) {
      const response = await fetch(`${base}${path}`);
      for (const header of required) {
        assert.equal(response.headers.get(header), pageHeaders[header], `${path} is missing or alters ${header}`);
      }
    }
  });

  test("the _headers file itself is a Pages rule, not a public address", async () => {
    const response = await fetch(`${base}/_headers`);
    assert.equal(response.status, 404);
    assert.equal(await response.text(), read("404.html"));
  });
});

describe("the version file names the published change", () => {
  const expectedCommit = process.env.GITHUB_SHA ?? "dev";

  test("holds the commit this build came from, or dev outside CI", () => {
    assert.equal(read("version.txt"), `${expectedCommit}\n`);
  });

  test("is served as text on the live address, not as a page", async () => {
    const response = await fetch(`${base}/version.txt`);
    assert.equal(response.status, 200);
    assert.match(response.headers.get("content-type") ?? "", /^text\/plain; charset=utf-8$/);
    assert.equal((await response.text()).trim(), expectedCommit);
  });
});

describe("the IndexNow key is set and the build serves it", () => {
  const committedKey = readFileSync(resolve(siteRoot, "indexnow-key.txt"), "utf8").trim();
  const override = (process.env.INDEXNOW_KEY ?? "").trim();
  const key = override === "" ? committedKey : override;

  test("the committed key and any override are valid for IndexNow", () => {
    assert.equal(isValidKey(committedKey), true, "site/indexnow-key.txt must hold a valid IndexNow key");
    if (override !== "") assert.equal(isValidKey(override), true, "INDEXNOW_KEY must hold a valid IndexNow key");
  });

  test("the key file the ping names is served by this build", async () => {
    const urls = sitemapUrls(read("sitemap.xml"));
    assert.ok(urls.length > 0, "the sitemap names the pages to submit");
    const payload = pingPayload(key, urls);
    assert.equal(payload.host, "spacebar.arcasiles.com");
    assert.equal(payload.keyLocation, `${siteUrl}/${key}.txt`);
    const response = await fetch(`${base}/${key}.txt`);
    assert.equal(response.status, 200);
    assert.equal(await response.text(), key);
  });
});

describe("the site still collects nothing", () => {
  test("no page, script or style loads anything from another origin", () => {
    const resourceTag = /<(?:script|img|link|source|iframe|video|audio|embed|object)\b[^>]*>/gi;
    const attribute = /\b(?:src|href|srcset)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'=<>`]+))/gi;
    const cssReference = /url\(\s*(['"]?)([^'")]+)\1\s*\)|@import\s+(?:url\(\s*)?['"]?([^'");\s]+)/gi;
    const isLocal = (value) => {
      const candidate = value.trim();
      if (candidate === "" || candidate.startsWith("data:")) return true;
      return new URL(candidate, siteUrl).origin === siteOrigin;
    };
    for (const file of [...htmlFiles, ...cssFiles]) {
      const text = readFileSync(file, "utf8");
      const where = relative(distRoot, file);
      for (const tag of text.match(resourceTag) ?? []) {
        for (const match of tag.matchAll(attribute)) {
          const value = match[1] ?? match[2] ?? match[3] ?? "";
          const candidates = /^srcset/i.test(match[0])
            ? value.split(",").map((entry) => entry.trim().split(/\s+/)[0])
            : [value];
          for (const candidate of candidates) {
            assert.ok(isLocal(candidate), `${where} loads ${candidate} from another origin`);
          }
        }
      }
      for (const match of text.matchAll(cssReference)) {
        const value = match[2] ?? match[3] ?? "";
        assert.ok(isLocal(value), `${where} references ${value} from another origin`);
      }
    }
  });

  test("no built script calls the network or stores data in the browser", () => {
    const banned = [
      /\bfetch\s*\(/,
      /\bXMLHttpRequest\b/,
      /\bsendBeacon\b/,
      /\bWebSocket\b/,
      /\bEventSource\b/,
      /document\.cookie/,
      /\blocalStorage\b/,
      /\bsessionStorage\b/,
      /\bindexedDB\b/,
      /navigator\.geolocation/,
    ];
    for (const file of [...htmlFiles, ...scriptFiles]) {
      const text = readFileSync(file, "utf8");
      for (const pattern of banned) {
        assert.doesNotMatch(text, pattern, `${relative(distRoot, file)} uses ${pattern}`);
      }
      assert.doesNotMatch(text, /<form\b/i, `${relative(distRoot, file)} has a form`);
    }
  });

  test("no analytics or error-reporting provider is named in the built site", () => {
    const providers = [
      /posthog/i,
      /sentry/i,
      /cloudflareinsights/i,
      /googletagmanager/i,
      /google-analytics/i,
      /plausible\.io/i,
      /umami\.is/i,
    ];
    for (const file of [...htmlFiles, ...scriptFiles, ...cssFiles]) {
      const text = readFileSync(file, "utf8");
      for (const provider of providers) {
        assert.doesNotMatch(text, provider, `${relative(distRoot, file)} names ${provider}`);
      }
    }
  });

  test("answers with no cookie and links its privacy text from every page", async () => {
    for (const file of htmlFiles) {
      const html = readFileSync(file, "utf8");
      assert.match(html, /href="\/privacy"/, `${relative(distRoot, file)} does not link its privacy text`);
    }
    for (const path of ["/", "/privacy", "/security", "/not-a-page"]) {
      const response = await fetch(`${base}${path}`);
      assert.equal(response.headers.get("set-cookie"), null, `${path} sets a cookie`);
    }
  });
});
