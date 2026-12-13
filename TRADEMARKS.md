# Trademarks and brand assets

"Arcasiles" and "Arcasiles Spacebar" are trademarks of Arcasiles Group. The Apache License 2.0
grants no right to them (section 6), so a fork of this repository carries its own name.

Two things live here that the Apache License does not cover:

- **`Brand/`** holds the Arcasiles logo as vector artwork: the file this product draws at the
  end of every preview. It belongs to the Arcasiles Brand Kit, it is licensed only for products
  of Arcasiles Group, and its terms are in [`Brand/LICENSE`](Brand/LICENSE). `NOTICE` says the
  same thing to a reader of the code.
- **The name and the signature in the application.** Every preview ends with the signature, and
  no setting hides it yet: the one for a person sharing a screen or recording arrives with the
  app's preferences in F4.

A fork removes `Brand/`. `project.yml` copies the folder into the extension only when it is
there, so the project still generates, the app still builds, and a build without `Brand/` shows no seal:
every preview is simply drawn without a signature. No code changes, and nothing else in the
product depends on the brand: the tests and the CI steps that check the artwork skip, saying
why, in a tree without `Brand/`.

Replacing the brand is a different job: rename the product, remove `Brand/`, and drop the
code that draws the signature (`PreviewSeal`, `PreviewSignature`, `SealArtwork` and
`PreviewSealView` in `Sources/PreviewRendering/`). The rendering of a document
never depends on any of it.

The licence of the code itself is in [`LICENSE`](LICENSE).
