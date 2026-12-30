#!/usr/bin/env bash
# Installs a package from the live apt repository in a throwaway container.
#
#   testing/apt.bash [package]                     (default: vacpack)
#   IMAGE=ubuntu:24.04 testing/apt.bash [package]
set -euo pipefail

PACKAGE="${1:-vacpack}"
IMAGE="${IMAGE:-debian:stable}"

echo "TESTING: apt install $PACKAGE ($IMAGE)"

if podman run --rm -i --env PACKAGE="$PACKAGE" "docker.io/library/$IMAGE" bash -s <<'CONTAINER'
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
BASE_URL="https://alshdavid.github.io/packages"

apt-get update -qq
apt-get install -y -qq curl ca-certificates >/dev/null 2>&1

echo "ADDING REPO"
install -d -m 0755 /etc/apt/keyrings
curl -fsSL "$BASE_URL/alshdavid.asc" -o /etc/apt/keyrings/alshdavid.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/alshdavid.asc] mirror+$BASE_URL/apt/mirrors.txt apt/" \
  > /etc/apt/sources.list.d/alshdavid.list
apt-get update -o APT::Update::Error-Mode=any

# The distro may have a package with the same name, so check which one apt picks
echo "CHECKING SOURCE"
URIS="$(apt-get install --print-uris -qq "$PACKAGE")"
echo "$URIS"
if ! grep -qF "'mirror+$BASE_URL/" <<< "$URIS"; then
  echo "ERROR: apt would not install $PACKAGE from $BASE_URL"
  exit 1
fi

echo "INSTALLING"
apt-get install -y "$PACKAGE"

if [ "$PACKAGE" = "vacpack" ]; then
  vacpack --help
fi
CONTAINER
then
  echo "PASS: apt install $PACKAGE ($IMAGE)"
else
  echo "FAIL: apt install $PACKAGE ($IMAGE)"
  exit 1
fi
