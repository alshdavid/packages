#!/usr/bin/env bash
# Installs, runs and removes generated formulae, and copies those that work to
# another folder. Only for throwaway machines: it removes Homebrew packages that
# conflict with ours.
#
#   test-formulae.bash <generated dir> <new dir for passed> <formula>...
set -euo pipefail

if [ "${CI:-}" != "true" ]; then
  echo "This removes installed packages. Set CI=true on a throwaway machine." >&2
  exit 1
fi

GENERATED="$1" PASSED="$2"
shift 2
TAP="alshdavid/packages"
WORK="$(mktemp -d)"

export HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
export HOMEBREW_NO_AUTOREMOVE=1

mkdir -p "$PASSED/Formula" "$PASSED/Aliases"
cp -R "$GENERATED" "$WORK/tap"
git -C "$WORK/tap" init -q -b main
git -C "$WORK/tap" add .
git -C "$WORK/tap" -c user.name=ci -c user.email=ci@localhost commit -qm "Generated"

brew update --quiet
brew untap "$TAP" 2>/dev/null || true
brew tap "$TAP" "$WORK/tap"
brew trust "$TAP"

test_formula() {
  brew audit --skip-style --formula "$TAP/$1" &&
    brew install "$TAP/$1" &&
    brew test "$TAP/$1" &&
    brew uninstall --ignore-dependencies "$TAP/$1"
}

failed=()
for name in "$@"; do
  echo "::group::$name"
  for other in $(brew list --formula -1); do
    case "$name:$other" in
      "$other:$other" | nodejs-*:node | nodejs-*:node@* | nodejs-*:nodejs-* | go:go@*)
        brew uninstall --force --ignore-dependencies "$other"
        ;;
    esac
  done
  if test_formula "$name" </dev/null; then
    cp "$GENERATED/Formula/$name.rb" "$PASSED/Formula/"
    for alias in "$GENERATED"/Aliases/*; do
      [ "$(readlink "$alias")" = "../Formula/$name.rb" ] || continue
      cp -P "$alias" "$PASSED/Aliases/"
    done
    result="PASS: $name"
  else
    failed+=("$name")
    result="FAIL: $name"
  fi
  echo "::endgroup::"
  echo "$result"
done

if [ "${#failed[@]}" -gt 0 ]; then
  echo "FAILED: ${failed[*]}" >&2
  exit 1
fi
