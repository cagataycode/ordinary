#!/usr/bin/env bash
# Finds the Godot binary and runs it with the given arguments.
# Order: $GODOT, then `godot` on PATH, then the macOS app.
# Warns when the version isn't the one the project is pinned to.
set -euo pipefail

PINNED="4.6.3.stable"

if [[ -n "${GODOT:-}" ]]; then
	bin="$GODOT"
elif command -v godot >/dev/null 2>&1; then
	bin="$(command -v godot)"
elif [[ -x /Applications/Godot.app/Contents/MacOS/Godot ]]; then
	bin=/Applications/Godot.app/Contents/MacOS/Godot
else
	echo "godot.sh: Godot not found. Install $PINNED or set GODOT=/path/to/godot." >&2
	exit 127
fi

version="$("$bin" --version 2>/dev/null | head -1)"
if [[ "$version" != "$PINNED"* ]]; then
	echo "godot.sh: warning: found Godot $version, the project is pinned to $PINNED" >&2
fi

exec "$bin" "$@"
