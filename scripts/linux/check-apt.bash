#!/usr/bin/env bash
# Checks that apt repository metadata is complete and signed by our key.
#
#   scripts/linux/check-apt.bash <directory with InRelease>
#
#   PUBLIC_KEY   key the metadata must be signed by (default: packaging/alshdavid.asc)
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PUBLIC_KEY="${PUBLIC_KEY:-$ROOT_DIR/packaging/alshdavid.asc}"
DIR="$1"

TEMP="$(mktemp -d)"
trap 'rm -rf "$TEMP"' EXIT

gpg --homedir "$TEMP" --batch --quiet --dearmor < "$PUBLIC_KEY" > "$TEMP/key.gpg"
# Writes out the signed text, so that nothing outside the signature is trusted
gpgv --quiet --keyring "$TEMP/key.gpg" --output "$TEMP/Release" "$DIR/InRelease" 2> "$TEMP/gpgv.log" || {
  cat "$TEMP/gpgv.log" >&2
  exit 1
}

for file in Packages Packages.gz; do
  sha512="$(awk -v file="$file" '
    /^[^ ]/ { section = $1 }
    section == "SHA512:" && $3 == file { print $1 }' "$TEMP/Release")"
  [ -n "$sha512" ] || { echo "$file is not listed in InRelease" >&2; exit 1; }
  # apt downloads the by-hash copy
  sha512sum --check --quiet <<< "$sha512  $DIR/$file
$sha512  $DIR/by-hash/SHA512/$sha512"
done

[ -s "$DIR/mirrors.txt" ] || { echo "mirrors.txt is missing" >&2; exit 1; }
