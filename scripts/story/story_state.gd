class_name StoryState
extends RefCounted
## Where one story stands, and the rules that move it
## (docs/design.md#story-system). Plain logic: the caller says which day it is.
##
## - A situation plays at most once a day, whatever its outcome, so a story
##   moves at most one state a day.
## - What a situation changes waits for the night: its outcome is applied in
##   settle(), when the hero sleeps. The next situation, the strain and the
##   warmth all show the following day.
## - The option's outcome comes from the story data. Leaving and the rescue
##   gain strain, up to 2; in a space situation leaving can resolve instead.
## - Resolving clears strain. Contributing is permanent.
## - Color spreads from the story's place, further with each step, creeping
##   out over a few nights. It never shrinks
##   (docs/design.md#color-spreads-from-peoples-places).

enum State { WITHDRAWN, TRUSTING, ACCEPTING, CONTRIBUTING }

const MAX_STRAIN := 2
const NONE := -1

## How far the color reaches from the story's place at each state, in
## meters along walkable ground. Placeholders, to tune on the slice.
const PATCH_SIZES: Array[float] = [0.0, 6.0, 20.0, 50.0]
## The patch where a contribution lands, when that isn't the story's place.
const CONTRIBUTION_PATCH := 20.0
## Nights the edge takes to creep out to its new size after a step.
const CREEP_NIGHTS := 3

var story: StoryDef
var state := State.WITHDRAWN
## 0 to 2. Each point takes one off the story's warmth.
var strain := 0
## The last step resolved cool: the next situation opens cool.
var cool := false
## The first day in the Contributing state, when the change appears; -1 before.
var contributing_since := NONE
## Meters the color reaches from the story's place, as of this morning.
var patch := 0.0
## Meters it reaches from where the contribution landed, if that's elsewhere.
var contribution_patch := 0.0

var memory := ""
var _played_day := NONE  # The day a situation last played.
var _pending := NONE  # Its outcome, applied tonight. NONE if nothing played.
var _creep_from := 0.0  # The patch's size when the story last stepped.


func _init(def: StoryDef) -> void:
	story = def


## The situation waiting for the hero, or null when the story is done.
func situation() -> SituationDef:
	if state < story.situations.size():
		return story.situations[state]
	return null


func is_done() -> bool:
	return situation() == null


## A situation can play today: the story isn't done and hasn't played today.
func can_play(day: int) -> bool:
	return not is_done() and _played_day != day


## Its situation can start now: it can play today and its window is open.
func is_open_at(day: int, minute: int) -> bool:
	return can_play(day) and situation().is_open_at(day, minute)


## How the next situation opens.
func tone() -> SituationDef.Tone:
	if strain > 0:
		return SituationDef.Tone.STRAINED
	return SituationDef.Tone.COOL if cool else SituationDef.Tone.WARM


## Strain closes the trait's approach. Whether the hero is strong enough in
## the trait is the hero's side, not the story's.
func offers_approach() -> bool:
	return tone() != SituationDef.Tone.STRAINED


## The hero ends today's situation with one of its options; leaving is
## LEAVE. Returns the outcome, which applies tonight. Refused (WAITS, nothing
## recorded) if no situation can play today.
func choose(day: int, kind: SituationOption.Kind) -> SituationOption.Outcome:
	if not can_play(day):
		push_error("StoryState %s: no situation to play on day %d" % [story.id, day])
		return SituationOption.Outcome.WAITS
	var option := situation().option(kind)
	if not option:
		push_error("StoryState %s: situation %d has no %s option"
				% [story.id, state + 1, SituationOption.Kind.keys()[kind]])
		return SituationOption.Outcome.WAITS
	_played_day = day
	_pending = option.outcome
	return option.outcome


## The night: applies today's outcome, if a situation played. `new_day` is
## the day about to start.
func settle(new_day: int) -> void:
	match _pending:
		SituationOption.Outcome.RESOLVES_WARM, SituationOption.Outcome.RESOLVES_COOL:
			state = mini(state + 1, State.CONTRIBUTING) as State
			strain = 0
			cool = _pending == SituationOption.Outcome.RESOLVES_COOL
			_creep_from = patch
			if state == State.CONTRIBUTING and contributing_since == NONE:
				contributing_since = new_day
		SituationOption.Outcome.STRAINS:
			strain = mini(strain + 1, MAX_STRAIN)
	_pending = NONE
	_creep()


## For testing without the clock (Stories.timeless): applies the outcome of
## the situation just played at once, as if a night had passed, with the
## color already at its new size, and frees the day so the next situation can
## play right away.
func settle_now(day: int) -> void:
	settle(day)
	patch = maxf(patch, patch_target())
	if state == State.CONTRIBUTING and has_contribution_patch():
		contribution_patch = CONTRIBUTION_PATCH
	_played_day = NONE


## How far the story's color is headed at its state. An optional story
## colors its own spot, no further than a Trusting patch.
func patch_target() -> float:
	var size := PATCH_SIZES[state]
	return size if story.required else minf(size, PATCH_SIZES[State.TRUSTING])


## True when the contribution lands somewhere other than the story's place,
## and so starts a second patch there.
func has_contribution_patch() -> bool:
	return story.contribution != null and not story.contribution.place.is_empty() \
			and story.contribution.place != story.place


## The patches the story colors the street with, for the color map:
## [{source = place id, radius = meters}].
func patches() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if patch > 0.0:
		found.append({source = story.place, radius = patch})
	if contribution_patch > 0.0:
		found.append({source = story.contribution.place, radius = contribution_patch})
	return found


# Each night the edge moves a third of the way from where it was at the last
# step to where it's headed. Patches only grow.
func _creep() -> void:
	var target := patch_target()
	if patch < target:
		patch = minf(target, patch + (target - _creep_from) / CREEP_NIGHTS)
	if state == State.CONTRIBUTING and has_contribution_patch():
		contribution_patch = minf(CONTRIBUTION_PATCH,
				contribution_patch + CONTRIBUTION_PATCH / CREEP_NIGHTS)


## State minus strain: -2 to 3.
func warmth() -> int:
	return state - strain


## "Accepting, strain 1", for the debug overlay.
func describe() -> String:
	var text: String = State.keys()[state].capitalize()
	if strain > 0:
		text += ", strain %d" % strain
	return text


func last_visit() -> int:
	return _played_day


func snapshot() -> Dictionary:
	return {
		state=state, strain=strain, cool=cool, since=contributing_since,
		patch=patch, contribution=contribution_patch, creep=_creep_from,
		played=_played_day, pending=_pending, memory=memory,
	}


func restore(data: Dictionary) -> void:
	state = data.state as State
	strain = data.strain
	cool = data.cool
	contributing_since = data.since
	patch = data.patch
	contribution_patch = data.contribution
	_creep_from = data.creep
	_played_day = data.played
	_pending = data.pending
	memory = data.get("memory","")
