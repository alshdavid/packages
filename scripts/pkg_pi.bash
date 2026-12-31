set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
TMP_DIR="$ROOT_DIR/tmp"
PATH="$SCRIPT_DIR/platform:$PATH"

# Pi in a wrapper, from alshlabs/binutils
PACKAGE="pi"
REPO="alshlabs/binutils"
TAG="pi-v$(binutils-version pi)"

# The wrapper has its own version, but packages use the version of the Pi inside
# it. A new wrapper with the same Pi is therefore not mirrored
VERSION="$(curl -fsSL --retry 3 "https://raw.githubusercontent.com/$REPO/refs/tags/$TAG/cmd/pi/pi_version")"
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Unexpected version: ${VERSION:0:100}" >&2
  exit 1
fi
OUT_DIR="$ROOT_DIR/binaries/$PACKAGE-$VERSION"

rm -rf "$TMP_DIR/download" "$TMP_DIR/binaries" "$OUT_DIR"

if [ "$(gh-release-exists alshdavid/packages "$PACKAGE-$VERSION")" = "true" ]; then
  echo Already Up To Date
  exit 0
fi

mkdir -p "$TMP_DIR/download" "$TMP_DIR/binaries" "$OUT_DIR"
# The archives don't include the licences of the wrapper and Pi
wget -q -O "$TMP_DIR/download/LICENSE" "https://raw.githubusercontent.com/$REPO/refs/tags/$TAG/LICENSE"
wget -q -O "$TMP_DIR/download/LICENSE.pi" "https://raw.githubusercontent.com/earendil-works/pi/refs/tags/v$VERSION/LICENSE"

for PLATFORM in linux-amd64 linux-arm64 macos-arm64 windows-amd64 windows-arm64; do
  echo "REPACKING $PLATFORM"
  DIR="$TMP_DIR/binaries/$PLATFORM"
  wget -q -O "$TMP_DIR/download/$PLATFORM.tar.gz" "https://github.com/$REPO/releases/download/$TAG/pi-$PLATFORM.tar.gz"
  vacpack extract --output "$DIR" "$TMP_DIR/download/$PLATFORM.tar.gz"
  cp "$TMP_DIR/download/LICENSE" "$TMP_DIR/download/LICENSE.pi" "$DIR/"
  for FORMAT in tar.gz tar.xz zip; do
    vacpack compress --output "$OUT_DIR/$PACKAGE-$VERSION-$PLATFORM.$FORMAT" --cwd "$DIR" .
  done
  # These are large, so don't keep every platform on disk at once
  rm -rf "$DIR" "$TMP_DIR/download/$PLATFORM.tar.gz"
done

echo "{\"package\":\"$PACKAGE\",\"version\":\"$VERSION\"}" > "$OUT_DIR/meta.json"

rm -rf "$TMP_DIR/download" "$TMP_DIR/binaries"
