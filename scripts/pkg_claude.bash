set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# A wrapper that starts Claude Code, which is in the same archive and has its own licence
PACKAGE="claude"
"$SCRIPT_DIR/platform/repack-binutils" "$PACKAGE" LICENSE \
  https://raw.githubusercontent.com/anthropics/claude-code/refs/heads/main/LICENSE.md
