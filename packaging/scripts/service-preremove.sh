#!/bin/sh
# Stop and disable the service when the package is removed, but not on upgrade
set -e
case "$1" in
  0 | remove) ;; # rpm passes 0 on the final removal
  *) exit 0 ;;
esac
command -v systemctl >/dev/null || exit 0
if [ -d /run/systemd/system ]; then
  systemctl disable --now "@SERVICE@" || true
else
  systemctl disable "@SERVICE@" || true
fi
