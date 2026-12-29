// IndexNow (https://www.indexnow.org/documentation) tells Bing, and through Bing the answer engines
// that read its index, which pages of the site changed. The build runs it twice:
//
//   node scripts/indexnow.mjs key-file   the build runs after `astro build`: writes dist/<key>.txt,
//                                        the file that proves the site owns the key
//   node scripts/indexnow.mjs ping       the deploy job runs after the upload: submits every URL
//                                        in dist/sitemap.xml
//
// The key is public by design and lives in site/indexnow-key.txt, so the build always serves it;
// INDEXNOW_KEY in the environment overrides it for a local run. Only a deploy from main runs ping,
// so a pull request or a local build never submits anything. A failed ping prints a warning and
// never fails the deploy.
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";

const endpoint = "https://api.indexnow.org/indexnow";
const maxWaitMs = 10_000;
const siteRoot = resolve(fileURLToPath(new URL("..", import.meta.url)));
const distRoot = resolve(siteRoot, "dist");
const committedKeyFile = resolve(siteRoot, "indexnow-key.txt");

/** IndexNow keys are 8 to 128 characters of letters, digits and dashes. */
export function isValidKey(key) {
  return typeof key === "string" && /^[A-Za-z0-9-]{8,128}$/.test(key);
}

/** Every <loc> in a sitemap, in order. */
export function sitemapUrls(sitemapXml) {
  return [...sitemapXml.matchAll(/<loc>([^<]+)<\/loc>/g)].map((match) => match[1].trim());
}

/** The JSON body IndexNow expects for one host. */
export function pingPayload(key, urls) {
  const host = new URL(urls[0]).host;
  return {
    host,
    key,
    keyLocation: `https://${host}/${key}.txt`,
    urlList: urls,
  };
}

/** The key to use: an environment override when given, otherwise site/indexnow-key.txt. */
function currentKey() {
  const fromEnvironment = (process.env.INDEXNOW_KEY ?? "").trim();
  if (fromEnvironment !== "") return fromEnvironment;
  if (existsSync(committedKeyFile)) return readFileSync(committedKeyFile, "utf8").trim();
  return "";
}

async function ping(key) {
  const urls = sitemapUrls(readFileSync(resolve(distRoot, "sitemap.xml"), "utf8"));
  if (urls.length === 0) {
    console.warn("::warning::IndexNow: dist/sitemap.xml lists no URL; nothing was submitted.");
    return;
  }
  try {
    const response = await fetch(endpoint, {
      method: "POST",
      headers: { "Content-Type": "application/json; charset=utf-8" },
      body: JSON.stringify(pingPayload(key, urls)),
      signal: AbortSignal.timeout(maxWaitMs),
    });
    if (response.ok) {
      console.log(`IndexNow accepted ${urls.length} URL(s) with status ${response.status}.`);
    } else {
      console.warn(`::warning::IndexNow answered ${response.status}; the deploy itself succeeded.`);
    }
  } catch (error) {
    console.warn(`::warning::IndexNow could not be reached (${error.message}); the deploy itself succeeded.`);
  }
}

async function main(command) {
  const key = currentKey();
  if (key === "") {
    console.log("IndexNow: no key in INDEXNOW_KEY or site/indexnow-key.txt, so nothing is written or sent.");
    return;
  }
  if (!isValidKey(key)) {
    throw new Error("IndexNow key must be 8 to 128 letters, digits or dashes.");
  }
  if (command === "key-file") {
    writeFileSync(resolve(distRoot, `${key}.txt`), key);
    console.log("IndexNow: wrote the key file into dist/.");
  } else if (command === "ping") {
    await ping(key);
  } else {
    throw new Error("Usage: node scripts/indexnow.mjs key-file | ping");
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  await main(process.argv[2]);
}
