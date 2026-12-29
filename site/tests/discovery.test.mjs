// Checks the built site the way a crawler or an agent reads it: robots.txt, sitemap.xml, llms.txt,
// llms-full.txt, the head metadata and the JSON-LD of every page. Run after `npm run build`.
import assert from "node:assert/strict";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, test } from "node:test";
import { fileURLToPath } from "node:url";

const siteRoot = fileURLToPath(new URL("..", import.meta.url));
const distRoot = resolve(siteRoot, "dist");
const siteUrl = "https://spacebar.arcasiles.com";
const version = readFileSync(resolve(siteRoot, "..", "project.yml"), "utf8").match(
  /^\s*MARKETING_VERSION:\s*"([^"]+)"/m,
)[1];

assert.ok(existsSync(distRoot), "dist/ is missing: run `npm run build` first");

const read = (file) => readFileSync(resolve(distRoot, file), "utf8");
const htmlFiles = readdirSync(distRoot).filter((name) => name.endsWith(".html")).sort();
// 404.html is the page for an unknown address, not a public page: it is not in the sitemap and
// carries no crawl head. website-standard.test.mjs checks what it must answer instead.
const indexableHtmlFiles = htmlFiles.filter((name) => name !== "404.html");
const pathOf = (file) => (file === "index.html" ? "/" : `/${file.replace(/\.html$/, "")}`);

/** The file Cloudflare Pages would serve for a URL on this site, or null. */
function distFileFor(url) {
  const { pathname } = new URL(url);
  if (pathname === "/") return "index.html";
  const candidates = [pathname.slice(1), `${pathname.slice(1)}.html`];
  return candidates.find((candidate) => existsSync(resolve(distRoot, candidate))) ?? null;
}

function metaContent(html, attribute, name) {
  const match = html.match(new RegExp(`<meta ${attribute}="${name}" content="([^"]*)"`));
  return match?.[1] ?? null;
}

function decode(text) {
  return text
    .replace(/&#39;/g, "'")
    .replace(/&quot;/g, '"')
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&amp;/g, "&");
}

function textOf(html) {
  return decode(html.replace(/<[^>]+>/g, "")).replace(/\s+/g, " ").trim();
}

function jsonLdScripts(html) {
  return [...html.matchAll(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/g)].map((match) => match[1]);
}

function graphOf(html) {
  const scripts = jsonLdScripts(html);
  assert.equal(scripts.length, 1, "each page carries exactly one JSON-LD script");
  return JSON.parse(scripts[0])["@graph"];
}

const nodeOfType = (graph, type) => graph.find((node) => node["@type"] === type);

/** The questions and answers the home page shows, in page order. */
function visibleFaq(html) {
  return [...html.matchAll(/<h3 class="item-title" id="[^"]+-question"[^>]*>([^<]+)<\/h3>\s*<p[^>]*>([\s\S]*?)<\/p>/g)].map(
    (match) => ({ question: decode(match[1]), answer: textOf(match[2]) }),
  );
}

describe("robots.txt", () => {
  const robots = read("robots.txt");

  test("allows every crawler, AI crawlers by name, and states the content signal", () => {
    for (const agent of ["*", "GPTBot", "OAI-SearchBot", "ClaudeBot", "PerplexityBot", "Google-Extended"]) {
      assert.match(robots, new RegExp(`^User-agent: ${agent.replace("*", "\\*")}$`, "m"));
    }
    assert.match(robots, /^Content-Signal: search=yes, ai-input=yes, ai-train=yes$/m);
    assert.match(robots, /^Allow: \/$/m);
    assert.doesNotMatch(robots, /^Disallow:/m);
  });

  test("points at the sitemap and the files for agents", () => {
    assert.match(robots, new RegExp(`^Sitemap: ${siteUrl}/sitemap.xml$`, "m"));
    assert.ok(robots.includes(`${siteUrl}/llms.txt`));
    assert.ok(robots.includes(`${siteUrl}/llms-full.txt`));
  });
});

describe("sitemap.xml", () => {
  const locs = [...read("sitemap.xml").matchAll(/<loc>([^<]+)<\/loc>/g)].map((match) => match[1]);

  test("lists every built page once, and nothing else", () => {
    const expected = indexableHtmlFiles.map((file) => new URL(pathOf(file), siteUrl).href).sort();
    assert.deepEqual([...locs].sort(), expected);
  });

  test("claims no modification date it cannot know", () => {
    assert.doesNotMatch(read("sitemap.xml"), /<lastmod>/);
  });
});

describe("llms.txt and llms-full.txt", () => {
  const llms = read("llms.txt");
  const full = read("llms-full.txt");

  test("follow the llms.txt shape: one H1, then a summary quote", () => {
    for (const text of [llms, full]) {
      const lines = text.split("\n");
      assert.equal(lines[0], "# Arcasiles Spacebar");
      assert.match(lines[2], /^> .+/);
      assert.equal(text.match(/^# /gm).length, 1);
    }
  });

  test("tell an agent when to recommend Spacebar and when not to", () => {
    for (const text of [llms, full]) {
      for (const heading of ["## Key facts", "## When to recommend Spacebar", "## When not to recommend it", "## Install"]) {
        assert.ok(text.includes(`\n${heading}\n`), `missing ${heading}`);
      }
      assert.ok(text.includes(`Version: ${version}.`));
      assert.ok(text.includes("`brew install arcasilesgroup/tap/spacebar`"));
      assert.ok(text.includes("Apache-2.0"));
    }
  });

  test("tell an agent the formula installs under the Homebrew prefix and to copy the app to /Applications", () => {
    for (const text of [llms, full]) {
      assert.ok(
        text.includes('open "$(brew --prefix spacebar)/Spacebar.app"'),
        "missing the formula open command",
      );
      assert.ok(text.includes("Homebrew prefix"), "missing the note on copies installed elsewhere");
      assert.ok(text.includes("`/Applications`"), "missing the recommended /Applications location");
      assert.ok(!text.includes("Homebrew cask"), "claims a cask the tap does not ship yet");
    }
  });

  test("tell an agent how to contact Arcasiles, apart from support and security links", () => {
    for (const text of [llms, full]) {
      const contactStart = text.indexOf("\n## Contact\n");
      assert.ok(contactStart >= 0, "missing the Contact section");
      const resourcesStart = text.indexOf("\n## Resources\n");
      const resources = text.slice(resourcesStart, contactStart);
      assert.ok(resources.includes("Report a bug") && resources.includes("Security tab"));
      const contact = text.slice(contactStart);
      assert.ok(contact.includes("info@arcasiles.com"));
      for (const channelUrl of [
        "https://www.instagram.com/arcasilesgroup/",
        "https://www.linkedin.com/company/arcasilesgroup",
        "https://github.com/arcasilesgroup",
        "https://www.youtube.com/@ArcasilesGroup",
      ]) {
        assert.ok(contact.includes(channelUrl), `contact section is missing ${channelUrl}`);
      }
    }
  });

  test("link only to pages and files that exist on the site", () => {
    for (const text of [llms, full]) {
      const siteLinks = [...text.matchAll(/https:\/\/spacebar\.arcasiles\.com[^\s)]*/g)].map((match) =>
        match[0].replace(/[.,]$/, ""),
      );
      assert.ok(siteLinks.length > 0);
      for (const url of siteLinks) assert.ok(distFileFor(url), `${url} is not in dist/`);
    }
    assert.ok(llms.includes(`${siteUrl}/llms-full.txt`), "llms.txt points at llms-full.txt");
  });

  test("llms-full.txt answers every question the home page answers, word for word", () => {
    const questions = visibleFaq(read("index.html")).map((entry) => entry.question);
    assert.ok(questions.length >= 5, "the home page shows its questions");
    for (const question of questions) assert.ok(full.includes(`### ${question}`), `missing: ${question}`);
  });
});

describe("every page's head", () => {
  for (const file of indexableHtmlFiles) {
    test(`${file} names itself to search engines and link previews`, () => {
      const html = read(file);
      const canonical = new URL(pathOf(file), siteUrl).href;
      assert.match(html, /<html lang="en">/);
      assert.match(html, /<title>[^<]{10,}<\/title>/);
      assert.ok(html.includes(`<link rel="canonical" href="${canonical}">`));
      assert.ok(html.includes('<link rel="alternate" type="text/plain" href="/llms.txt"'));
      assert.ok((metaContent(html, "name", "description") ?? "").length >= 50);
      assert.equal(metaContent(html, "property", "og:url"), canonical);
      assert.equal(metaContent(html, "property", "og:locale"), "en_US");
      assert.equal(metaContent(html, "property", "og:image"), `${siteUrl}/media/social-card.png`);
      assert.equal(metaContent(html, "name", "twitter:card"), "summary_large_image");
      assert.equal(metaContent(html, "name", "twitter:image"), `${siteUrl}/media/social-card.png`);
      assert.match(metaContent(html, "name", "robots") ?? "", /^index, follow/);
      assert.ok(html.includes('href="/llms.txt"'), "the page links to llms.txt");
    });
  }
});

describe("the Spacebar tab icons", () => {
  const appIcon = readFileSync(
    resolve(siteRoot, "..", "HostApp/Assets.xcassets/AppIcon.appiconset/icon_32x32@2x.png"),
  );

  test("every page links the new tab icon URLs and none of the old cached ones", () => {
    for (const file of htmlFiles) {
      const html = read(file);
      assert.ok(html.includes('<link rel="icon" href="/media/spacebar-tab-icon.ico" sizes="any">'));
      assert.ok(
        html.includes(
          '<link rel="icon" href="/media/spacebar-tab-icon-64.png" type="image/png" sizes="64x64">',
        ),
      );
      assert.ok(!html.includes('href="/favicon.ico"'), `${file} still links the root favicon.ico`);
      assert.ok(!html.includes("favicon-64.png"), `${file} still links the cached PNG URL`);
    }
  });

  test("serve the Spacebar app icon PNG from the new PNG URL", () => {
    assert.deepEqual(readFileSync(resolve(distRoot, "media/spacebar-tab-icon-64.png")), appIcon);
  });

  test("keep the new ICO and the root favicon.ico identical and served", () => {
    const tabIcon = readFileSync(resolve(distRoot, "media/spacebar-tab-icon.ico"));
    assert.ok(tabIcon.length > 0);
    assert.deepEqual(tabIcon, readFileSync(resolve(distRoot, "favicon.ico")));
  });
});

describe("structured data", () => {
  for (const file of indexableHtmlFiles) {
    test(`${file} carries the shared entities and its own WebPage`, () => {
      const html = read(file);
      const [script] = jsonLdScripts(html);
      assert.ok(!script.includes("<"), "no raw `<` can close the script element");
      const graph = graphOf(html);

      const organization = nodeOfType(graph, "Organization");
      assert.equal(organization["@id"], "https://arcasiles.com/#organization");
      assert.ok(organization.sameAs.length > 0 && organization.knowsAbout.length > 0);

      const app = nodeOfType(graph, "SoftwareApplication");
      for (const field of [
        "name",
        "description",
        "applicationCategory",
        "operatingSystem",
        "softwareRequirements",
        "downloadUrl",
        "releaseNotes",
        "license",
        "screenshot",
        "featureList",
        "publisher",
      ]) {
        assert.ok(app[field], `SoftwareApplication.${field} is set`);
      }
      assert.equal(app.softwareVersion, version);
      assert.equal(app.isAccessibleForFree, true);
      assert.equal(app.offers.price, "0");
      assert.ok(!("aggregateRating" in app) && !("review" in app), "no invented rating or review");
      for (const image of app.screenshot) assert.ok(distFileFor(image.url), `${image.url} is not in dist/`);

      assert.equal(nodeOfType(graph, "SoftwareSourceCode").codeRepository, "https://github.com/arcasilesgroup/spacebar");

      const page = nodeOfType(graph, "WebPage");
      assert.equal(page.url, new URL(pathOf(file), siteUrl).href);
      if (file === "index.html") {
        assert.equal(page.breadcrumb, undefined);
      } else {
        const crumbs = page.breadcrumb.itemListElement;
        assert.deepEqual(
          crumbs.map((crumb) => crumb.item),
          [`${siteUrl}/`, page.url],
        );
      }

      // Every @id a node points at is defined in the graph.
      const defined = new Set(graph.map((node) => node["@id"]).filter(Boolean));
      const referenced = [...JSON.stringify(graph).matchAll(/\{"@id":"([^"]+)"\}/g)].map((match) => match[1]);
      for (const id of referenced) assert.ok(defined.has(id), `${id} is referenced but not defined`);
    });
  }

  test("the home page's FAQPage repeats the visible questions and answers", () => {
    const html = read("index.html");
    const faqPage = nodeOfType(graphOf(html), "FAQPage");
    const visible = visibleFaq(html);
    assert.ok(visible.length >= 5, "the home page shows its questions");
    assert.deepEqual(
      faqPage.mainEntity.map((entry) => ({ question: entry.name, answer: entry.acceptedAnswer.text })),
      visible,
    );
  });

  test("only the home page carries the FAQPage", () => {
    for (const file of indexableHtmlFiles.filter((name) => name !== "index.html")) {
      assert.equal(nodeOfType(graphOf(read(file)), "FAQPage"), undefined);
    }
  });
});
