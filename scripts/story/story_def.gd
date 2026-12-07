class_name StoryDef
extends Resource
## One resident's story (docs/design.md#story-template): who they are, where
## they spend their day, how they can be noticed, three situations and the
## change they leave behind. Data only; the story rules keep its state.

enum Lean { REASON, SPIRIT, APPETITE }
enum LifeTask { WORK, FRIENDSHIP, LOVE }

## A required story's situations: let in, face it, turn outward.
const STEPS := 3

@export var id: StringName
## Their name, e.g. "Winston Clarke".
@export var resident: String
## The home area's id.
@export var area: StringName
## Where the story's color spreads from: the spot its situations happen at,
## a place id like the situations' (docs/design.md#color-spreads-from-peoples-places).
@export var place: StringName
## Counts toward area warmth. Optional stories don't follow the template.
@export var required := true
## The trait whose approach the story offers.
@export var lean := Lean.REASON
## The life task they avoid.
@export var avoids := LifeTask.WORK
## Where that task lives. Their route bends around it until they face it.
@export var avoided_place: StringName
@export var cue: StoryCue
## Where they are through the day, weekdays and weekends.
@export var routine: Array[RoutineEntry] = []
@export var situations: Array[SituationDef] = []
@export var contribution: ContributionDef


## Where their routine has them at a time, or null if they're off the map.
func where_at(day: int, minute: int) -> RoutineEntry:
	for r in routine:
		if r and r.window and r.window.contains(day, minute):
			return r
	return null


## What breaks the story template. Empty when the story fits.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if id.is_empty():
		found.append("no id")
	if resident.is_empty():
		found.append("no resident")
	if area.is_empty():
		found.append("no area")
	if not required:
		for i in situations.size():
			_add(found, "situation %d" % (i + 1),
					situations[i].basic_problems() if situations[i] else PackedStringArray(["empty"]))
		if situations.is_empty():
			found.append("no situations")
		return found

	if place.is_empty():
		found.append("no place for its color to spread from")
	if avoided_place.is_empty():
		found.append("no avoided place")
	if not cue or cue.behavior.is_empty() or (cue.line.is_empty() and cue.caption.is_empty()):
		found.append("no cue, or a cue without a behavior and a line or a caption")
	elif Conversation.pages(cue.line).size() > 1:
		found.append("the cue's line doesn't fit one bubble")
	if routine.is_empty():
		found.append("no routine")
	for r in routine:
		if not r or r.place.is_empty() or not r.window or not r.window.is_valid():
			found.append("a routine entry needs a place and a valid window")
			break
	if situations.size() != STEPS:
		found.append("%d situations, wants %d" % [situations.size(), STEPS])
	var space := false
	for i in situations.size():
		var s := situations[i]
		if not s:
			found.append("situation %d is empty" % (i + 1))
			continue
		space = space or s.is_space
		_add(found, "situation %d" % (i + 1), s.problems(i))
	if not space:
		found.append("no space situation")
	_add(found, "contribution", _contribution_problems())
	return found


func _contribution_problems() -> PackedStringArray:
	var found := PackedStringArray()
	var c := contribution
	if not c:
		found.append("missing")
		return found
	if c.place.is_empty():
		found.append("no place")
	if not c.window or not c.window.is_valid():
		found.append("no valid window")
	if c.lines.is_empty():
		found.append("no lines")
	if c.prop.is_empty() or c.chord_part.is_empty() or c.outro_piece.is_empty():
		found.append("it must leave a prop, a chord part and an outro piece")
	return found


static func _add(found: PackedStringArray, where: String, problems: PackedStringArray) -> void:
	for p in problems:
		found.append("%s: %s" % [where, p])
