#!/usr/bin/env bash
# Installs a package from the live dnf repository in a throwaway container.
#
#   testing/dnf.bash [package]                     (default: vacpack)
#   IMAGE=amazonlinux:2023 testing/dnf.bash [package]
set -euo pipefail

PACKAGE="${1:-vacpack}"
IMAGE="${IMAGE:-fedora:latest}"

echo "TESTING: dnf install $PACKAGE ($IMAGE)"

if podman run --rm -i --env PACKAGE="$PACKAGE" "docker.io/library/$IMAGE" bash -s <<'CONTAINER'
set -euo pipefail
BASE_URL="https://alshdavid.github.io/packages"

echo "ADDING REPO"
curl -fsSL "$BASE_URL/alshdavid.repo" -o /etc/yum.repos.d/alshdavid.repo

echo "INSTALLING"
dnf install -y "$PACKAGE"

# The distro may have a package with the same name, so check which one dnf used
echo "CHECKING SOURCE"
SOURCE="$(dnf -q repoquery --installed --qf '%{from_repo}\n' "$PACKAGE" | grep . | head -n 1 || true)"
echo "$PACKAGE was installed from: ${SOURCE:-unknown}"
if [ "$SOURCE" != "alshdavid" ]; then
  echo "ERROR: dnf did not install $PACKAGE from the alshdavid repo"
  exit 1
fi

if [ "$PACKAGE" = "vacpack" ]; then
  vacpack --help
fi
CONTAINER
then
  echo "PASS: dnf install $PACKAGE ($IMAGE)"
else
  echo "FAIL: dnf install $PACKAGE ($IMAGE)"
  exit 1
fi
