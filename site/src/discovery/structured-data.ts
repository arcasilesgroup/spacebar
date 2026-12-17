// The JSON-LD graph each page carries (https://schema.org, JSON-LD 1.1). Every node is built from
// src/data, so it states only what the pages state: no rating, review or download count is
// invented. Nodes point at each other by `@id`, and the publisher's `@id` is the one arcasiles.com
// uses, so both sites describe one organisation.
import { binaryProofs, markdownFeatures } from "../data/facts";
import { faq } from "../data/faq";
import { inlineCodeToPlainText } from "../data/inline-code";
import { homePage, type PageEntry } from "../data/pages";
import { findPreviewFile, previewAlt, previewSource } from "../data/previews";
import { catalogue, coloredLanguageCount, grammarCount, version } from "../data/product";
import { channels, links, publisher, site } from "../data/site";

const ids = {
  website: `${site.url}/#website`,
  application: `${site.url}/#application`,
  sourceCode: `${site.url}/#source-code`,
  faq: `${site.url}/#faq`,
};

function absolute(path: string): string {
  return new URL(path, site.url).href;
}

function pageId(page: PageEntry): string {
  return `${absolute(page.path)}#webpage`;
}

const organization = {
  "@type": "Organization",
  "@id": publisher.id,
  name: publisher.name,
  url: publisher.url,
  logo: { "@type": "ImageObject", url: absolute(publisher.logoPath) },
  sameAs: channels.map((channel) => channel.href),
  knowsAbout: [...publisher.knowsAbout],
};

const website = {
  "@type": "WebSite",
  "@id": ids.website,
  url: site.url,
  name: site.name,
  description: site.description,
  inLanguage: "en",
  publisher: { "@id": publisher.id },
};

const screenshots = (["releasing-md", "word-counter-swift", "env"] as const).map((id) => {
  const file = findPreviewFile(id);
  return {
    "@type": "ImageObject",
    url: absolute(previewSource(id, "light", 1440)),
    caption: previewAlt(file, "light"),
  };
});

const application = {
  "@type": "SoftwareApplication",
  "@id": ids.application,
  name: site.name,
  alternateName: "Spacebar",
  description: site.description,
  applicationCategory: "DeveloperApplication",
  applicationSubCategory: "Quick Look extension",
  operatingSystem: "macOS",
  softwareRequirements: site.minimumMacOS,
  softwareVersion: version,
  url: site.url,
  downloadUrl: links.zip,
  installUrl: absolute("/#install"),
  releaseNotes: links.releaseTag,
  image: absolute("/media/app-icon-512.webp"),
  screenshot: screenshots,
  featureList: [
    `Syntax-coloured previews for ${coloredLanguageCount} of ${catalogue.languageCount} languages, from ${grammarCount} tree-sitter grammars`,
    ...markdownFeatures.map((feature) => `Markdown: ${feature.toLowerCase()}`),
    ...binaryProofs.map((proof) => `${proof.title}: ${inlineCodeToPlainText(proof.body)}`),
  ],
  license: site.licenseUrl,
  isAccessibleForFree: true,
  offers: { "@type": "Offer", price: "0", priceCurrency: "USD", url: absolute("/#install") },
  publisher: { "@id": publisher.id },
  author: { "@id": publisher.id },
};

const sourceCode = {
  "@type": "SoftwareSourceCode",
  "@id": ids.sourceCode,
  name: `${site.name} source code`,
  codeRepository: links.repository,
  programmingLanguage: "Swift",
  license: site.licenseUrl,
  targetProduct: { "@id": ids.application },
  publisher: { "@id": publisher.id },
};

const faqPage = {
  "@type": "FAQPage",
  "@id": ids.faq,
  url: absolute("/#faq"),
  isPartOf: { "@id": ids.website },
  about: { "@id": ids.application },
  mainEntity: faq.map((entry) => ({
    "@type": "Question",
    name: entry.question,
    acceptedAnswer: { "@type": "Answer", text: inlineCodeToPlainText(entry.answer) },
  })),
};

function webPage(page: PageEntry) {
  const isHome = page.path === homePage.path;
  return {
    "@type": "WebPage",
    "@id": pageId(page),
    url: absolute(page.path),
    name: page.title,
    description: page.description,
    inLanguage: "en",
    isPartOf: { "@id": ids.website },
    about: { "@id": ids.application },
    ...(isHome ? { mainEntity: { "@id": ids.application } } : { breadcrumb: breadcrumb(page) }),
  };
}

function breadcrumb(page: PageEntry) {
  return {
    "@type": "BreadcrumbList",
    itemListElement: [homePage, page].map((entry, index) => ({
      "@type": "ListItem",
      position: index + 1,
      name: entry.name,
      item: absolute(entry.path),
    })),
  };
}

/** The whole graph for one page: the shared entities, the page itself and, on the home page, its FAQ. */
export function structuredDataFor(page: PageEntry) {
  const isHome = page.path === homePage.path;
  return {
    "@context": "https://schema.org",
    "@graph": [
      organization,
      website,
      application,
      sourceCode,
      webPage(page),
      ...(isHome ? [faqPage] : []),
    ],
  };
}

/**
 * JSON for a <script type="application/ld+json"> element. `<` is written as `\u003c`, which JSON
 * reads as the same character, so no string in the graph can close the script element early.
 */
export function serializeJsonLd(value: unknown): string {
  return JSON.stringify(value).replace(/</g, "\\u003c");
}
