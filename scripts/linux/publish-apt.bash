#!/usr/bin/env bash
# Generates and signs the apt repository metadata, if the packages have changed.
#
#   SIGNING_KEY=/path/to/private.asc scripts/linux/publish-apt.bash [--upload]
#
# Needs apt-ftparchive (apt-utils). Without --upload nothing on GitHub changes.
# The metadata is left in build/linux/apt.
#
#   PUBLIC_KEY   key used to check the result (default: packaging/alshdavid.asc)
set -euo pipefail

LINUX_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$(dirname "$LINUX_DIR")")"
OUT_DIR="$ROOT_DIR/build/linux/apt"
REPO="alshdavid/mirrors"
SITE_URL="https://alshdavid.github.io/mirrors/"
RELEASES_URL="https://github.com/$REPO/releases/download/"

: "${SIGNING_KEY:?path to the private signing key}"
UPLOAD=0
[ "${1:-}" != "--upload" ] || UPLOAD=1

mkdir -p "$ROOT_DIR/build/linux"
WORK="$(mktemp -d "$ROOT_DIR/build/linux/apt-work.XXXXXX")"
export GNUPGHOME="$WORK/gnupg"
cleanup() {
  gpgconf --kill gpg-agent 2>/dev/null || true
  rm -rf "$WORK"
}
trap cleanup EXIT

found=0
bash "$LINUX_DIR/fetch-metadata.bash" apt "$WORK/current" || found=$?
case "$found" in
  0 | 4) ;;
  3) [ "$UPLOAD" = "0" ] || exit 0 ;;
  5) echo "Replacing the invalid metadata" ;;
  *) exit 1 ;;
esac

node "$LINUX_DIR/select-packages.mts" deb > "$WORK/selected.tsv"
[ -s "$WORK/selected.tsv" ] || { echo "No packages to publish" >&2; exit 1; }

# Path and SHA256 of every package, in the format used by sha256sum
awk -F'\t' '{ sub(/^sha256:/, "", $4); print $4 "  " $1 "/" $2 }' "$WORK/selected.tsv" |
  sort > "$WORK/SHA256SUMS"

list_packages() {
  awk '$1 == "Filename:" { file = $2 } $1 == "SHA256:" { print $2 "  " file }' "$1" | sort
}

if [ "$found" = "0" ] && list_packages "$WORK/current/Packages" | cmp -s - "$WORK/SHA256SUMS"; then
  echo "UP TO DATE"
  exit 0
fi

# Uses the addresses apt will use, so this also proves that they work
echo "DOWNLOADING $(wc -l < "$WORK/SHA256SUMS") packages"
mkdir "$WORK/store"
cut -d' ' -f3 "$WORK/SHA256SUMS" |
  xargs -P 8 -I{} curl -fsSL --retry 3 --create-dirs -o "$WORK/store/{}" "$RELEASES_URL{}"
(cd "$WORK/store" && sha256sum --check --quiet "$WORK/SHA256SUMS")

echo "GENERATING"
mkdir "$WORK/apt"
# apt-ftparchive takes one directory at a time
for dir in "$WORK"/store/*/; do
  (cd "$WORK/store" && apt-ftparchive packages "$(basename "$dir")")
done > "$WORK/apt/Packages"
list_packages "$WORK/apt/Packages" | diff - "$WORK/SHA256SUMS"
gzip -9kn "$WORK/apt/Packages"
(cd "$WORK" && apt-ftparchive \
  -o APT::FTPArchive::Release::Origin=alshdavid \
  -o APT::FTPArchive::Release::Label=alshdavid \
  -o APT::FTPArchive::Release::Suite=apt/ \
  -o APT::FTPArchive::Release::Codename=apt/ \
  -o APT::FTPArchive::Release::Architectures="amd64 arm64" \
  -o APT::FTPArchive::Release::Acquire-By-Hash=yes \
  release apt > "$WORK/Release")

echo "SIGNING"
mkdir -m 700 "$GNUPGHOME"
gpg --batch --quiet --import "$SIGNING_KEY"
gpg --batch --quiet --digest-algo SHA512 --clearsign -o "$WORK/apt/InRelease" "$WORK/Release"

# The previous files stay, for anyone whose InRelease is still the old one
mkdir -p "$WORK/apt/by-hash/SHA256" "$WORK/apt/by-hash/SHA512"
for file in "$WORK"/{current,apt}/Packages{,.gz}; do
  [ -f "$file" ] || continue
  cp "$file" "$WORK/apt/by-hash/SHA256/$(sha256sum "$file" | cut -d' ' -f1)"
  cp "$file" "$WORK/apt/by-hash/SHA512/$(sha512sum "$file" | cut -d' ' -f1)"
done

# Metadata comes from the site and packages from GitHub Releases
printf '%s\ttype:index\n%s\ttype:deb\n' "$SITE_URL" "$RELEASES_URL" > "$WORK/apt/mirrors.txt"

bash "$LINUX_DIR/check-apt.bash" "$WORK/apt"

if [ "$UPLOAD" = "0" ]; then
  rm -rf "$OUT_DIR"
  mv "$WORK/apt" "$OUT_DIR"
  echo "WROTE $OUT_DIR"
  exit 0
fi

echo "UPLOADING"
name="apt-metadata-${GITHUB_RUN_ID:?}-${GITHUB_RUN_ATTEMPT:?}.tar.gz"
tar -czf "$WORK/$name" -C "$WORK/apt" .
gh release upload apt --repo "$REPO" "$WORK/$name"

# Keep the newest two
gh api "repos/$REPO/releases/tags/apt" > "$WORK/release.json"
jq -r '[.assets[] | select(.name | test("^apt-metadata-.*\\.tar\\.gz$"))]
  | sort_by(.created_at, .id) | reverse | .[2:][] | [.id, .name] | @tsv' "$WORK/release.json" |
  while IFS=$'\t' read -r id old; do
    echo "DELETING $old"
    gh api -X DELETE "repos/$REPO/releases/assets/$id"
  done
