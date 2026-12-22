class_name HeroTraits
extends RefCounted
## The hero's three hidden traits (docs/design.md#rpg-progression): how many
## times the hero has used each trait's approach. Uses count only after the
## night, when settle() runs. Nothing here is ever shown as a number.

var _uses: Dictionary[int, int] = {}  # StoryDef.Lean -> settled uses
var _pending: Dictionary[int, int] = {}  # Uses today, settled tonight.


func uses(lean: StoryDef.Lean) -> int:
	return _uses.get(lean, 0)


## The hero chose a trait's approach today.
func record(lean: StoryDef.Lean) -> void:
	_pending[lean] = _pending.get(lean, 0) + 1


## The night: today's uses count from tomorrow.
func settle() -> void:
	for lean in _pending:
		_uses[lean] = uses(lean) + _pending[lean]
	_pending.clear()


## A trait's approach at situation `step` (0 to 2): always at a first
## meeting, after one use at the second, after two at the third
## (docs/design.md#dialogue).
func approach_open(step: int, lean: StoryDef.Lean) -> bool:
	return uses(lean) >= step


## The traits whose voices the hero hears: used at least once, the strongest
## first (docs/design.md#the-traits-voices). Ties keep Reason, Spirit,
## Appetite order.
func voices() -> Array[int]:
	var found: Array[int] = []
	for lean in StoryDef.Lean.values():
		if uses(lean) > 0:
			found.append(lean)
	found.sort_custom(func(a: int, b: int) -> bool:
		return uses(a) > uses(b) or (uses(a) == uses(b) and a < b))
	return found


func snapshot() -> Dictionary:
	return {uses=_uses.duplicate(), pending=_pending.duplicate()}


func restore(data: Dictionary) -> void:
	_uses.assign(data.uses)
	_pending.assign(data.pending)
