set -e
SCRIPT_DIR="$(dirname $(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}"))"
ROOT_DIR="$(dirname $SCRIPT_DIR)"
TMP_DIR="$ROOT_DIR/tmp"
PATH="$SCRIPT_DIR/platform:$PATH"

PACKAGE="opencode"
REPO="anomalyco/opencode"
TAG=$(gh release view --json tagName --repo $REPO --jq .tagName)
VERSION="${TAG#v}"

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
for FILE in opencode-linux-x64.tar.gz opencode-linux-arm64.tar.gz opencode-darwin-arm64.zip opencode-windows-x64.zip opencode-windows-arm64.zip SHA256SUMS; do
  wget -q -P $TMP_DIR/download https://github.com/$REPO/releases/download/$TAG/$FILE
done
wget -q -P $TMP_DIR/download https://raw.githubusercontent.com/$REPO/refs/tags/$TAG/LICENSE
(cd $TMP_DIR/download && sha256sum --check --ignore-missing --strict SHA256SUMS)

echo "EXTRACTING"
mkdir $TMP_DIR/binaries
vacpack extract --output $TMP_DIR/binaries/$PACKAGE-$VERSION-linux-amd64   $TMP_DIR/download/opencode-linux-x64.tar.gz
vacpack extract --output $TMP_DIR/binaries/$PACKAGE-$VERSION-linux-arm64   $TMP_DIR/download/opencode-linux-arm64.tar.gz
vacpack extract --output $TMP_DIR/binaries/$PACKAGE-$VERSION-macos-arm64   $TMP_DIR/download/opencode-darwin-arm64.zip
vacpack extract --output $TMP_DIR/binaries/$PACKAGE-$VERSION-windows-amd64 $TMP_DIR/download/opencode-windows-x64.zip
vacpack extract --output $TMP_DIR/binaries/$PACKAGE-$VERSION-windows-arm64 $TMP_DIR/download/opencode-windows-arm64.zip

mkdir -p "$ROOT_DIR/binaries/$PACKAGE-$VERSION"
for PLATFORM in linux-amd64 linux-arm64 macos-arm64 windows-amd64 windows-arm64; do
  echo "REPACKING $PLATFORM"
  chmod +x $TMP_DIR/binaries/$PACKAGE-$VERSION-$PLATFORM/opencode*
  # Upstream's archives don't include the licence
  cp $TMP_DIR/download/LICENSE $TMP_DIR/binaries/$PACKAGE-$VERSION-$PLATFORM/
  vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-$PLATFORM.tar.gz"  --cwd $TMP_DIR/binaries/$PACKAGE-$VERSION-$PLATFORM .
  vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-$PLATFORM.tar.xz"  --cwd $TMP_DIR/binaries/$PACKAGE-$VERSION-$PLATFORM .
  vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-$PLATFORM.zip"     --cwd $TMP_DIR/binaries/$PACKAGE-$VERSION-$PLATFORM .
done

echo "{\"package\":\"$PACKAGE\",\"version\":\"${VERSION}\"}" > $ROOT_DIR/binaries/$PACKAGE-$VERSION/meta.json

rm -rf $TMP_DIR/download
rm -rf $TMP_DIR/extracted
rm -rf $TMP_DIR/binaries
