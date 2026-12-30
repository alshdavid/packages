# Plan: host the apt and dnf repositories on GitHub Releases

**Status:** not in use. The repositories are hosted on GitHub Pages. This was
built and tested on 2026-12-30, then set aside. The full change is in
[release-hosted-repos.patch](release-hosted-repos.patch).

## Goal

Serve the public key and repository metadata from release assets that are
updated in place, so that setup does not depend on the Pages URL. The packages
themselves are already served from releases.

```bash
# apt
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://github.com/alshdavid/mirrors/releases/download/apt/alshdavid.asc | sudo tee /etc/apt/keyrings/alshdavid.asc >/dev/null
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/alshdavid.asc] mirror+https://github.com/alshdavid/mirrors/releases/download/apt/mirrors.txt apt/" \
  | sudo tee /etc/apt/sources.list.d/alshdavid.list
sudo apt update && sudo apt install just

# dnf
sudo curl -fsSL -o /etc/yum.repos.d/alshdavid.repo https://github.com/alshdavid/mirrors/releases/download/dnf/alshdavid.repo
sudo dnf install gh
```

## Findings

- **It works for both.** apt and dnf follow GitHub's download redirects. The
  redirect is sent with `no-cache`, so replaced assets should show up at once.
- **dnf needs its own metadata release.** dnf always requests
  `{baseurl}/repodata/repomd.xml`, and asset names cannot contain `/`. Tags can,
  so the metadata goes in a release tagged `rpm/repodata`, with the baseurl
  ending in `/download/rpm/`.
- **That tag cannot be `dnf/repodata`.** Git does not allow it while a `dnf` tag
  exists.
- **apt loses by-hash downloads.** They need subdirectories, so `InRelease` must
  not set `Acquire-By-Hash`.
- **Assets cannot be overwritten.** Each changed file is uploaded as
  `new.{name}`, then the old one is deleted and the new one renamed.
- **Release notes must be empty.** `generate-package-index.mts` parses any
  non-empty release body as JSON, so other text would break the site build.
- **Immutable releases must stay off** in the repo settings (they were off on
  2026-12-30).

## Tradeoff

A Pages deploy switches every file at once. Release assets are replaced one at a
time, so for a few seconds during an update `apt update` or a dnf refresh can
fail with a 404, hash or signature error. Running it again fixes it. This only
happens when the packages change.

## Design

| Release tag | Assets |
|---|---|
| `apt` | `alshdavid.asc`, `mirrors.txt`, `InRelease`, `Packages`, `Packages.gz` |
| `dnf` | `alshdavid.asc`, `alshdavid.repo` |
| `rpm/repodata` | `repomd.xml`, `repomd.xml.asc` and the files they list |

- `sync-release.bash` (new) makes a release match a directory. It creates the
  release if needed, replaces only changed files, does `InRelease` and
  `repomd.xml` last, and deletes anything else in the release.
- `publish-repo.bash` publishes with it instead of uploading a
  `*-metadata-*.tar.gz` archive.
- `fetch-metadata.bash` reads the assets back. Missing or invalid metadata is
  generated again, which repairs an interrupted upload.
- Pages keeps serving copies at the old URLs for existing users.

## What was tested

- Installs on Debian stable, Ubuntu 22.04 and 24.04, Fedora and Amazon Linux
  2023, on amd64. A local server stood in for the new release assets, with
  metadata signed by a throwaway key.
- First publish, no change, changed packages and an interrupted upload, against
  a simulated GitHub API.

Not tested: uploads and renames on the real GitHub API, installs from the live
URLs, and arm64.

## Rollout

1. Apply the patch. If `main` has moved on, `--3way` leaves conflicts to resolve.

   ```bash
   git apply --3way docs/release-hosted-repos.patch
   ```

2. Commit everything **except `README.md`** and push. The new URLs return 404
   until the workflow has run. The first run also deletes the old
   `*-metadata-*.tar.gz` archives from the `apt` and `dnf` releases.
3. When the workflow has finished, check the live repositories, including once
   on an arm64 machine:

   ```bash
   testing/apt.bash
   testing/dnf.bash
   IMAGE=ubuntu:24.04 testing/apt.bash
   IMAGE=amazonlinux:2023 testing/dnf.bash
   ```

4. Commit and push `README.md`.
5. Run the workflow again. `publish-apt` and `publish-dnf` should print
   `UP TO DATE` and upload nothing.

Existing apt users move to the release assets by themselves, because the
`mirrors.txt` on Pages then points there. Existing dnf users stay on the Pages
copy until they download `alshdavid.repo` again, so keep the "Copy apt and dnf
repositories" workflow step.

## Rolling back

Revert the commits and push. The old scripts find no metadata archive in the
`apt` and `dnf` releases, so they generate and sign a new one and Pages serves
it again. Anyone who set up with the release URLs would keep using the assets
left there, which would no longer be updated. They need to set up again with the
Pages URLs, so avoid rolling back once the README has changed.
