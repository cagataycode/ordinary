class_name RoutineEntry
extends Resource
## One stretch of a resident's day: where they are and what they're doing
## (docs/design.md#story-template). A routine is a list of these, with
## weekday and weekend versions told apart by their windows' days.

@export var window: TimeWindow
## A place id, e.g. &"laundrette".
@export var place: StringName
## The clip role they play there, e.g. &"folding" or &"sit".
@export var activity: StringName


static func make(at: StringName, doing: StringName, when: TimeWindow) -> RoutineEntry:
	var r := RoutineEntry.new()
	r.place = at
	r.activity = doing
	r.window = when
	return r
