#!/usr/bin/env bash
# Installs a package from the live Homebrew tap, then removes it. Needs an Apple
# Silicon Mac that doesn't have the package yet.
#
#   testing/brew.bash [package]                    (default: vacpack)
set -euo pipefail

PACKAGE="${1:-vacpack}"
TAP="alshdavid/packages"

echo "TESTING: brew install $TAP/$PACKAGE"

brew tap "$TAP" "https://github.com/$TAP"
brew trust "$TAP"

if brew list --formula "$PACKAGE" >/dev/null 2>&1; then
  echo "ERROR: $PACKAGE is already installed"
  exit 1
fi

if brew install "$TAP/$PACKAGE" && brew test "$TAP/$PACKAGE" && brew uninstall "$TAP/$PACKAGE"; then
  echo "PASS: brew install $TAP/$PACKAGE"
else
  echo "FAIL: brew install $TAP/$PACKAGE"
  exit 1
fi
