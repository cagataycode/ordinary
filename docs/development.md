# Development

How to set up, check and test the game. The design is in
[design.md](design.md), and the plan and what's built so far are in
[plan.md](plan.md).

## Versions

| Tool | Version | Used for |
| --- | --- | --- |
| Godot | 4.6.3 stable (Forward+) | the game, tests, screenshots |
| Blender | 5.3.0 | `tools/art/make_character.py` |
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
| Play with the hours enforced (timed mode: residents keep their routines, situations only in their windows, the waking card and the train). Timeless mode is the default; the F1 overlay's checkbox switches too | `tools/godot.sh --path . -- --timed` |
| Screenshots of the game | `tools/godot.sh --path . -s res://tools/capture.gd -- --out <folder> [options]` (options are listed at the top of `tools/capture.gd`) |
| Rebuild the renders that come from test scenes into `build/renders/`, to compare with `docs/renders/` | `tools/renders.sh` |
| Build a character in Blender | `/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/art/make_character.py -- --look hero` |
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
