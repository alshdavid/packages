set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

PACKAGE="cargo-xfmt"
"$SCRIPT_DIR/platform/repack-binutils" "$PACKAGE" cmd/cargo_xfmt/LICENSE
