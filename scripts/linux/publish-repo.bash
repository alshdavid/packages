#!/usr/bin/env bash
# Generates and signs the metadata of a package repository, if the packages
# have changed.
#
#   SIGNING_KEY=/path/to/private.asc scripts/linux/publish-repo.bash <apt|dnf> [--upload]
#
# Needs apt-ftparchive (apt-utils) for apt and createrepo_c for dnf.
# Without --upload nothing on GitHub changes. The metadata is left in
# build/linux/<apt|dnf>.
#
#   PUBLIC_KEY   key used to check the result (default: packaging/alshdavid.asc)
set -euo pipefail

LINUX_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$(dirname "$LINUX_DIR")")"
REPO="alshdavid/packages"
SITE_URL="https://alshdavid.github.io/packages/"
RELEASES_URL="https://github.com/$REPO/releases/download/"

KIND="${1:-}"
case "$KIND" in
  apt) FORMAT=deb ;;
  dnf) FORMAT=rpm ;;
  *) echo "Usage: publish-repo.bash <apt|dnf> [--upload]" >&2; exit 1 ;;
esac
UPLOAD=0
[ "${2:-}" != "--upload" ] || UPLOAD=1
OUT_DIR="$ROOT_DIR/build/linux/$KIND"
: "${SIGNING_KEY:?path to the private signing key}"

mkdir -p "$ROOT_DIR/build/linux"
WORK="$(mktemp -d "$ROOT_DIR/build/linux/$KIND-work.XXXXXX")"
export GNUPGHOME="$WORK/gnupg"
cleanup() {
  gpgconf --kill gpg-agent 2>/dev/null || true
  rm -rf "$WORK"
}
trap cleanup EXIT

# The functions below read packages from $WORK/store/{tag}/ and the previous
# metadata, if there is any, from $WORK/current. They write to $WORK/new.

# Prints the SHA256 and path of every package in a metadata directory
list_apt() {
  awk '$1 == "Filename:" { file = $2 } $1 == "SHA256:" { print $2 "  " file }' "$1/Packages"
}

# Whether metadata uses the current addresses, which change if the repo is renamed
addresses_apt() {
  mirrors_txt | cmp -s - "$1/mirrors.txt"
}

# Metadata comes from the site and packages from GitHub Releases
mirrors_txt() {
  printf '%s\ttype:index\n%s\ttype:deb\n' "$SITE_URL" "$RELEASES_URL"
}

generate_apt() {
  # apt-ftparchive takes one directory at a time
  local dir file
  for dir in "$WORK"/store/*/; do
    (cd "$WORK/store" && apt-ftparchive packages "$(basename "$dir")")
  done > "$WORK/new/Packages"
  gzip -9kn "$WORK/new/Packages"
  (cd "$WORK/new" && apt-ftparchive \
    -o APT::FTPArchive::Release::Origin=alshdavid \
    -o APT::FTPArchive::Release::Label=alshdavid \
    -o APT::FTPArchive::Release::Suite=apt/ \
    -o APT::FTPArchive::Release::Codename=apt/ \
    -o APT::FTPArchive::Release::Architectures="amd64 arm64" \
    -o APT::FTPArchive::Release::Acquire-By-Hash=yes \
    release . > "$WORK/Release")
  gpg --batch --quiet --digest-algo SHA512 --clearsign -o "$WORK/new/InRelease" "$WORK/Release"

  # The previous files stay, for anyone whose InRelease is still the old one
  mkdir -p "$WORK/new/by-hash/SHA256" "$WORK/new/by-hash/SHA512"
  for file in "$WORK"/{current,new}/Packages{,.gz}; do
    [ -f "$file" ] || continue
    cp "$file" "$WORK/new/by-hash/SHA256/$(sha256sum "$file" | cut -d' ' -f1)"
    cp "$file" "$WORK/new/by-hash/SHA512/$(sha512sum "$file" | cut -d' ' -f1)"
  done

  mirrors_txt > "$WORK/new/mirrors.txt"
}

# Paths of the metadata files that repomd.xml lists
repomd_files() {
  sed -n 's|.*<location href="\(repodata/[^"/]*\)"/>.*|\1|p' "$1/repodata/repomd.xml"
}

list_dnf() {
  zcat "$1/$(repomd_files "$1" | grep -- '-primary\.xml\.gz$')" | sed -n \
    -e 's|.*<checksum type="sha256" pkgid="YES">\([0-9a-f]*\)</checksum>.*|\1|;T next;h;:next' \
    -e 's|.*<location .*href="\([^"]*\)".*|\1|;T;H;x;s|\n|  |;p'
}

addresses_dnf() {
  zcat "$1/$(repomd_files "$1" | grep -- '-primary\.xml\.gz$')" |
    awk -v base="xml:base=\"$RELEASES_URL\"" '/<location / && !index($0, base) { bad = 1 } END { exit bad }'
}

generate_dnf() {
  local file
  createrepo_c --quiet --no-database --checksum sha256 --general-compress-type gz \
    --baseurl "$RELEASES_URL" --outputdir "$WORK/new" "$WORK/store"
  gpg --batch --quiet --digest-algo SHA512 --armor --detach-sign "$WORK/new/repodata/repomd.xml"

  # The previous files stay, for anyone whose repomd.xml is still the old one
  if [ -d "$WORK/current" ]; then
    repomd_files "$WORK/current" | while read -r file; do
      cp "$WORK/current/$file" "$WORK/new/$file"
    done
  fi
}

found=0
bash "$LINUX_DIR/fetch-metadata.bash" "$KIND" "$WORK/current" || found=$?
case "$found" in
  0 | 4) ;;
  3) [ "$UPLOAD" = "0" ] || exit 0 ;;
  5) echo "Replacing the invalid metadata" ;;
  *) exit 1 ;;
esac

node "$LINUX_DIR/select-packages.mts" "$FORMAT" > "$WORK/selected.tsv"
[ -s "$WORK/selected.tsv" ] || { echo "No packages to publish" >&2; exit 1; }

# SHA256 and path of every package, in the format used by sha256sum
awk -F'\t' '{ sub(/^sha256:/, "", $4); print $4 "  " $1 "/" $2 }' "$WORK/selected.tsv" |
  sort > "$WORK/SHA256SUMS"

if [ "$found" = "0" ]; then
  "list_$KIND" "$WORK/current" | sort > "$WORK/current-SHA256SUMS"
  if cmp -s "$WORK/current-SHA256SUMS" "$WORK/SHA256SUMS" && "addresses_$KIND" "$WORK/current"; then
    echo "UP TO DATE"
    exit 0
  fi
fi

# Uses the addresses users will use, so this also proves that they work
echo "DOWNLOADING $(wc -l < "$WORK/SHA256SUMS") packages"
mkdir "$WORK/store"
cut -d' ' -f3 "$WORK/SHA256SUMS" |
  xargs -P 8 -I{} curl -fsSL --retry 3 --create-dirs -o "$WORK/store/{}" "$RELEASES_URL{}"
(cd "$WORK/store" && sha256sum --check --quiet "$WORK/SHA256SUMS")

echo "GENERATING"
mkdir -m 700 "$GNUPGHOME"
gpg --batch --quiet --import "$SIGNING_KEY"
mkdir "$WORK/new"
"generate_$KIND"
"list_$KIND" "$WORK/new" | sort | diff - "$WORK/SHA256SUMS"
bash "$LINUX_DIR/check-$KIND.bash" "$WORK/new"

if [ "$UPLOAD" = "0" ]; then
  rm -rf "$OUT_DIR"
  mv "$WORK/new" "$OUT_DIR"
  echo "WROTE $OUT_DIR"
  exit 0
fi

echo "UPLOADING"
name="$KIND-metadata-${GITHUB_RUN_ID:?}-${GITHUB_RUN_ATTEMPT:?}.tar.gz"
tar -czf "$WORK/$name" -C "$WORK/new" .
gh release upload "$KIND" --repo "$REPO" "$WORK/$name"

# Keep the newest two
gh api "repos/$REPO/releases/tags/$KIND" > "$WORK/release.json"
jq -r --arg kind "$KIND" '
  [.assets[] | select(.name | test("^" + $kind + "-metadata-.*\\.tar\\.gz$"))]
  | sort_by(.created_at, .id) | reverse | .[2:][] | [.id, .name] | @tsv' "$WORK/release.json" |
  while IFS=$'\t' read -r id old; do
    echo "DELETING $old"
    gh api -X DELETE "repos/$REPO/releases/assets/$id"
  done
