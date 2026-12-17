// The sitemap lists every page in src/data/pages.ts. It carries no <lastmod>: the site has no
// per-page edit date it could state truthfully, and a build date would claim every page changed.
import type { APIRoute } from "astro";
import { pages } from "../data/pages";
import { site } from "../data/site";

export const GET: APIRoute = () => {
  const urls = pages.map((page) => `  <url><loc>${new URL(page.path, site.url).href}</loc></url>`).join("\n");
  const body = `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
${urls}
</urlset>
`;
  return new Response(body, { headers: { "Content-Type": "application/xml; charset=utf-8" } });
};
