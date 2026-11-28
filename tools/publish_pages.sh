#!/usr/bin/env bash
# Export the web build and force-publish it to the gh-pages branch (GitHub Pages).
set -euo pipefail
cd "$(dirname "$0")/.."
REPO="${REPO:-https://github.com/Aria-Zeeby/mars-farm}"
./tools/export_web.sh
SHA=$(git rev-parse --short HEAD)
TMP=$(mktemp -d)
cp -r build/web/. "$TMP/"
touch "$TMP/.nojekyll"
cd "$TMP"
git init -q -b gh-pages
git add -A
git -c user.name=Aria-Zeeby -c user.email=267233430+Aria-Zeeby@users.noreply.github.com commit -qm "Publish web build from $SHA"
git push -q -f "$REPO" gh-pages
rm -rf "$TMP"
echo "published $SHA"
