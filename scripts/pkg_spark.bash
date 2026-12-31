set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
TMP_DIR="$ROOT_DIR/tmp"
PATH="$SCRIPT_DIR/platform:$PATH"

PACKAGE="spark"
REPO="alshlabs/spark"
VERSION="$(gh release view --json tagName --repo "$REPO" --jq .tagName)"
OUT_DIR="$ROOT_DIR/binaries/$PACKAGE-$VERSION"

rm -rf "$TMP_DIR/download" "$TMP_DIR/binaries" "$OUT_DIR"

if [ "$(gh-release-exists alshdavid/packages "$PACKAGE-$VERSION")" = "true" ]; then
  echo Already Up To Date
  exit 0
fi

mkdir -p "$TMP_DIR/download" "$TMP_DIR/binaries" "$OUT_DIR"
# The licence must accompany every copy, and upstream's archives don't have it
wget -q -O "$TMP_DIR/download/LICENSE.md" "https://raw.githubusercontent.com/$REPO/refs/tags/$VERSION/LICENSE.md"

for PLATFORM in linux-amd64 linux-arm64 macos-arm64 windows-amd64 windows-arm64; do
  echo "REPACKING $PLATFORM"
  DIR="$TMP_DIR/binaries/$PLATFORM"
  wget -q -O "$TMP_DIR/download/$PLATFORM.tar.gz" "https://github.com/$REPO/releases/download/$VERSION/$PACKAGE-$PLATFORM.tar.gz"
  vacpack extract --output "$DIR" "$TMP_DIR/download/$PLATFORM.tar.gz"
  cp "$TMP_DIR/download/LICENSE.md" "$DIR/"
  for FORMAT in tar.gz tar.xz zip; do
    vacpack compress --output "$OUT_DIR/$PACKAGE-$VERSION-$PLATFORM.$FORMAT" --cwd "$DIR" .
  done
done

echo "{\"package\":\"$PACKAGE\",\"version\":\"$VERSION\"}" > "$OUT_DIR/meta.json"

rm -rf "$TMP_DIR/download" "$TMP_DIR/binaries"
