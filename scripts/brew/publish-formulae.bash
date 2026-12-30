#!/usr/bin/env bash
# Commits tested formulae to main. Does nothing if they are already there.
#
#   publish-formulae.bash <passed dir>
set -euo pipefail

cp -RP "$1/." .
git add Formula Aliases
if git diff --cached --quiet; then
  echo "Nothing to publish"
  exit 0
fi

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git commit -m "brew: update $(git diff --cached --name-only -- Formula | sed 's|.*/||; s|\.rb$||' | paste -sd ' ' -)"

# Someone may have pushed since the checkout
for _ in 1 2 3 4 5; do
  git pull --rebase origin main
  if git push origin HEAD:main; then exit 0; fi
  sleep 2
done
echo "Could not push to main" >&2
exit 1
