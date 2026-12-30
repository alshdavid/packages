#!/usr/bin/env bash
# Downloads the newest valid repository metadata and unpacks it.
#
#   scripts/linux/fetch-metadata.bash <apt|dnf> <new directory>
#
# Exit codes:
#   0   unpacked
#   3   the release does not exist, so the repository has not been launched
#   4   the release exists but has no metadata yet
#   5   there is metadata, but none of it is valid
#   any other   error, such as a failed request
set -euo pipefail

LINUX_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="alshdavid/packages"
KIND="$1"
OUT="$2"
CHECK="$LINUX_DIR/check-$KIND.bash"

[ -f "$CHECK" ] || { echo "Unknown repository: $KIND" >&2; exit 1; }
[ ! -e "$OUT" ] || { echo "$OUT already exists" >&2; exit 1; }

TEMP="$(mktemp -d)"
trap 'rm -rf "$TEMP"' EXIT

if ! gh api "repos/$REPO/releases/tags/$KIND" > "$TEMP/release.json" 2> "$TEMP/error"; then
  if grep -qF "(HTTP 404)" "$TEMP/error"; then
    echo "::notice::There is no \"$KIND\" release"
    exit 3
  fi
  cat "$TEMP/error" >&2
  exit 1
fi

# Newest first
jq -r --arg kind "$KIND" '
  [.assets[] | select(.state == "uploaded")
    | select(.name | test("^" + $kind + "-metadata-.*\\.tar\\.gz$"))]
  | sort_by(.created_at, .id) | reverse | .[] | [.id, .name] | @tsv' \
  "$TEMP/release.json" > "$TEMP/assets"

if [ ! -s "$TEMP/assets" ]; then
  echo "::warning::The \"$KIND\" release has no metadata yet"
  exit 4
fi

while IFS=$'\t' read -r id name <&3; do
  # A failed download is an error. Falling back would undo the last update.
  gh api -H "Accept: application/octet-stream" "repos/$REPO/releases/assets/$id" > "$TEMP/$name"
  mkdir "$TEMP/$id"
  if tar -xzf "$TEMP/$name" -C "$TEMP/$id" --no-same-owner && bash "$CHECK" "$TEMP/$id"; then
    echo "FOUND $name"
    mkdir -p "$(dirname "$OUT")"
    mv "$TEMP/$id" "$OUT"
    exit 0
  fi
  echo "::warning::$name is not valid"
done 3< "$TEMP/assets"

echo "::error::The \"$KIND\" release has no valid metadata"
exit 5
