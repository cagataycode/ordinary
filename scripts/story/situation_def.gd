class_name SituationDef
extends Resource
## One of a story's three situations (docs/design.md#story-template): one
## place, a time window, a set length, a physical opening and four options.
## Lines are written as in SituationOption.

## How the situation opens, set by how the last one went.
enum Tone { WARM, COOL, STRAINED }

enum WrongAnswer { PITY, PRAISE, RESCUE, ADVICE }

## The wrong answers each step may offer: pity or praise when they let the
## hero in, the rescue when they face it, advice when they turn outward.
const WRONG_ANSWERS_BY_STEP := [
	[WrongAnswer.PITY, WrongAnswer.PRAISE],
	[WrongAnswer.RESCUE],
	[WrongAnswer.ADVICE],
]

## A voice line fits in what a speech bubble holds: three lines of about 28.
const VOICE_MAX_CHARS := 84

@export var title: String
@export var place: StringName
## When it can play: usually one window, sometimes a weekday and a weekend one.
@export var windows: Array[TimeWindow] = []
## How far the clock jumps when it ends, in in-game minutes.
@export_range(5, 240, 5) var length_minutes := 30
## Resolved by leaving or by staying nearby, not by stepping in.
@export var is_space := false
@export var wrong_answer := WrongAnswer.PITY
@export var options: Array[SituationOption] = []

@export_group("Openings")
@export var opening: PackedStringArray
## Empty: the warm opening.
@export var cool_opening: PackedStringArray
## After strain. It also closes the trait's approach.
@export var strained_opening: PackedStringArray

@export_group("Voices")
## The traits' voices in the hero's head (docs/design.md#the-traits-voices):
## at most one line each, shared by all three openings, spoken before the
## choice. Plain text; the screen adds the trait's name. Empty: that trait
## stays quiet here. One field per trait keeps the budget of three.
@export var voice_reason: String
@export var voice_spirit: String
@export var voice_appetite: String


func is_open_at(day: int, minute: int) -> bool:
	for w in windows:
		if w and w.contains(day, minute):
			return true
	return false


## The first option of a kind, or null.
func option(kind: SituationOption.Kind) -> SituationOption:
	for o in options:
		if o and o.kind == kind:
			return o
	return null


func opening_for(tone: Tone) -> PackedStringArray:
	match tone:
		Tone.STRAINED:
			if not strained_opening.is_empty():
				return strained_opening
		Tone.COOL:
			if not cool_opening.is_empty():
				return cool_opening
	return opening


## The line a trait's voice may say here, or "".
func voice(trait_lean: StoryDef.Lean) -> String:
	match trait_lean:
		StoryDef.Lean.REASON:
			return voice_reason
		StoryDef.Lean.SPIRIT:
			return voice_spirit
	return voice_appetite


## Lines spoken by residents, the budget's unit: every line that isn't a
## stage direction, across openings and options.
func resident_line_count() -> int:
	var n := _spoken(opening) + _spoken(cool_opening) + _spoken(strained_opening)
	for o in options:
		if o:
			n += _spoken(o.lines)
	return n


## What breaks the story template, for situation `step` (0 to 2) of a
## required story. Empty when it fits.
func problems(step: int) -> PackedStringArray:
	var found := PackedStringArray()
	if title.is_empty():
		found.append("no title")
	if place.is_empty():
		found.append("no place")
	found.append_array(_window_problems())
	if opening.is_empty():
		found.append("no opening")
	if strained_opening.is_empty():
		found.append("no strained opening")
	for lean in StoryDef.Lean.values():
		var line := voice(lean)
		if line.length() > VOICE_MAX_CHARS:
			found.append("%s voice is %d characters, wants %d at most" % [
					StoryDef.Lean.keys()[lean], line.length(), VOICE_MAX_CHARS])
	if step >= 0 and step < WRONG_ANSWERS_BY_STEP.size() and wrong_answer not in WRONG_ANSWERS_BY_STEP[step]:
		found.append("%s doesn't fit step %d" % [WrongAnswer.keys()[wrong_answer], step + 1])
	for kind in SituationOption.Kind.values():
		var count := options.filter(func(o): return o and o.kind == kind).size()
		if count != 1:
			found.append("%d %s options, wants 1" % [count, SituationOption.Kind.keys()[kind]])
	for o in options:
		if o:
			found.append_array(_option_problems(o))
	return found


## The checks an optional story's situation needs: it doesn't follow the template.
func basic_problems() -> PackedStringArray:
	var found := PackedStringArray()
	if place.is_empty():
		found.append("no place")
	found.append_array(_window_problems())
	if options.is_empty():
		found.append("no options")
	return found


func _window_problems() -> PackedStringArray:
	var found := PackedStringArray()
	if windows.is_empty():
		found.append("no window")
		return found
	var free := false
	for w in windows:
		if not w or not w.is_valid():
			found.append("a window isn't a time span: %s" % (w.describe() if w else "empty"))
		elif w.meets_free_time():
			free = true
	if not free:
		found.append("never open in the hero's free time")
	return found


func _option_problems(o: SituationOption) -> PackedStringArray:
	var found := PackedStringArray()
	var kind_name: String = SituationOption.Kind.keys()[o.kind]
	if o.outcome not in _outcomes_for(o.kind):
		var wanted := PackedStringArray()
		for w in _outcomes_for(o.kind):
			wanted.append(SituationOption.Outcome.keys()[w])
		found.append("%s %s, wants %s" % [kind_name,
				SituationOption.Outcome.keys()[o.outcome], " or ".join(wanted)])
	if o.kind == SituationOption.Kind.BE_THERE and o.hero_act.is_empty():
		found.append("BE_THERE has no hero act")
	if o.kind in [SituationOption.Kind.APPROACH, SituationOption.Kind.WRONG] and o.label.is_empty():
		found.append("%s has no label" % kind_name)
	if o.kind != SituationOption.Kind.LEAVE and o.lines.is_empty():
		found.append("%s has no lines" % kind_name)
	return found


## The outcomes the template allows for each kind of option.
func _outcomes_for(kind: SituationOption.Kind) -> Array:
	match kind:
		SituationOption.Kind.WRONG:
			if wrong_answer == WrongAnswer.RESCUE:
				return [SituationOption.Outcome.STRAINS]
			return [SituationOption.Outcome.RESOLVES_COOL]
		SituationOption.Kind.LEAVE:
			if is_space:
				return [SituationOption.Outcome.STRAINS, SituationOption.Outcome.RESOLVES_WARM]
			return [SituationOption.Outcome.STRAINS]
	return [SituationOption.Outcome.RESOLVES_WARM]


static func _spoken(lines: PackedStringArray) -> int:
	var n := 0
	for line in lines:
		if not line.strip_edges().begins_with("("):
			n += 1
	return n
