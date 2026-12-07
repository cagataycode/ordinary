@tool
class_name Place
extends Marker3D
## A named spot in the world that stories refer to by id: where a story's
## situations happen and its color spreads from, or where a contribution
## lands (StoryDef.place, SituationDef.place, ContributionDef.place). Put it on
## the ground in front of the door or spot.

@export var id: StringName


func _enter_tree() -> void:
	add_to_group(&"places")
