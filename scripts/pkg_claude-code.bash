set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
TMP_DIR="$ROOT_DIR/tmp"
PATH="$SCRIPT_DIR/platform:$PATH"

# Claude Code in a wrapper, which alshlabs/binutils releases as "claude"
PACKAGE="claude-code"
REPO="alshlabs/binutils"
WRAPPER_VERSION="$(binutils-version claude)"
TAG="claude-v$WRAPPER_VERSION"

# The version of the Claude Code inside the wrapper, then the patch version of the wrapper,
# which is always 0.0.N, so that a new version of either is mirrored
TOOL_VERSION="$(curl -fsSL --retry 3 "https://raw.githubusercontent.com/$REPO/refs/tags/$TAG/cmd/claude/manifest.json" | jq -er .version)"
VERSION="$TOOL_VERSION-${WRAPPER_VERSION#0.0.}"
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+-[0-9]+$ ]]; then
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
# The wrapper and Claude Code have different licences
wget -q -O "$TMP_DIR/download/LICENSE" "https://raw.githubusercontent.com/$REPO/refs/tags/$TAG/LICENSE"
wget -q -O "$TMP_DIR/download/LICENSE.md" "https://raw.githubusercontent.com/anthropics/claude-code/refs/tags/v$TOOL_VERSION/LICENSE.md"

for PLATFORM in linux-amd64 linux-arm64 macos-arm64 windows-amd64 windows-arm64; do
  echo "REPACKING $PLATFORM"
  DIR="$TMP_DIR/binaries/$PLATFORM"
  wget -q -O "$TMP_DIR/download/$PLATFORM.tar.gz" "https://github.com/$REPO/releases/download/$TAG/claude-$PLATFORM.tar.gz"
  vacpack extract --output "$DIR" "$TMP_DIR/download/$PLATFORM.tar.gz"
  cp "$TMP_DIR/download/LICENSE" "$TMP_DIR/download/LICENSE.md" "$DIR/"
  vacpack compress --output "$OUT_DIR/$PACKAGE-$VERSION-$PLATFORM.tar.gz" --cwd "$DIR" .
  # These are large, so don't keep every platform on disk at once
  rm -rf "$DIR" "$TMP_DIR/download/$PLATFORM.tar.gz"
done

echo "{\"package\":\"$PACKAGE\",\"version\":\"$VERSION\"}" > "$OUT_DIR/meta.json"

rm -rf "$TMP_DIR/download" "$TMP_DIR/binaries"
