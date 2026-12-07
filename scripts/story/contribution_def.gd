class_name ContributionDef
extends Resource
## A story's last scene, after the step to Contributing
## (docs/design.md#story-template). It has no choices. It plays if the hero
## is nearby once its window opens; otherwise the change is simply there.

@export var title: String
@export var place: StringName
## When it can first play, from the day after the last step.
@export var window: TimeWindow
## About five lines.
@export var lines: PackedStringArray
## After a cool last step. Empty: the first line only.
@export var cool_lines: PackedStringArray

@export_group("What it leaves")
## The street generators' prop, which stays.
@export var prop: StringName
## Their part in the square's chord.
@export var chord_part: StringName
## Their piece of the hero's color in the outro.
@export var outro_piece: StringName


func lines_for(cool: bool) -> PackedStringArray:
	if not cool:
		return lines
	if not cool_lines.is_empty():
		return cool_lines
	return lines.slice(0, 1)
