#!/bin/sh
# Fedora's own Go packages delete /usr/bin/go as they are removed, which happens
# after this package's files are in place. Put the links back at the very end.
set -e
for tool in go gofmt; do
  [ -e "/usr/bin/$tool" ] || ln -sf "/opt/alshdavid/go/bin/$tool" "/usr/bin/$tool"
done
