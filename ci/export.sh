#!/usr/bin/env bash
# Export this game as a .pck with the locked Web preset, then fill manifest.json's size and hash. It runs the tests
# and tools/check_budgets.gd first (docs/RENDERING.md): a failing test or a broken rendering rule stops the export.
# Run from the project root:  bash ci/export.sh
# Needs Godot 4.7.2 on PATH as `godot`, or set GODOT to its path. Nothing else (no Python).
# Upload is not here yet: where builds go is still to be decided.
set -euo pipefail

GODOT="${GODOT:-godot}"
ID="$(sed -n 's/.*"id": *"\([^"]*\)".*/\1/p' manifest.json | head -n 1)"
OUT="build/${ID}.pck"

mkdir -p build
# --import waits for every import (a fresh checkout has none); then an editor scan registers new class_name scripts,
# without which the first test run can't see them
"$GODOT" --headless --import --path . >/dev/null 2>&1 || true
"$GODOT" --headless --editor --path . --quit >/dev/null 2>&1 || true
# Rules first: tests (rule checks included) and the rendering budgets; a break stops the export
"$GODOT" --headless --path . -s tests/RunTests.gd
"$GODOT" --headless --path . -s tools/check_budgets.gd
"$GODOT" --headless --path . --export-pack "Web" "$OUT"

SIZE="$(wc -c < "$OUT" | tr -d ' ')"
HASH="$( (sha256sum "$OUT" 2>/dev/null || shasum -a 256 "$OUT") | cut -d' ' -f1)"
# The manifest's two build fields, filled in a copy next to the .pck
sed -e "s/\"sizeBytes\": *[0-9.]*/\"sizeBytes\": $SIZE/" -e "s/\"sha256\": *\"[^\"]*\"/\"sha256\": \"$HASH\"/" manifest.json > build/manifest.json

echo "exported $OUT ($SIZE bytes), sha256 $HASH"
echo "manifest: build/manifest.json"
if [ "$SIZE" -gt 15728640 ]; then
  echo "over the 15 MB budget" >&2
  exit 1
fi
