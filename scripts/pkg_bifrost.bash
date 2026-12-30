set -e
SCRIPT_DIR="$(dirname $(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}"))"
ROOT_DIR="$(dirname $SCRIPT_DIR)"
TMP_DIR="$ROOT_DIR/tmp"
PATH="$SCRIPT_DIR/platform:$PATH"

PACKAGE="bifrost"
REPO="maximhq/bifrost"
# Upstream's GitHub releases have no binaries, and most are for plugins. This is
# where its own launcher looks. If it's down, don't hold back the other packages.
NAME=$(curl -fsSL --retry 3 --max-time 30 https://getbifrost.ai/latest-release | jq -r '.name') || NAME=""
VERSION=$(grep -oE '[0-9]+\.[0-9]+\.[0-9]+' <<< "$NAME" | head -n 1) || VERSION=""
if [ -z "$VERSION" ]; then
  echo "::warning::Could not find the latest version of $PACKAGE"
  exit 0
fi
BASE_URL="https://downloads.getmaxim.ai/bifrost/$NAME/linux"

rm -rf $TMP_DIR/download
rm -rf $TMP_DIR/extracted
rm -rf $TMP_DIR/binaries
rm -rf $ROOT_DIR/binaries/$PACKAGE-$VERSION

if [ $(gh-release-exists alshdavid/packages "${PACKAGE}-${VERSION}") = "true" ]; then
  echo Already Up To Date
  exit 0
fi

mkdir -p "$ROOT_DIR/binaries/$PACKAGE-$VERSION"
for ARCH in amd64 arm64; do
  echo "FETCHING $ARCH"
  mkdir -p $TMP_DIR/download/$ARCH
  wget -q -P $TMP_DIR/download/$ARCH $BASE_URL/$ARCH/bifrost-http
  wget -q -P $TMP_DIR/download/$ARCH $BASE_URL/$ARCH/bifrost-http.sha256
  wget -q -P $TMP_DIR/download/$ARCH $BASE_URL/$ARCH/THIRD_PARTY_LICENSES.txt
  wget -q -P $TMP_DIR/download/$ARCH https://raw.githubusercontent.com/$REPO/refs/tags/transports/v$VERSION/LICENSE
  (cd $TMP_DIR/download/$ARCH && sha256sum --check bifrost-http.sha256)

  echo "REPACKING $ARCH"
  mkdir -p $TMP_DIR/binaries/$PACKAGE-$VERSION-linux-$ARCH
  mv $TMP_DIR/download/$ARCH/bifrost-http $TMP_DIR/binaries/$PACKAGE-$VERSION-linux-$ARCH/bifrost
  mv $TMP_DIR/download/$ARCH/LICENSE $TMP_DIR/download/$ARCH/THIRD_PARTY_LICENSES.txt $TMP_DIR/binaries/$PACKAGE-$VERSION-linux-$ARCH/
  chmod +x $TMP_DIR/binaries/$PACKAGE-$VERSION-linux-$ARCH/bifrost
  vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-linux-$ARCH.tar.gz"  --cwd $TMP_DIR/binaries/$PACKAGE-$VERSION-linux-$ARCH .
  vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-linux-$ARCH.tar.xz"  --cwd $TMP_DIR/binaries/$PACKAGE-$VERSION-linux-$ARCH .
  vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-linux-$ARCH.zip"     --cwd $TMP_DIR/binaries/$PACKAGE-$VERSION-linux-$ARCH .
done

echo "{\"package\":\"$PACKAGE\",\"version\":\"${VERSION}\"}" > $ROOT_DIR/binaries/$PACKAGE-$VERSION/meta.json

rm -rf $TMP_DIR/download
rm -rf $TMP_DIR/extracted
rm -rf $TMP_DIR/binaries
