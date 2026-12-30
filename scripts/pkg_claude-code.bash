set -e
SCRIPT_DIR="$(dirname $(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}"))"
ROOT_DIR="$(dirname $SCRIPT_DIR)"
TMP_DIR="$ROOT_DIR/tmp"
PATH="$SCRIPT_DIR/platform:$PATH"

PACKAGE="claude-code"
REPO="anthropics/claude-code"
# Only the stable channel is mirrored. It gets a version about once a week,
# where "latest" gets one most days
URL="https://downloads.claude.ai/claude-code-releases"
VERSION=$(curl -fsSL --retry 3 $URL/stable)
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Unexpected version: ${VERSION:0:100}" >&2
  exit 1
fi

rm -rf $TMP_DIR/download
rm -rf $TMP_DIR/extracted
rm -rf $TMP_DIR/binaries
rm -rf $ROOT_DIR/binaries/$PACKAGE-$VERSION

if [ $(gh-release-exists alshdavid/packages "${PACKAGE}-${VERSION}") = "true" ]; then
  echo Already Up To Date
  exit 0
fi

echo "FETCHING"
mkdir -p $TMP_DIR/download
wget -q -P $TMP_DIR/download $URL/$VERSION/manifest.json
wget -q -P $TMP_DIR/download https://raw.githubusercontent.com/$REPO/refs/tags/v$VERSION/LICENSE.md

mkdir -p "$ROOT_DIR/binaries/$PACKAGE-$VERSION"
while read -r PLATFORM UPSTREAM FILE; do
  echo "FETCHING $PLATFORM"
  DIR=$TMP_DIR/binaries/$PACKAGE-$VERSION-$PLATFORM
  mkdir -p $DIR
  wget -q -O $DIR/$FILE $URL/$VERSION/$UPSTREAM/$FILE
  SHA256=$(jq -er ".platforms[\"$UPSTREAM\"].checksum" $TMP_DIR/download/manifest.json)
  echo "$SHA256  $DIR/$FILE" | sha256sum --check --strict
  chmod +x $DIR/$FILE
  cp $TMP_DIR/download/LICENSE.md $DIR/

  echo "REPACKING $PLATFORM"
  vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-$PLATFORM.tar.gz"  --cwd $DIR .
  vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-$PLATFORM.tar.xz"  --cwd $DIR .
  vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-$PLATFORM.zip"     --cwd $DIR .
  # These are large, so don't keep every platform on disk at once
  rm -rf $DIR
done <<PLATFORMS
linux-amd64 linux-x64 claude
linux-arm64 linux-arm64 claude
macos-arm64 darwin-arm64 claude
windows-amd64 win32-x64 claude.exe
windows-arm64 win32-arm64 claude.exe
PLATFORMS

echo "{\"package\":\"$PACKAGE\",\"version\":\"${VERSION}\"}" > $ROOT_DIR/binaries/$PACKAGE-$VERSION/meta.json

rm -rf $TMP_DIR/download
rm -rf $TMP_DIR/extracted
rm -rf $TMP_DIR/binaries
