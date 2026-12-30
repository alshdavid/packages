set -ex
SCRIPT_DIR="$(dirname $(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}"))"
ROOT_DIR="$(dirname $SCRIPT_DIR)"
TMP_DIR="$ROOT_DIR/tmp"
PATH="$SCRIPT_DIR/platform:$PATH"

PACKAGE="hyperfine"
REPO="sharkdp/hyperfine"
# Set HYPERFINE_VERSION (without a leading "v") to rebuild a specific release instead of the latest.
if [ -n "${HYPERFINE_VERSION:-}" ]; then
  VERSION="$HYPERFINE_VERSION"
else
  VERSION=$(gh release view --json tagName --repo $REPO | jq -r '.tagName | ltrimstr("v")')
fi

rm -rf $TMP_DIR/download
rm -rf $TMP_DIR/extracted
rm -rf $TMP_DIR/binaries
rm -rf $ROOT_DIR/binaries/$PACKAGE-$VERSION

if [ -z "${HYPERFINE_VERSION:-}" ]; then
  if [ $(gh-release-exists alshdavid/packages "${PACKAGE}-${VERSION}") = "true" ]; then
    echo Already Up To Date
    exit 0
  fi
fi

mkdir -p $TMP_DIR/download          
wget -q -O $TMP_DIR/download/$PACKAGE-$VERSION-linux-amd64.tar.gz   https://github.com/sharkdp/hyperfine/releases/download/v$VERSION/hyperfine-v$VERSION-x86_64-unknown-linux-musl.tar.gz
wget -q -O $TMP_DIR/download/$PACKAGE-$VERSION-linux-arm64.tar.gz   https://github.com/sharkdp/hyperfine/releases/download/v$VERSION/hyperfine-v$VERSION-aarch64-unknown-linux-musl.tar.gz
wget -q -O $TMP_DIR/download/$PACKAGE-$VERSION-macos-arm64.tar.gz   https://github.com/sharkdp/hyperfine/releases/download/v$VERSION/hyperfine-v$VERSION-aarch64-apple-darwin.tar.gz
wget -q -O $TMP_DIR/download/$PACKAGE-$VERSION-windows-amd64.zip    https://github.com/sharkdp/hyperfine/releases/download/v$VERSION/hyperfine-v$VERSION-x86_64-pc-windows-msvc.zip

mkdir $TMP_DIR/binaries        
vacpack extract --strip-components 1 --output $TMP_DIR/binaries/hyperfine-${VERSION}-linux-amd64   $TMP_DIR/download/$PACKAGE-$VERSION-linux-amd64.tar.gz
vacpack extract --strip-components 1 --output $TMP_DIR/binaries/hyperfine-${VERSION}-linux-arm64   $TMP_DIR/download/$PACKAGE-$VERSION-linux-arm64.tar.gz
vacpack extract --strip-components 1 --output $TMP_DIR/binaries/hyperfine-${VERSION}-macos-arm64   $TMP_DIR/download/$PACKAGE-$VERSION-macos-arm64.tar.gz
vacpack extract --strip-components 1 --output $TMP_DIR/binaries/hyperfine-${VERSION}-windows-amd64 $TMP_DIR/download/$PACKAGE-$VERSION-windows-amd64.zip

# Verify extracted binaries before packing; mislabelled/nested binaries were once published.
verify_binary() {
  local platform="$1" filename="$2" expected="$3" pattern="$4"
  local path="$TMP_DIR/binaries/hyperfine-$VERSION-$platform/$filename"
  local actual=""
  actual=$(file --brief "$path" 2>&1) || true
  if [ ! -f "$path" ] || [ -L "$path" ] || ! [[ "${actual,,}" =~ $pattern ]]; then
    echo "ERROR: binary verification failed for platform $platform: $path" >&2
    echo "  expected: $expected" >&2
    echo "  actual:   $actual" >&2
    exit 1
  fi
}

verify_binary linux-amd64   hyperfine     "ELF x86-64"   '^elf .*x86-64'
verify_binary linux-arm64   hyperfine     "ELF aarch64"  '^elf .*aarch64'
verify_binary macos-arm64   hyperfine     "Mach-O arm64" '^mach-o .*arm64'
verify_binary windows-amd64 hyperfine.exe "PE32+ x86-64" '^pe32\+ .*x86-64'

mkdir -p "$ROOT_DIR/binaries/$PACKAGE-$VERSION"
vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-linux-amd64.tar.gz"  --cwd $TMP_DIR/binaries/hyperfine-$VERSION-linux-amd64 .
vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-linux-amd64.tar.xz"  --cwd $TMP_DIR/binaries/hyperfine-$VERSION-linux-amd64 .
vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-linux-amd64.zip"     --cwd $TMP_DIR/binaries/hyperfine-$VERSION-linux-amd64 .

vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-linux-arm64.tar.gz"  --cwd $TMP_DIR/binaries/hyperfine-$VERSION-linux-arm64 .
vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-linux-arm64.tar.xz"  --cwd $TMP_DIR/binaries/hyperfine-$VERSION-linux-arm64 .
vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-linux-arm64.zip"     --cwd $TMP_DIR/binaries/hyperfine-$VERSION-linux-arm64 .

vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-macos-arm64.tar.gz"  --cwd $TMP_DIR/binaries/hyperfine-$VERSION-macos-arm64 .
vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-macos-arm64.tar.xz"  --cwd $TMP_DIR/binaries/hyperfine-$VERSION-macos-arm64 .
vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-macos-arm64.zip"     --cwd $TMP_DIR/binaries/hyperfine-$VERSION-macos-arm64 .

vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-windows-amd64.tar.gz"  --cwd $TMP_DIR/binaries/hyperfine-$VERSION-windows-amd64 .
vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-windows-amd64.tar.xz"  --cwd $TMP_DIR/binaries/hyperfine-$VERSION-windows-amd64 .
vacpack compress --output "$ROOT_DIR/binaries/$PACKAGE-$VERSION/$PACKAGE-$VERSION-windows-amd64.zip"     --cwd $TMP_DIR/binaries/hyperfine-$VERSION-windows-amd64 .

echo "{\"package\":\"$PACKAGE\",\"version\":\"${VERSION}\"}" > $ROOT_DIR/binaries/$PACKAGE-$VERSION/meta.json

rm -rf $TMP_DIR/download
rm -rf $TMP_DIR/extracted
rm -rf $TMP_DIR/binaries