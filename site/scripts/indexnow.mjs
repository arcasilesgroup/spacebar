// IndexNow (https://www.indexnow.org/documentation) tells Bing, and through Bing the answer engines
// that read its index, which pages of the site changed. The deploy job runs it twice:
//
//   node scripts/indexnow.mjs key-file   before the upload: writes dist/<key>.txt, the file that
//                                        proves the site owns the key
//   node scripts/indexnow.mjs ping       after the upload: submits every URL in dist/sitemap.xml
//
// The key is public by design and comes from the INDEXNOW_KEY environment variable, set from the
// repository variable of the same name. Without it both commands do nothing, so a fork, a pull
// request or a local build never pings. A failed ping prints a warning and never fails the deploy.
import { readFileSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";

const endpoint = "https://api.indexnow.org/indexnow";
const maxWaitMs = 10_000;
const distRoot = resolve(fileURLToPath(new URL("..", import.meta.url)), "dist");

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
  const key = process.env.INDEXNOW_KEY ?? "";
  if (key === "") {
    console.log("IndexNow: INDEXNOW_KEY is not set, so nothing is written or sent.");
    return;
  }
  if (!isValidKey(key)) {
    throw new Error("INDEXNOW_KEY must be 8 to 128 letters, digits or dashes.");
  }
  if (command === "key-file") {
    writeFileSync(resolve(distRoot, `${key}.txt`), key);
    console.log("IndexNow: wrote the key file into dist/.");
  } else if (command === "ping") {
    await ping(key);
  } else {
    throw new Error('Usage: node scripts/indexnow.mjs key-file | ping');
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  await main(process.argv[2]);
}
