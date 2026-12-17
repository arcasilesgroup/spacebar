// Every public page of the site, named once. The pages read their title and description from
// here, and so do the sitemap, llms.txt, llms-full.txt and the structured data, so a page added
// to the site is added to every map of it in the same edit.
import { site } from "./site";

export interface PageEntry {
  /** The path Cloudflare Pages serves, without a trailing slash or `.html`. */
  path: string;
  /** The page's own name, used in breadcrumbs and in llms.txt. */
  name: string;
  /** The `<title>` of the page. */
  title: string;
  /** The meta description, and the one-line summary agents read in llms.txt. */
  description: string;
}

export const homePage: PageEntry = {
  path: "/",
  name: site.name,
  title: `${site.name}: Quick Look previews for code and Markdown on macOS`,
  description: site.description,
};

export const securityPage: PageEntry = {
  path: "/security",
  name: "Security",
  title: `Security: ${site.name}`,
  description:
    "How Arcasiles Spacebar keeps a previewed file from reaching a script, a remote image or a server, and how to check the extension's entitlements yourself.",
};

export const privacyPage: PageEntry = {
  path: "/privacy",
  name: "Privacy",
  title: `Privacy: ${site.name}`,
  description:
    "Arcasiles Spacebar collects nothing. The app has no accounts, no telemetry and no network client; this site sets no cookies and loads nothing from another domain.",
};

export const pages: readonly PageEntry[] = [homePage, securityPage, privacyPage];
