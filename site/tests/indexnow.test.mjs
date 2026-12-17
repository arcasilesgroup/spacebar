// The IndexNow helper's pure parts: which keys it accepts, which URLs it submits and the body it sends.
import assert from "node:assert/strict";
import { test } from "node:test";
import { isValidKey, pingPayload, sitemapUrls } from "../scripts/indexnow.mjs";

test("accepts only keys IndexNow accepts", () => {
  assert.equal(isValidKey("fake-indexnow-fake-indexnow"), true);
  assert.equal(isValidKey("short"), false);
  assert.equal(isValidKey("../escape-the-folder"), false);
  assert.equal(isValidKey("x".repeat(129)), false);
  assert.equal(isValidKey(undefined), false);
});

test("submits every URL of the sitemap, in order", () => {
  const sitemap = `<urlset>
  <url><loc>https://example.test/</loc></url>
  <url><loc>https://example.test/privacy</loc></url>
</urlset>`;
  assert.deepEqual(sitemapUrls(sitemap), ["https://example.test/", "https://example.test/privacy"]);
});

test("names the host and the key file the site serves", () => {
  assert.deepEqual(pingPayload("fake-indexnow-fake-indexnow", ["https://example.test/", "https://example.test/privacy"]), {
    host: "example.test",
    key: "fake-indexnow-fake-indexnow",
    keyLocation: "https://example.test/fake-indexnow-fake-indexnow.txt",
    urlList: ["https://example.test/", "https://example.test/privacy"],
  });
});
