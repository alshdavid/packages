set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

PACKAGE="git-ai"
"$SCRIPT_DIR/platform/repack-binutils" "$PACKAGE" LICENSE
