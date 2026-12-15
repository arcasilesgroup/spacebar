# Trademarks and brand assets

"Arcasiles" and "Arcasiles Spacebar" are trademarks of Arcasiles Group. The Apache License 2.0
grants no right to them (section 6), so a fork of this repository carries its own name.

Three things live here that the Apache License does not cover:

- **`Brand/`** holds the Arcasiles logo as vector artwork: the file this product draws at the
  bottom of every preview. It belongs to the Arcasiles Brand Kit, it is licensed only for
  products of Arcasiles Group, and its terms are in [`Brand/LICENSE`](Brand/LICENSE). `NOTICE`
  says the same thing to a reader of the code. The launch site's copies of the same logo, the
  trimmed wordmark in `site/public/logos/`, are the same brand material, under its own licence in
  [`site/public/logos/LICENSE`](site/public/logos/LICENSE).
- **The app icon.** `HostApp/Assets.xcassets/AppIcon.appiconset` is the product's brand mark,
  the amber keycap Finder, Spotlight and the Dock show. It belongs to the Arcasiles Brand Kit
  like `Brand/`. A fork replaces the asset set with its own icon and replaces or removes
  `Tools/AppIcon/GenerateAppIcon.swift`, the generator that draws Arcasiles' artwork.
- **The name and the signature in the application.** Every preview with room for it keeps the
  signature at its bottom until the host app's “Show the Arcasiles signature” preference turns
  it off, and a panel too short for the band plus text hides it; the preference hides the seal
  in both the Quick Look extension and the app's own window.

A fork removes `Brand/` and the site's logo copies in `site/public/logos/`, which needs no code
changes: `project.yml` copies the folder into the app and the extension only when it is there,
so the project still generates, the app still builds, and a build without `Brand/` shows no
seal: every preview is simply drawn without a signature. The site builds without its copies too,
and simply carries no Arcasiles logo. The tests and the CI steps that check the artwork skip,
saying why, in a tree without `Brand/`. A fork also replaces the app icon catalog with its own
artwork, updating or removing `Tools/AppIcon/GenerateAppIcon.swift` and the identity test in
`Tests/ProjectRulesTests/AppIdentityTests.swift` that runs the generator and compares its output
with the catalog.

Replacing the brand is a different job: rename the product, remove `Brand/`, and drop the code
that draws the signature — `BrandColor`, `PreviewSeal`, `SealLogoVariant`, `SealArtwork`,
`PreviewSignature`, `PreviewSignatureSource` and `PreviewSealView` in `Sources/PreviewRendering/`,
plus `HostSignature` and the extension's signature closure. The rendering of a document never
depends on any of it.

The licence of the code itself is in [`LICENSE`](LICENSE).
