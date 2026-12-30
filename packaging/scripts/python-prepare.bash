#!/usr/bin/env bash
# Runs on the unpacked archive before packaging: <source dir> <series>
#
# Python remembers how it was built and uses that to build C extensions. These
# builds remember upstream's compiler (clang) and folder (/install). Use the
# system's compiler and the folder the package installs to.
set -euo pipefail
SRC="$1" SERIES="$2"

files=(
  "$SRC/bin/python$SERIES-config"
  "$SRC/lib/python$SERIES"/_sysconfigdata_*.py
  "$SRC/lib/python$SERIES"/config-"$SERIES"-*/Makefile
)
for file in "$SRC/lib/python$SERIES"/_sysconfig_vars_*.json; do
  [ -e "$file" ] && files+=("$file")
done

sed -E -i \
  -e 's/\bclang\+\+ -pthread/c++ -pthread/g' \
  -e 's/\bclang -pthread/cc -pthread/g' \
  "${files[@]}"
PREFIX="/opt/alshdavid/python$SERIES" perl -pi -e \
  's#(?<![\w./-])((?:-[IL])?)/install(?=[/\x27"\s]|$)#$1$ENV{PREFIX}#g' "${files[@]}"

if grep -HnE 'clang(\+\+)? -pthread' "${files[@]}"; then
  echo "clang is still set as the compiler" >&2
  exit 1
fi
