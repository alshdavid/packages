#!/usr/bin/env bash
# Builds the .deb and .rpm files missing from the newest release of each tool.
#
#   SIGNING_KEY=/path/to/private.asc scripts/linux/build-packages.bash [--upload] [package...]
#
# Without --upload nothing on GitHub changes. Files are left in build/linux/out.
#
#   PUBLIC_KEY   key used to check the rpm signatures (default: packaging/alshdavid.asc)
#   JOBS         packages to build at once (default: 3)
set -euo pipefail

LINUX_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$(dirname "$LINUX_DIR")")"
BUILD_DIR="$ROOT_DIR/build/linux"
OUT_DIR="$BUILD_DIR/out"
NFPM="$BUILD_DIR/nfpm-2.49.2"
REPO="alshdavid/packages"

export SIGNING_KEY="${SIGNING_KEY:?path to the private signing key}"
export PUBLIC_KEY="${PUBLIC_KEY:-$ROOT_DIR/packaging/alshdavid.asc}"
export UPLOAD="${UPLOAD:-0}"

install_nfpm() {
  [ -x "$NFPM" ] && return
  local arch sha256
  case "$(uname -m)" in
    x86_64) arch=x86_64 sha256=494554fc9105c0bcea5c5e8e6cb9b4ac155ff5b22f27501c9e9e8d8803ca1c15 ;;
    aarch64) arch=arm64 sha256=c8fbda66464c76d0dff238ac6edbca5d818c14b333a10611f7dd9a492b7cefde ;;
    *) echo "Unsupported machine: $(uname -m)" >&2; return 1 ;;
  esac
  curl -fsSL --retry 3 -o "$BUILD_DIR/nfpm.tar.gz" \
    "https://github.com/goreleaser/nfpm/releases/download/v2.49.2/nfpm_2.49.2_Linux_$arch.tar.gz"
  echo "$sha256  $BUILD_DIR/nfpm.tar.gz" | sha256sum --check --quiet
  tar -xzf "$BUILD_DIR/nfpm.tar.gz" -C "$BUILD_DIR" nfpm
  mv "$BUILD_DIR/nfpm" "$NFPM"
}

# Installs a package in a container and runs it
smoke_test() {
  local file="$1" test="$2"
  local run=(podman run --rm --env "TEST=$test" --env "FILE=/out/$(basename "$file")"
    --volume "$(dirname "$file"):/out:ro" --volume "$PUBLIC_KEY:/key.asc:ro")
  case "$file" in
    *.deb)
      "${run[@]}" docker.io/library/debian:stable bash -euc '
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -qq
        apt-get install -y -qq "$FILE" >/dev/null
        bash -euc "$TEST"' ;;
    *.rpm)
      "${run[@]}" docker.io/library/fedora:latest bash -euc '
        rpm --import /key.asc
        rpm -K "$FILE" | tee /tmp/check
        grep -q "signatures OK" /tmp/check
        dnf install -y -q "$FILE" >/dev/null
        bash -euc "$TEST"' ;;
  esac
}

build_one() {
  local info="$1" work="$2" name version date url prepare
  name="$(jq -r .name <<<"$info")"
  version="$(jq -r .version <<<"$info")"
  date="$(jq -r .date <<<"$info")"
  prepare="$(jq -r '.prepare // ""' <<<"$info")"

  mkdir -p "$work/licenses" "$work/out"
  while read -r url; do
    curl -fsSL --retry 3 -o "$work/licenses/$(basename "$url")" "$url"
  done < <(jq -r '.licenseUrls[]' <<<"$info")

  local arch sha256
  while IFS=$'\t' read -r arch url sha256; do
    echo "FETCHING $url"
    curl -fsSL --retry 3 -o "$work/$arch.tar.xz" "$url"
    echo "$sha256  $work/$arch.tar.xz" | sha256sum --check --quiet
    mkdir "$work/$arch"
    tar -xJf "$work/$arch.tar.xz" -C "$work/$arch" --no-same-owner
    chmod -R u+rwX,go+rX,go-w "$work/$arch"
    if [ -n "$prepare" ]; then
      bash "$ROOT_DIR/packaging/scripts/$prepare" "$work/$arch" "$(jq -r .series <<<"$info")"
    fi
    # Python reuses compiled files when a source file's date and size are
    # unchanged, and upstream gives every build the same date. Use the release's.
    find "$work/$arch" -exec touch --no-dereference --date="$date" {} +
  done < <(jq -r '.archives | to_entries[] | [.key, .value.url, .value.sha256] | @tsv' <<<"$info")

  local format file
  while IFS=$'\t' read -r format arch file; do
    echo "BUILDING $file"
    node "$LINUX_DIR/nfpm-config.mts" "$name" "$version" "$format" "$arch" "$work/$arch" "$work" \
      > "$work/nfpm.yaml"
    SOURCE_DATE_EPOCH="$(date --date="$date" +%s)" \
      "$NFPM" package --config "$work/nfpm.yaml" --packager "$format" --target "$work/out/$file" >/dev/null
  done < <(jq -r '.missing[] | [.format, .arch, .file] | @tsv' <<<"$info")

  # A bad package can only be fixed with a new release number, so test it first
  while read -r file; do
    echo "TESTING $file"
    smoke_test "$work/out/$file" "$(jq -r .test <<<"$info")"
  done < <(jq -r '.missing[] | select(.arch == "amd64") | .file' <<<"$info")

  if [ "$UPLOAD" = "1" ]; then
    local id
    while read -r id; do
      echo "DELETING BROKEN UPLOAD $id"
      gh api -X DELETE "repos/$REPO/releases/assets/$id"
    done < <(jq -r '.broken[].id' <<<"$info")
    echo "UPLOADING"
    gh release upload "$(jq -r .tag <<<"$info")" --repo "$REPO" "$work"/out/*
  else
    mv "$work"/out/* "$OUT_DIR/"
  fi
}

# Each package runs in its own process with its own log
if [ "${1:-}" = "--one" ]; then
  info="$2"
  name="$(jq -r .name <<<"$info")"
  work="$BUILD_DIR/work/$name"
  rm -rf "$work"
  mkdir -p "$work"
  status=0
  # Not `if (...)`, which would turn `set -e` off inside
  set +e
  (set -e; build_one "$info" "$work") > "$BUILD_DIR/logs/$name.log" 2>&1
  status=$?
  set -e
  rm -rf "$work"
  # One write, so that logs do not interleave
  result=BUILT
  [ "$status" = "0" ] || { result=FAILED; echo "$name" >> "$BUILD_DIR/failed"; }
  printf '%s\n' "$result $name
$(sed 's/^/  /' "$BUILD_DIR/logs/$name.log")"
  exit 0
fi

if [ "${1:-}" = "--upload" ]; then
  UPLOAD=1
  shift
fi

mkdir -p "$BUILD_DIR" "$OUT_DIR"
rm -rf "$BUILD_DIR/logs" "$BUILD_DIR/failed"
mkdir "$BUILD_DIR/logs"
touch "$BUILD_DIR/failed"
install_nfpm

node "$LINUX_DIR/resolve-packages.mts" "$@" > "$BUILD_DIR/packages.jsonl"
jq -r 'select(.skip) | "SKIPPING \(.name): \(.skip)"' "$BUILD_DIR/packages.jsonl"
jq -r 'select(.error) | "FAILED \(.name): \(.error)"' "$BUILD_DIR/packages.jsonl"
jq -r 'select(.error) | .name' "$BUILD_DIR/packages.jsonl" >> "$BUILD_DIR/failed"
jq -r 'select(.missing == []) | "UP TO DATE \(.name) \(.version)"' "$BUILD_DIR/packages.jsonl"

jq -c --raw-output0 'select(.missing and .missing != []) | tojson' "$BUILD_DIR/packages.jsonl" |
  xargs -0 -r -P "${JOBS:-3}" -I{} bash "${BASH_SOURCE[0]}" --one {}

if [ -s "$BUILD_DIR/failed" ]; then
  echo "FAILED: $(sort "$BUILD_DIR/failed" | xargs)" >&2
  exit 1
fi
