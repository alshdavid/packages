#!/usr/bin/env bash
# Commits generated package files to main. Does nothing if they are already there.
#
#   publish-files.bash <label> <dir> <folder>...
#
# The commit message names the files that changed in the first folder.
set -euo pipefail

LABEL="$1" DIR="$2"
shift 2

cp -RP "$DIR/." .
git add "$@"
if git diff --cached --quiet; then
  echo "Nothing to publish"
  exit 0
fi

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git commit -m "$LABEL: update $(git diff --cached --name-only -- "$1" | sed 's|.*/||; s|\.[a-z]*$||' | paste -sd ' ' -)"

# Someone may have pushed since the checkout
for _ in 1 2 3 4 5; do
  git pull --rebase origin main
  if git push origin HEAD:main; then exit 0; fi
  sleep 2
done
echo "Could not push to main" >&2
exit 1
