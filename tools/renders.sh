#!/usr/bin/env bash
# Rebuilds the renders that come straight from a test scene, so they can be
# compared with the ones in docs/renders/ after a change:
#   tools/renders.sh [out folder]     (default: build/renders, not committed)
# Opens a window for each shot. Renders set up by hand (the story moments,
# the kerbs, the GIFs) aren't covered; plan.md says how each was made.
set -euo pipefail

cd "$(dirname "$0")/.."
out="${1:-build/renders}"
mkdir -p "$out"
tmp="$(mktemp -d -t ordinary-renders)"
trap 'rm -rf "$tmp"' EXIT

# name | scene | extra capture options
shots=(
	"body-types|res://scenes/tests/body_lineup.tscn|"
	"body-types-profile|res://scenes/tests/body_lineup.tscn|--set turn=2.35619"
	"body-builds|res://scenes/tests/build_lineup.tscn|"
	"body-builds-profile|res://scenes/tests/build_lineup.tscn|--set turn=2.35619"
	"character-postures|res://scenes/tests/posture_lineup.tscn|"
	"character-postures-profile|res://scenes/tests/posture_lineup.tscn|--set turn=2.35619"
	"character-clips|res://scenes/tests/clip_lineup.tscn|"
	"wheelchair|res://scenes/tests/wheelchair_test.tscn|"
)

for shot in "${shots[@]}"; do
	IFS="|" read -r name scene extra <<<"$shot"
	rm -f "$tmp"/*.png
	# shellcheck disable=SC2086
	tools/godot.sh --path . -s res://tools/capture.gd -- --out "$tmp" --scene "$scene" --zoom 0 $extra >/dev/null 2>&1
	png="$(ls "$tmp"/*.png 2>/dev/null | head -1)"
	if [[ -z "$png" ]]; then
		echo "renders: $name made no image" >&2
		continue
	fi
	mv "$png" "$out/$name.png"
	echo "renders: $out/$name.png"
done
