#!/usr/bin/env bash
# Everything a change must pass, from any folder:
#   tools/check.sh
# 1. Imports the project, so new class_names and assets are known.
# 2. Runs the unit tests (tests/run_tests.gd).
# 3. Scene tests: runs every tests/scenes/*.tscn; each quits with 0 or 1.
# 4. Smoke test: runs the main scene headless for 300 frames and fails on
#    any script error.
set -euo pipefail

cd "$(dirname "$0")/.."
godot=tools/godot.sh
log="$(mktemp -t ordinary-check)"
trap 'rm -f "$log"' EXIT

echo "== import"
if ! "$godot" --headless --path . --import >"$log" 2>&1; then
	cat "$log"; echo "check: import failed" >&2; exit 1
fi

echo "== tests"
# The tests that check refused choices print errors on purpose; only the
# runner's summary and FAIL lines matter.
if ! "$godot" --headless --path . -s res://tests/run_tests.gd >"$log" 2>&1; then
	grep -E "^(FAIL|     )|passed, .* failed" "$log" || tail -40 "$log"
	echo "check: tests failed" >&2; exit 1
fi
grep -E "passed, .* failed" "$log"

echo "== scene tests"
for scene in tests/scenes/*.tscn; do
	if ! "$godot" --headless --path . "res://$scene" >"$log" 2>&1; then
		grep -E "^(PASS|FAIL)" "$log" || grep -v "^\s*at:" "$log" | tail -20
		echo "check: $scene failed" >&2; exit 1
	fi
	grep -E "^PASS" "$log" || echo "ok $scene"
done

echo "== smoke: main scene, 300 frames"
"$godot" --headless --path . --quit-after 300 >"$log" 2>&1 || true
if grep -qE "SCRIPT ERROR|^ERROR" "$log"; then
	grep -v "^\s*at:" "$log" | head -40
	echo "check: the main scene printed errors" >&2; exit 1
fi
echo "ok"
