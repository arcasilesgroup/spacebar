// The site's robots.txt (RFC 9309). Every page is public, so search engines, AI search and answer
// crawlers, and AI training crawlers are all allowed, and Content-Signal (the IETF aipref
// vocabulary, as Cloudflare publishes it) states that the content may be searched, quoted in AI
// answers and used for training. The policy is the same one arcasiles.com publishes.
import { links, site } from "../data/site";

/** Crawlers named on purpose, to say out loud that they are welcome. */
const AI_CRAWLERS = [
  "OAI-SearchBot",
  "ChatGPT-User",
  "GPTBot",
  "ClaudeBot",
  "Claude-SearchBot",
  "Claude-User",
  "PerplexityBot",
  "Perplexity-User",
  "Google-Extended",
  "Applebot-Extended",
  "DuckAssistBot",
] as const;

export const contentSignal = "search=yes, ai-input=yes, ai-train=yes";

export function robotsTxt(): string {
  const absolute = (path: string) => new URL(path, site.url).href;
  // One group for every crawler: a crawler obeys only the most specific group that names it, so
  // one shared group keeps the rules identical for all of them.
  return [
    `# ${new URL(site.url).host}: every page is public and meant to be read, quoted and learned from.`,
    `# A short map of the site for AI agents: ${absolute(links.llms)}`,
    `# The same facts in full: ${absolute(links.llmsFull)}`,
    "",
    ...[...AI_CRAWLERS, "*"].map((agent) => `User-agent: ${agent}`),
    `Content-Signal: ${contentSignal}`,
    "Allow: /",
    "",
    `Sitemap: ${absolute("/sitemap.xml")}`,
    "",
  ].join("\n");
}
