import { version } from "./code";

const repository = "https://github.com/arcasilesgroup/spacebar";
const releases = `${repository}/releases`;
const releaseTag = `${releases}/tag/v${version}`;

export const site = {
  name: "Arcasiles Spacebar",
  productName: "Arcasiles Spacebar",
  domain: "spacebar.arcasiles.com",
  url: "https://spacebar.arcasiles.com",
  version,
  description:
    "Native Quick Look previews for code, configuration and Markdown on macOS. Press the space bar in Finder and read the file, drawn with AppKit and TextKit, with no network and no JavaScript.",
  repository,
  repositoryName: "arcasilesgroup/spacebar",
  releases,
  releaseTag,
  zip: `${releases}/download/v${version}/Spacebar-${version}.zip`,
  checksums: `${releases}/download/v${version}/SHA256SUMS`,
  sbom: `${releases}/download/v${version}/Spacebar-${version}.cdx.json`,
  license: `${repository}/blob/main/LICENSE`,
  licenseName: "Apache-2.0",
  releasingDoc: `${repository}/blob/main/docs/releasing.md`,
  securityPolicy: `${repository}/security/advisories/new`,
  issues: `${repository}/issues`,
  brandLicense: "https://github.com/arcasilesgroup/spacebar/blob/main/Brand/LICENSE",
  brewTap: "arcasilesgroup/tap",
  brewCommand: "brew install arcasilesgroup/tap/spacebar",
  minimumMacOS: "macOS 15 or later",
} as const;

// The four official Arcasiles channels and their verified 24×24 glyph paths,
// copied from the Brand Kit's SocialLinks (single source of truth for channels).
export const channels = [
  {
    label: "Instagram",
    href: "https://www.instagram.com/arcasilesgroup/",
    path: "M12 2.2c3.2 0 3.58.01 4.84.07 1.17.05 1.8.25 2.23.41.56.22.96.48 1.38.9.42.42.68.82.9 1.38.16.42.36 1.06.41 2.23.06 1.26.07 1.64.07 4.84s-.01 3.58-.07 4.84c-.05 1.17-.25 1.8-.41 2.23-.22.56-.48.96-.9 1.38-.42.42-.82.68-1.38.9-.42.16-1.06.36-2.23.41-1.26.06-1.64.07-4.84.07s-3.58-.01-4.84-.07c-1.17-.05-1.8-.25-2.23-.41a3.72 3.72 0 0 1-1.38-.9 3.72 3.72 0 0 1-.9-1.38c-.16-.42-.36-1.06-.41-2.23C2.21 15.58 2.2 15.2 2.2 12s.01-3.58.07-4.84c.05-1.17.25-1.8.41-2.23.22-.56.48-.96.9-1.38.42-.42.82-.68 1.38-.9.42-.16 1.06-.36 2.23-.41C8.42 2.21 8.8 2.2 12 2.2Zm0 3.15a6.65 6.65 0 1 0 0 13.3 6.65 6.65 0 0 0 0-13.3Zm0 2.33a4.32 4.32 0 1 1 0 8.64 4.32 4.32 0 0 1 0-8.64Zm6.9-2.6a1.55 1.55 0 1 1-3.1 0 1.55 1.55 0 0 1 3.1 0Z",
  },
  {
    label: "LinkedIn",
    href: "https://www.linkedin.com/company/arcasilesgroup",
    path: "M4.98 3.5a2.5 2.5 0 1 1-.02 5 2.5 2.5 0 0 1 .02-5ZM3 9h4v12H3V9Zm7 0h3.8v1.64h.05c.53-1 1.83-2.06 3.77-2.06 4.03 0 4.78 2.65 4.78 6.1V21h-4v-5.6c0-1.34-.02-3.06-1.87-3.06-1.87 0-2.16 1.46-2.16 2.96V21h-4V9Z",
  },
  {
    label: "GitHub",
    href: "https://github.com/arcasilesgroup",
    path: "M12 1.77a10.23 10.23 0 0 0-3.23 19.94c.51.09.7-.22.7-.5v-1.73c-2.85.62-3.45-1.37-3.45-1.37-.46-1.18-1.14-1.5-1.14-1.5-.93-.63.07-.62.07-.62 1.03.07 1.57 1.06 1.57 1.06.91 1.57 2.4 1.11 2.98.85.1-.66.36-1.11.65-1.37-2.27-.26-4.66-1.14-4.66-5.06 0-1.12.4-2.03 1.05-2.75-.1-.26-.46-1.3.1-2.7 0 0 .86-.28 2.81 1.05a9.77 9.77 0 0 1 5.12 0c1.95-1.33 2.8-1.05 2.8-1.05.57 1.4.21 2.44.11 2.7.65.72 1.05 1.63 1.05 2.75 0 3.93-2.4 4.8-4.68 5.05.37.32.7.94.7 1.9v2.82c0 .28.18.6.7.5A10.23 10.23 0 0 0 12 1.77Z",
  },
  {
    label: "YouTube",
    href: "https://www.youtube.com/@ArcasilesGroup",
    path: "M21.58 7.2a2.5 2.5 0 0 0-1.76-1.77C18.25 5 12 5 12 5s-6.25 0-7.82.42A2.5 2.5 0 0 0 2.42 7.2 26.2 26.2 0 0 0 2 12c0 1.62.14 3.23.42 4.8a2.5 2.5 0 0 0 1.76 1.78C5.75 19 12 19 12 19s6.25 0 7.82-.42a2.5 2.5 0 0 0 1.76-1.77c.28-1.58.42-3.19.42-4.81 0-1.62-.14-3.23-.42-4.8ZM10 15.2V8.8l5.2 3.2-5.2 3.2Z",
  },
] as const;

export const footerLinks = [
  { label: "GitHub", href: site.repository },
  { label: "Releases", href: site.releases },
  { label: "Security", href: "/security" },
  { label: "Privacy", href: "/privacy" },
  { label: "Apache-2.0", href: site.license },
] as const;
