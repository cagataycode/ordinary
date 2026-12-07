class_name SituationOption
extends Resource
## One of a situation's four options (docs/design.md#story-template).
##
## Lines are written one per entry: "speaker: what they say", or a stage
## direction in brackets, "(He props the door open.)".

enum Kind {
	BE_THERE,  ## "…": listen, sit, wait or lend a hand. Any hero, never closes.
	APPROACH,  ## The story's trait approach, for a hero strong enough in it.
	WRONG,  ## The tempting wrong answer: pity, praise, the rescue or advice.
	LEAVE,  ## The hero walks away. Not shown as an option.
}

enum Outcome {
	RESOLVES_WARM,  ## The story steps on; the next situation opens warm.
	RESOLVES_COOL,  ## The story steps on; the next situation opens cool.
	STRAINS,  ## Stays open and gains strain.
	WAITS,  ## Stays open, no strain (optional stories).
}

@export var kind := Kind.BE_THERE
## What appears beside the hero. Empty for "be there", which shows "…", and
## for leaving, which isn't shown.
@export var label: String
## What the hero does, as a clip role: &"sit", &"wait", &"follow", &"lend_hand".
@export var hero_act: StringName
@export var lines: PackedStringArray
@export var outcome := Outcome.RESOLVES_WARM


static func make(k: Kind, result: Outcome, said := "", reply := PackedStringArray()) -> SituationOption:
	var o := SituationOption.new()
	o.kind = k
	o.outcome = result
	o.label = said
	o.lines = reply
	return o


## The text beside the hero.
func shown_label() -> String:
	return "…" if kind == Kind.BE_THERE else label


func resolves() -> bool:
	return outcome == Outcome.RESOLVES_WARM or outcome == Outcome.RESOLVES_COOL
