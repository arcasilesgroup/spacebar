Arcasiles Spacebar gives macOS Quick Look native previews of code and Markdown. The preview is
drawn with AppKit and TextKit, not with a web view, so a previewed file cannot run a script,
load a remote image or call a server. Finder, Spotlight, the Dock and the app window show the
app as **Arcasiles Spacebar**, with its amber keycap icon; the application menu keeps the short
name **Spacebar**.

This build is signed **ad hoc** and is not notarized: there is no Apple Developer ID yet. It
needs macOS 15 or later.

## Install

The Homebrew formula in `arcasilesgroup/homebrew-tap` is the main channel. It downloads this
release's zip, checks its SHA-256 and installs `Spacebar.app` under
`$(brew --prefix spacebar)/Spacebar.app`, without setting the quarantine attribute, so the app
opens with no Gatekeeper warning:

```sh
brew install arcasilesgroup/tap/spacebar
open "$(brew --prefix spacebar)/Spacebar.app"
```

The zip on this release is the alternative channel for a manual install:

1. Download `Spacebar-{{VERSION}}.zip`, `Spacebar-{{VERSION}}.cdx.json` and `SHA256SUMS` into one folder.
2. Verify the download (below).
3. Unzip it and move `Spacebar.app` to `/Applications`.

Copying `Spacebar.app` to `/Applications` first and opening it from there is recommended for a
stable registration: macOS automatically registers the extension of the app it opens and does
not scan a Homebrew prefix, a build folder or a download folder for one, while `pluginkit -a`
can register the embedded extension directly without opening the app. Opening a copy under a
Homebrew prefix points the registration at the versioned `Cellar` folder that each `brew
upgrade` replaces. After `brew upgrade spacebar`, copy the updated `Spacebar.app` to
`/Applications` again and open it once from there.

## First launch

1. Open `Spacebar.app` once — `/Applications/Spacebar.app` after copying it there, or the
   Homebrew copy at `$(brew --prefix spacebar)/Spacebar.app` — so macOS registers the Quick Look
   extension it embeds. The app's onboarding window shows whether the extension is active,
   switched off, not registered or covered by another previewer such as QLMarkdown, and says
   when the running app is outside `/Applications` with the step that fixes it. Closing the app's
   last window quits it: the app is needed once for that registration, and after that for
   onboarding, preferences and the files it opens in its own window, while the Quick Look
   extension keeps previewing with the app closed.
2. If System Settings has not enabled the extension, turn it on under **General › Login Items &
   Extensions › Quick Look**.
3. Select a code or Markdown file in Finder and press Space. `.ts`, `.mts` and large files,
   which Quick Look does not hand to preview extensions, open in the app's own window from
   Finder, the command line or the `Preview with Arcasiles Spacebar` service, which launches
   the app when it is closed.

## Gatekeeper and manual downloads

A manual download carries the quarantine attribute, and an ad-hoc signed app cannot pass
Gatekeeper. The first launch shows a warning that the app was not opened; open **System
Settings › Privacy & Security**, click **Open Anyway** within the next hour and confirm with
your password. macOS 15 and later no longer offer Control-click as a way around it.
`xattr -dr com.apple.quarantine /Applications/Spacebar.app` also removes the attribute, but
Apple does not document it as the way through. The Homebrew formula does not quarantine the
app, which is why it is the main channel.

## Verify

```sh
sha256sum -c SHA256SUMS
gh attestation verify Spacebar-{{VERSION}}.zip --repo arcasilesgroup/spacebar
```

On a Mac without GNU coreutils, `shasum -a 256 -c SHA256SUMS` checks the same file.

- `SHA256SUMS` holds the SHA-256 of the zip and of the SBOM.
- `Spacebar-{{VERSION}}.cdx.json` is the CycloneDX SBOM of what the zip carries: the five
  SwiftPM dependencies and the compiled tree-sitter grammars, with their versions and licences.
- `gh attestation verify` checks the zip's build provenance: it was built by
  `.github/workflows/release.yml` in `arcasilesgroup/spacebar` from the tagged commit.
- The signature is ad hoc. `codesign -dv /Applications/Spacebar.app` prints `Signature=adhoc`
  and `TeamIdentifier=not set`; `codesign --verify --deep --strict /Applications/Spacebar.app`
  passes on disk.

The full install and verification notes live in `docs/releasing.md`.
