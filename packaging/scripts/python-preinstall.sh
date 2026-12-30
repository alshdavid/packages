#!/bin/sh
# @SERIES@ is filled in by scripts/linux/nfpm-config.mts
set -e
LINK="/usr/local/bin/python@SERIES@"
DIR="/opt/alshdavid/python@SERIES@"

# This may be a Python the user built from source, so never replace it
if [ -e "$LINK" ] || [ -L "$LINK" ]; then
  if [ "$(readlink "$LINK")" != "$DIR/bin/python@SERIES@" ]; then
    echo "ERROR: $LINK already exists and does not belong to python@SERIES@-standalone." >&2
    echo "Move or remove it, then install again." >&2
    exit 1
  fi
fi

# pip may have upgraded itself in place. Avoid mixing two versions.
rm -rf "$DIR"/lib/python@SERIES@/site-packages/pip "$DIR"/lib/python@SERIES@/site-packages/pip-*.dist-info
