# Development

How to set up, check and test the game. The design is in
[design.md](design.md), and the plan and what's built so far are in
[plan.md](plan.md).

## Versions

| Tool | Version | Used for |
| --- | --- | --- |
| Godot | 4.6.3 stable (Forward+) | the game, tests, screenshots |
| Blender | 5.3.0 | `tools/art/make_body.py` |
| Python | 3 (3.14 used) | `tools/art/make_textures.py`, `kenney_aid.py` |

`tools/godot.sh` finds Godot (`$GODOT`, then `godot` on the PATH, then
`/Applications/Godot.app`) and warns when the version isn't 4.6.3.

## Setup, once per clone

```bash
git config core.hooksPath .githooks
```

This turns on the pre-commit hook, which runs `tools/check.sh` before every
commit. To skip it once, use `git commit --no-verify`.

## Commands

All of these run from the project folder.

| What | Command |
| --- | --- |
| Everything a change must pass: import, unit tests, scene tests, smoke run of the main scene | `tools/check.sh` |
| Unit tests only (optionally only files whose name contains a word) | `tools/godot.sh --headless --path . -s res://tests/run_tests.gd [-- clock]` |
| One scene test | `tools/godot.sh --headless --path . res://tests/scenes/click_winston.tscn` |
| Play Kilnside with the work week, map, autosave and festival | `tools/godot.sh --path .` |
| Play from a new file to the last walk, using a separate test save | `tools/godot.sh --headless --fixed-fps 15 res://tools/play_kilnside.tscn` |
| Open the original street for art work, in timeless mode | `tools/godot.sh --path . res://scenes/main.tscn` |
| Screenshots of the game | `tools/godot.sh --path . -s res://tools/capture.gd -- --out <folder> [options]` (options are listed at the top of `tools/capture.gd`) |
| Rebuild the renders that come from test scenes into `build/renders/`, to compare with `docs/renders/` | `tools/renders.sh` |
| Build a character's body in Blender (looks are listed in the script) | `/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/art/make_body.py -- --look hero` |
| Paint the street textures | `python3 tools/art/make_textures.py` |

## Tests

- **Unit tests**: `tests/test_*.gd`, methods named `test_*`, built on
  `tests/test_case.gd`. They don't load scenes. The tests that check refused
  choices print errors on purpose.
- **Scene tests**: `tests/scenes/*.tscn`. Each loads real scenes, prints
  `PASS` or `FAIL` and a reason, and quits with 0 or 1. They run as scenes
  rather than with `-s` because a `-s` script can't use the autoloads
  (`Clock`, `Stories`) by name.
- After adding a script with a new `class_name`, `tools/check.sh` imports
  first, so Godot knows the class.

## Test scenes and the hero's routine

The scenes in `scenes/tests/` reuse `main.tscn` and turn off the hero's
daily routine (`HeroRoutine.disable_all`), so the hero stays where the scene
puts them and no card covers the shot.

## Building Kilnside for macOS

Install the Godot 4.6.3 macOS export template. With no existing
`export_presets.cfg`, copy `tools/kilnside_macos.cfg` to that filename in
the project root. If you have local presets, merge the Kilnside preset
under a free number. Keep the palette include filter when exporting.

```bash
mkdir -p build
tools/godot.sh --headless --path . --export-release Kilnside build/Kilnside.app
codesign --verify --deep --strict build/Kilnside.app
tools/godot.sh --headless --fixed-fps 15 --main-pack "$PWD/build/Kilnside.app/Contents/Resources/Ordinary.pck" res://tools/play_kilnside.tscn
```

This creates an ad hoc signed universal app for local use. The playthrough
uses the exported data with the editor binary because the release launcher
only opens the main scene. It clicks through the map, chooses silence,
reloads the first morning's checkpoint and follows the full ending.
The regular scene suite also checks all 52 encounters and all 20 street
changes. Saves are in `user://kilnside.cfg`. The playthrough only touches
`user://kilnside-playtest.cfg`.
