#!/usr/bin/env bash
# Export the single-threaded web build to build/web/.
set -euo pipefail
GODOT="${GODOT:-/home/node/.local/share/godot/godot}"
cd "$(dirname "$0")/.."
mkdir -p build/web
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless --export-release "Web" build/web/index.html 2>&1 | grep -v libfontconfig | tail -5
ls -la build/web
