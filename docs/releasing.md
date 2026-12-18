# Releasing Spacebar

Releases are cut from a `v*` tag and published as a GitHub Release by
`.github/workflows/release.yml`. No Apple Developer account is involved: the app is signed ad
hoc and not notarized (plan §4.4), so an Apple silicon Mac runs it, and the only Gatekeeper
step is the one-time "Open Anyway" a manual download needs. The zip carries `Spacebar.app`, which
Finder, Spotlight, the Dock and the app window show as **Arcasiles Spacebar** with its amber
keycap icon; the application menu keeps the short name **Spacebar**.

Two channels install that release:

- **Homebrew cask in `arcasilesgroup/homebrew-tap`** (the main channel). It downloads the
  release's zip, checks its SHA-256, installs `Spacebar.app` into `/Applications`, removes the
  quarantine attribute and registers the embedded extension with `pluginkit -a`, so the app
  opens with no Gatekeeper warning and Quick Look answers before the first launch. It consumes
  the artifacts below.
- **The zip on the GitHub Release** (the alternative for a manual install). A manual
  download carries the quarantine attribute, so Gatekeeper asks for "Open Anyway" once; see
  [Installing from the zip](#installing-from-the-zip).

## How to cut a release

1. Make sure the commit you are tagging is on `main` and CI is green.
2. Check that `MARKETING_VERSION` in `project.yml` is the version you are tagging. The tag and
   the version must match (`v0.1.1` ↔ `0.1.1`): the workflow fails before building if they do
   not, so a zip, a release and a formula can never name different versions. Bump it in its own
   PR if it has not been bumped.
3. Tag the commit on `main` and push the tag:

   ```sh
   git tag -a v0.1.1 -m "Arcasiles Spacebar 0.1.1"
   git push origin v0.1.1
   ```

   Pushing the tag starts the `release` workflow. No secret is configured: the workflow's own
   `GITHUB_TOKEN` mints the attestation and creates the release. (A tag pushed by another
   workflow using `GITHUB_TOKEN` starts nothing; push it as a person or from a checkout.)

4. Watch the run and the release page:

   ```sh
   gh run watch --workflow release.yml
   gh release view v0.1.1
   ```

To retry a failed run for an existing tag, dispatch the workflow with the tag:

```sh
gh workflow run release.yml -f tag=v0.1.1
```

A draft that a failed run left behind is resumed: the run re-attaches the zip, the SBOM and
`SHA256SUMS` to that draft and publishes it once all three are there.

The workflow refuses to publish when anything disagrees: the tag does not name the checked-out
commit, the commit is not on `main`, the tag and `MARKETING_VERSION` differ, the release is
already published (assets are append-only), the app or extension is not signed ad hoc or
carries `get-task-allow`, the app lacks `AppIcon.icns`, `Assets.car`, `CFBundleIconName: AppIcon`
or its `Arcasiles Spacebar` display name and `Spacebar` bundle name, the zip's digest does not
match the build job's output, or the attestation does not verify.

## What a release produces

| Asset | What it is |
| --- | --- |
| `Spacebar-<version>.zip` | `Spacebar.app` (shown as Arcasiles Spacebar in Finder, Spotlight, the Dock and its window, with its app icon) with `SpacebarPreview.appex` embedded, ad hoc signed, packed with `ditto -c -k --keepParent`. |
| `SHA256SUMS` | The SHA-256 of the zip and of the SBOM, in `sha256sum` format. |
| `Spacebar-<version>.cdx.json` | CycloneDX 1.5 SBOM: Spacebar itself (Apache-2.0), the five SwiftPM dependencies pinned in `Package.resolved` with their versions, revisions and licences, and the thirty-nine tree-sitter grammars `Grammars/grammars.json` pins. |
| Build-provenance attestation | Not a file: `actions/attest-build-provenance` registers the zip's digest against this repository, `.github/workflows/release.yml` and the tagged commit. |
| Release notes | Rendered from `.github/release-notes.md`: what the app is, how to install, the first-launch extension step, the Gatekeeper note and the verification commands. |

The SBOM can be regenerated from a checkout:

```sh
swift run generate-sbom --version 0.1.1 --output Spacebar-0.1.1.cdx.json
```

## Verifying a release

Download the zip, `SHA256SUMS` and the SBOM into one folder, then:

```sh
sha256sum -c SHA256SUMS
gh attestation verify Spacebar-0.1.1.zip --repo arcasilesgroup/spacebar
```

`sha256sum` comes from GNU coreutils; on a stock Mac use `shasum -a 256 -c SHA256SUMS`, which
checks the same file. To check only the zip when the SBOM is not beside it, use
`sha256sum -c --ignore-missing SHA256SUMS`.

`gh attestation verify` exits 0 and prints the attestation's subject, repository and signer
workflow when the zip was built by the release workflow in `arcasilesgroup/spacebar` from the
tagged commit. It exits non-zero for a rebuilt or altered zip.

The signature is ad hoc — there is no Developer ID yet — so check what "ad hoc" means rather
than expecting an Apple authority:

```sh
codesign -dv /Applications/Spacebar.app 2>&1
codesign --verify --deep --strict /Applications/Spacebar.app
```

`codesign -dv` prints `Signature=adhoc`, `flags=0x2(adhoc)` and `TeamIdentifier=not set`; the
embedded extension reports the same identity:

```sh
codesign -dv /Applications/Spacebar.app/Contents/PlugIns/SpacebarPreview.appex 2>&1
```

`codesign --verify --deep --strict` prints "valid on disk" and "satisfies its Designated
Requirement".

## Installing from the zip

The Homebrew cask in `arcasilesgroup/homebrew-tap` is the main channel; the zip on the
release is the alternative channel for a manual install.

1. Download `Spacebar-<version>.zip`, `SHA256SUMS` and `Spacebar-<version>.cdx.json` into one
   folder and verify them as above.
2. Unzip it (`ditto -x -k Spacebar-0.1.1.zip .` or double-click it in Finder) and move
   `Spacebar.app` to `/Applications`.
3. Open `/Applications/Spacebar.app` once so macOS registers the Quick Look extension it embeds.
   macOS registers the extension of the app bundle it has opened, not of every copy on disk: a
   copy left in a build folder, a download folder or a Homebrew prefix under
   `$(brew --prefix spacebar)/Spacebar.app` does not register until it is moved to
   `/Applications` and opened there. That location also keeps the registration valid after an
   upgrade, because a Homebrew prefix is a symlink into a versioned `Cellar` folder that every
   upgrade replaces. The app's onboarding window says whether the extension is active, switched
   off, not registered or covered by another previewer such as QLMarkdown, and offers the step
   that fixes it, including a **Register Extension** button that runs `pluginkit -a` on the
   embedded extension of the running copy. Closing the app's last window quits it: the app is
   needed once for that registration, and after that for onboarding, preferences and the files it
   opens in its own window, while the Quick Look extension keeps previewing with the app closed.
   If needed, turn the extension on under
   **System Settings › General › Login Items & Extensions › Quick Look**.
4. Select a code or Markdown file in Finder and press Space. `.ts`, `.mts` and large files,
   which Quick Look does not hand to preview extensions, open in the app's own window, from
   Finder, the command line or the `Preview with Arcasiles Spacebar` service, which launches the
   app when it is closed.

### Quarantine and Gatekeeper

A browser or Homebrew cask marks the download with `com.apple.quarantine`, and an ad-hoc
signed app cannot pass Gatekeeper. The first launch after a manual download shows a warning
that the app was not opened. Open **System Settings › Privacy & Security**, click **Open
Anyway** within the next hour and confirm with your password; the app then stays an exception.
macOS 15 and later no longer offer Control-click to bypass the warning. `xattr -dr
com.apple.quarantine /Applications/Spacebar.app` also removes the attribute on macOS 26, but
Apple does not document that as the way through. The Homebrew cask removes the attribute in
its `postflight` step, so an installed copy opens with no warning; the formula the cask
replaces avoided it because formulas set no quarantine attribute.

## The website

The launch site lives in `site/` and is built with Astro 7. Its page reads the version from
`project.yml` above and the language list from the Swift catalogue, so a release version and the
site cannot disagree. Build it with `npm ci --prefix site && npm run build --prefix site`; the
Cloudflare Pages deployment, the `spacebar` project and the DNS/custom-domain steps for
`spacebar.arcasiles.com` are in [site/README.md](../site/README.md).

## Not in this pipeline yet

The Developer ID signature, notarization, a DMG that opens with a double click and Sparkle
updates arrive with Apple Developer enrollment (F7). Until then the zip, its checksum, its SBOM
and its attestation are what every channel consumes.
