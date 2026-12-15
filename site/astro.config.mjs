// @ts-check
import { defineConfig } from "astro/config";

// spacebar.arcasiles.com — static launch site served by Cloudflare Pages.
// `format: "file"` writes privacy.html and security.html, which Pages serves at
// /privacy and /security without a trailing-slash redirect.
export default defineConfig({
  site: "https://spacebar.arcasiles.com",
  output: "static",
  compressHTML: true,
  trailingSlash: "never",
  build: {
    format: "file",
  },
});
