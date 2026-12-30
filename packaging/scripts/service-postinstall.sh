#!/bin/sh
# New services stay off until the user enables them. After an upgrade, restart
# the service if it is running. nfpm-config.mts fills in its name.
set -e
[ -d /run/systemd/system ] || exit 0
systemctl daemon-reload || true
systemctl try-restart "@SERVICE@" || true
