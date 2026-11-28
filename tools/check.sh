#!/usr/bin/env bash
# Light checks: headless import, unit tests, --smoke. Fails on any SCRIPT ERROR / parse error.
set -uo pipefail
GODOT="${GODOT:-/home/node/.local/share/godot/godot}"
cd "$(dirname "$0")/.."
fail=0
run() { local name=$1; shift; local out; out=$(timeout 120 "$GODOT" --headless "$@" 2>&1); local rc=$?
  if [ $rc -ne 0 ] || grep -qE "SCRIPT ERROR|Parse Error|Failed to load script|ERROR: .*\.gd" <<<"$out"; then
    echo "FAIL $name (rc=$rc)"; grep -E "ERROR|Error|error" <<<"$out" | grep -v libfontconfig | head -30; fail=1
  else echo "ok   $name"; fi; [ -n "${VERBOSE:-}" ] && echo "$out"; }
run import --import
for t in tests/test_*.gd; do [ -f "$t" ] && run "$t" -s "res://$t"; done
run smoke -- --smoke
exit $fail
