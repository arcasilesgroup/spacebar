# Arcasiles Spacebar — launch site

The static site for `https://spacebar.arcasiles.com`, built with Astro 7 and served by Cloudflare
Pages from the `spacebar` project. The plan's section list lives on the home page: the demo stills,
the real language list, the no-network security model, install and verification commands, the
limits, and the brand footer in the Brand Kit's compact form.

## Build and check

Node 22.23.4 or newer is required by Astro 7.

```sh
npm ci
npm run build       # writes dist/
npm run check       # astro check + TypeScript diagnostics
npm run quality     # serves dist/ and runs @arcasiles/web-quality over / /privacy /security
npm run verify      # build + quality
```

`npm run quality` starts a small local server that resolves `/privacy` to `privacy.html` the way
Cloudflare Pages does, then runs `web-quality` at the four default widths (320, 390, 820, 1440)
plus the 320px reflow pass. It configures no waiver and no check suppression: a finding fails the
command. The first run on a machine downloads the Chromium build `@arcasiles/web-quality` pins.

The visible copy gate is the brand repository's `brand_check`. Extract every visible string from
the built pages with the repository helper and run the brand core against it:

```sh
node site/scripts/visible-copy.mjs > /tmp/spacebar-visible-copy.txt
BRAND_DIR=/path/to/brand python3 - <<'PY'
import os, pathlib, sys
sys.path.insert(0, os.path.join(os.environ["BRAND_DIR"], "mcp"))
from brand_core import brand_check
text = pathlib.Path("/tmp/spacebar-visible-copy.txt").read_text()
result = brand_check(text)
print(result["verdict"], result["blocking"], result["total"])
sys.exit(0 if result["verdict"] == "PASS" else 1)
PY
```

Lighthouse runs against the built pages over the local preview server on port 4399. Run
`npm run build` once, then `npm run preview -- --host 127.0.0.1 --port 4399` in another
terminal, and point Lighthouse at it:

```sh
npx --yes lighthouse@13.8.0 http://127.0.0.1:4399/ \
  --only-categories=performance,accessibility,best-practices,seo \
  --chrome-flags="--headless=new" --output=json --quiet
```

The F6 gate passes when every score is at least 95 on both the home page and the privacy and
security pages.

## Where the content comes from

- **Language list and counts.** `src/data/code.ts` parses
  `Sources/PreviewCore/LanguageDefinitions.swift` at build time, so the families, names and
  extensions on the page are the catalogue the extension uses. `Grammars/grammars.json` supplies
  the grammar count. A change to the Swift catalogue changes the site on the next build; the build
  fails if the parser finds no languages rather than falling back to a hand-typed list.
- **Version.** Read from `MARKETING_VERSION` in `project.yml`: the same value the release workflow
  checks a `v*` tag against. It is printed in the hero facts and in the install, zip, SBOM and
  `gh attestation verify` commands.
- **Demo stills.** `public/demo/*.webp` are the product's own renders: `PreviewCanvasView` drew
  AGENTS.md from this repository, `Tests/Fixtures/Samples/sample.swift`, a real Cargo.lock from the
  tree-sitter checkout and a Compose sample, in macOS light and dark appearance, at 720×460 points
  and 2× scale, then the PNGs were encoded to WebP. They are eight stills presented as an
  interactive preview, not a screen recording; the page says so.
- **Brand.** `src/styles/tokens.css` is the `--arc-*` layer copied verbatim from
  `@arcasilesgroup/brand-tokens` 5.3.0 (`kit/src/tokens.css` in `arcasilesgroup/brand`). Lexend is
  served from `public/fonts/` under the SIL Open Font License (its `OFL.txt` ships beside it). The
  logo SVGs in `public/logos/` are the Brand Kit's trimmed variants and carry the brand's own
  licence in `public/logos/LICENSE`; they are not covered by Apache-2.0. The footer reproduces the
  compact `PageFooter` of the plan's §5 mockup, including the amber line, the five project links,
  the four official channels with their glyphs, and the closing bar.

No cookies, no analytics and no third-party requests are part of the page. The only script is the
inline demo switcher; all font, image, style and script requests stay on this origin.

## Cloudflare Pages

The project is `spacebar` with a direct upload of `site/dist` (the same shape as
`arcasiles-brand`). `wrangler.toml` declares the project name, the build output folder and a
`compatibility_date`.

One-time setup, with a Cloudflare token that can edit Pages and DNS in the `arcasiles.com` zone:

```sh
npx --yes wrangler@4.120.0 pages project create spacebar --production-branch=main
```

Publish a build manually:

```sh
npm ci
npm run build
CLOUDFLARE_API_TOKEN=... CLOUDFLARE_ACCOUNT_ID=... \
  npx --yes wrangler@4.120.0 pages deploy dist \
    --project-name=spacebar --branch=main --commit-dirty=true
```

Or let `.github/workflows/site.yml` publish every push to `main`. The deploy job skips with a
notice until the repository has both secrets:

- `CLOUDFLARE_API_TOKEN`: a token with **Account › Cloudflare Pages › Edit** and
  **Zone › arcasiles.com › DNS › Edit** (Zone Read is needed to look up the zone).
- `CLOUDFLARE_ACCOUNT_ID`: the account that owns the `arcasiles.com` zone.

Custom domain and DNS, once the first deployment exists:

1. Attach `spacebar.arcasiles.com` as a custom domain on the `spacebar` Pages project (dashboard:
   Workers & Pages → `spacebar` → Custom domains, or the Pages custom-domain API). If the DNS
   record is created by hand, point a proxied CNAME at the project's own `pages.dev` subdomain,
   which Cloudflare assigns at creation (`spacebar-a6k.pages.dev` for this project, not
   `spacebar.pages.dev`): `POST /accounts/<account>/pages/projects/spacebar/domains` with
   `{"name":"spacebar.arcasiles.com"}` does not create it on its own.
2. Keep the record proxied so the plan's `pqc.hybrid-tls` check runs over the Cloudflare edge.
3. Verify `https://spacebar.arcasiles.com/` serves the built page and `https://spacebar.arcasiles.com/privacy`
   resolves to `privacy.html`, and run the plan's `pqc.hybrid-tls` check against
   `https://spacebar.arcasiles.com/`; it passes only over the proxied Cloudflare edge.

Pages answers an unknown path with `index.html` and a 200, so every file a crawler fetches must
really exist in `dist/`: `public/robots.txt` ships for that reason, because a missing one came back
as HTML and cost the live Lighthouse SEO score 8 points.

The setup above is done: the `spacebar` project exists, the repository holds both secrets, the
proxied CNAME `spacebar` → `spacebar-a6k.pages.dev` is in the `arcasiles.com` zone, and the site is
live. The live gates (`brand_check` over `site/scripts/visible-copy.mjs`, Lighthouse >= 95 at all
three routes, zero console messages and same-origin-only requests) are reproducible against
`https://spacebar.arcasiles.com`, not only against the local preview server.
