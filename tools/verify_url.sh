#!/usr/bin/env bash
# Check the hosted build: HTTP 200 + MIME type for index.html, index.wasm, index.pck, index.js.
URL="${1:-https://aria-zeeby.github.io/mars-farm}"
fail=0
for f in index.html index.js index.wasm index.pck; do
  read -r code ctype < <(curl -s -o /dev/null -w '%{http_code} %{content_type}\n' "$URL/$f")
  echo "$code  $ctype  $f"; [ "$code" = 200 ] || fail=1
done
exit $fail
