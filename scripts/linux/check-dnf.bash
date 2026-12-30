#!/usr/bin/env bash
# Checks that dnf repository metadata is complete and signed by our key.
#
#   scripts/linux/check-dnf.bash <directory with repodata>
#
#   PUBLIC_KEY   key the metadata must be signed by (default: packaging/alshdavid.asc)
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PUBLIC_KEY="${PUBLIC_KEY:-$ROOT_DIR/packaging/alshdavid.asc}"
DIR="$1"
REPOMD="$DIR/repodata/repomd.xml"

TEMP="$(mktemp -d)"
trap 'rm -rf "$TEMP"' EXIT

gpg --homedir "$TEMP" --batch --quiet --dearmor < "$PUBLIC_KEY" > "$TEMP/key.gpg"
gpgv --quiet --keyring "$TEMP/key.gpg" "$REPOMD.asc" "$REPOMD" 2> "$TEMP/gpgv.log" || {
  cat "$TEMP/gpgv.log" >&2
  exit 1
}

# <checksum> is the file as downloaded, <open-checksum> is its contents
awk -F'[<>"]' -v dir="$DIR" '
  $2 == "checksum type=" { sha256 = $5 }
  $2 == "location href=" { print sha256 "  " dir "/" $3 }' "$REPOMD" > "$TEMP/SHA256SUMS"
for kind in primary filelists other; do
  grep -q -- "-$kind\.xml\.gz$" "$TEMP/SHA256SUMS" || { echo "$kind is not listed in repomd.xml" >&2; exit 1; }
done
[ "$(wc -l < "$TEMP/SHA256SUMS")" = "$(grep -c '<data ' "$REPOMD")" ] || {
  echo "Could not read every entry in repomd.xml" >&2
  exit 1
}
sha256sum --check --quiet "$TEMP/SHA256SUMS"
