extends Node3D
## A lineup on the street block for tools/capture.gd: each body in `bodies`,
## in each of `postures`, side by side (the player is hidden).
##   godot --path . -s res://tools/capture.gd -- --scene res://scenes/tests/posture_lineup.tscn --out <folder>
## posture_lineup.tscn: the hero and the older adult, slumped, neutral and open.
## body_lineup.tscn: the four body types, neutral.
## build_lineup.tscn: the builds on the adult, and one on the older adult.

@export var bodies: Array[PackedScene] = []
## Posture for each copy: 1 slumped, 0 neutral, -1 open.
@export var postures: PackedFloat32Array = [0.0]
@export var start := Vector3(-6.4, 0, 2.0)
@export var spacing := 1.0
## Which way they face (rotation about up). PI faces the camera's default view;
## PI * 0.75 shows their profile.
@export var turn := PI


func _enter_tree() -> void:
	HeroRoutine.disable_all(self)


func _ready() -> void:
	for player in find_children("*", "Player", true, false):
		player.get_node("Model").visible = false
	var people: Array[CharacterModel] = []
	for body in bodies:
		for posture in postures:
			var person := body.instantiate() as CharacterModel
			person.posture = posture
			add_child(person)
			person.position = start + Vector3(spacing * people.size(), 0, 0)
			person.rotation.y = turn
			people.append(person)
	# Stand them on whatever is below once the level's collision exists.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	for person in people:
		var from := person.global_position + Vector3.UP * 3.0
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, 1))
		if hit:
			person.global_position.y = hit.position.y
