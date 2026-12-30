set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

PACKAGE="sail-proxy-rs"
"$SCRIPT_DIR/platform/repack-binutils" "$PACKAGE" cmd/sail_proxy_rs/LICENSE
