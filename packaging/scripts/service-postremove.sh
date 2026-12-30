#!/bin/sh
# Forget the removed service. Its data in /var/lib stays
set -e
[ -d /run/systemd/system ] || exit 0
systemctl daemon-reload || true
