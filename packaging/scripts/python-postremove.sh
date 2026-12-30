#!/bin/sh
# Remove compiled files Python left behind. Anything installed with pip stays.
set -e
DIR="/opt/alshdavid/python@SERIES@"

case "$1" in
  0 | remove | purge) ;; # rpm passes 0 on the final removal
  *) exit 0 ;;
esac

if [ -d "$DIR" ]; then
  # pip may have upgraded itself in place
  rm -rf "$DIR"/lib/python@SERIES@/site-packages/pip "$DIR"/lib/python@SERIES@/site-packages/pip-*.dist-info
  find "$DIR" -type d -name __pycache__ -prune -exec rm -rf {} +
  find "$DIR" -depth -type d -empty -delete
fi
