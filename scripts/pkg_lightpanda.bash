set -e
SCRIPT_DIR="$(dirname $(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}"))"
ROOT_DIR="$(dirname $SCRIPT_DIR)"
TMP_DIR="$ROOT_DIR/tmp"
PATH="$SCRIPT_DIR/platform:$PATH"

PACKAGE="lightpanda"
REPO="lightpanda-io/browser"
RELEASE=$(gh release view --json tagName,assets --repo $REPO)
TAG=$(jq -r '.tagName' <<< "$RELEASE")
VERSION="${TAG#v}"

rm -rf $TMP_DIR/download
rm -rf $TMP_DIR/extracted
rm -rf $TMP_DIR/binaries
rm -rf $ROOT_DIR/binaries/$PACKAGE-$VERSION

if [ $(gh-release-exists alshdavid/packages "${PACKAGE}-${VERSION}") = "true" ]; then
  echo Already Up To Date
  exit 0
fi

# The other Linux builds need a newer glibc than some distros have
declare -A FILES=(
  [linux-amd64]="lightpanda-x86_64-linux-musl"
  [linux-arm64]="lightpanda-aarch64-linux-musl"
  [macos-arm64]="lightpanda-aarch64-macos"
)

# Upstream publishes a release before its files have finished uploading. Leave
# it for the next run, so that the other packages aren't held back.
declare -A SHA256
for PLATFORM in "${!FILES[@]}"; do
  SHA256[$PLATFORM]=$(jq -r --arg name "${FILES[$PLATFORM]}" \
    '.assets[] | select(.name == $name and .state == "uploaded") | .digest // "" | ltrimstr("sha256:")' <<< "$RELEASE")
  if [ -z "${SHA256[$PLATFORM]}" ]; then
    echo "::warning::$PACKAGE $VERSION has no ${FILES[$PLATFORM]} yet"
    exit 0
  fi
done

mkdir -p $TMP_DIR/download
mkdir -p "$ROOT_DIR/binaries/$PACKAGE-$VERSION"
wget -q -O $TMP_DIR/download/LICENSE https://raw.githubusercontent.com/$REPO/refs/tags/$TAG/LICENSE

for PLATFORM in "${!FILES[@]}"; do
  echo "FETCHING $PLATFORM"
  wget -q -O $TMP_DIR/download/$PLATFORM https://github.com/$REPO/releases/download/$TAG/${FILES[$PLATFORM]}
  echo "${SHA256[$PLATFORM]}  $TMP_DIR/download/$PLATFORM" | sha256sum --check

  echo "REPACKING $PLATFORM"
  mkdir -p $TMP_DIR/binaries/$PACKAGE-$VERSION-$PLATFORM
  mv $TMP_DIR/download/$PLATFORM $TMP_DIR/binaries/$PACKAGE-$VERSION-$PLATFORM/lightpanda
  cp $TMP_DIR/download/LICENSE $TMP_DIR/binaries/$PACKAGE-$VERSION-$PLATFORM/
  chmod +x $TMP_DIR/binaries/$PACKAGE-$VERSION-$PLATFORM/lightpanda
  vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-$PLATFORM.tar.gz"  --cwd $TMP_DIR/binaries/$PACKAGE-$VERSION-$PLATFORM .
  vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-$PLATFORM.tar.xz"  --cwd $TMP_DIR/binaries/$PACKAGE-$VERSION-$PLATFORM .
  vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-$PLATFORM.zip"     --cwd $TMP_DIR/binaries/$PACKAGE-$VERSION-$PLATFORM .
done

echo "{\"package\":\"$PACKAGE\",\"version\":\"${VERSION}\"}" > $ROOT_DIR/binaries/$PACKAGE-$VERSION/meta.json

rm -rf $TMP_DIR/download
rm -rf $TMP_DIR/extracted
rm -rf $TMP_DIR/binaries
