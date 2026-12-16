// A plain-text summary for language models and other agents that read the site, built from the
// same data as the pages so the two never disagree.
import type { APIRoute } from "astro";
import { catalogue, grammarCount, version } from "../data/product";
import { extensionSettingsPath, installCommands, links, site } from "../data/site";

export const GET: APIRoute = () => {
  const body = `# ${site.name}

> ${site.description}

Version ${version}. Requires ${site.minimumMacOS}. Free and open source under ${site.licenseName}.

## Install

1. \`${installCommands.install}\`
2. \`${installCommands.open}\`
3. If a file still opens with the old preview, turn Spacebar on in ${extensionSettingsPath}.

## What it previews

- Markdown, typeset with TextKit: front matter, tables, task lists, code blocks, formulas.
- ${catalogue.languageCount} languages, coloured by ${grammarCount} tree-sitter grammars.
- Reads up to 1 MB of a file and colours up to 262 kB.
- \`.ts\` and \`.mts\` are typed as video by macOS, so they open in the app's own window.

## Pages

- [Home](${site.url}/)
- [Security](${site.url}/security): entitlements, what the extension cannot do, how to verify a download.
- [Privacy](${site.url}/privacy): the app and this site collect nothing.
- [Source code](${links.repository})
- [Releases](${links.releases})
`;
  return new Response(body, { headers: { "Content-Type": "text/plain; charset=utf-8" } });
};
