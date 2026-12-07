extends Node3D
## Clip check: the hero holding several library clips side by side on the
## street block (the player hidden), for tools/capture.gd:
##   godot --path . -s res://tools/capture.gd -- --scene res://scenes/tests/clip_lineup.tscn --out <folder>

const HERO := preload("res://scenes/characters/hero.tscn")

@export var clips: PackedStringArray = ["Walk_Carry", "Idle_FoldArms", "Idle_Rail", "Consume", "Idle_TalkingPhone"]
## Where in each clip to hold, from 0 to 1.
@export_range(0.0, 1.0) var at := 0.35
@export var start := Vector3(-5.2, 0, 2.0)
@export var spacing := 1.1


func _enter_tree() -> void:
	HeroRoutine.disable_all(self)


func _ready() -> void:
	for player in find_children("*", "Player", true, false):
		player.get_node("Model").visible = false
	var heroes: Array[CharacterModel] = []
	for i in clips.size():
		var hero := HERO.instantiate() as CharacterModel
		hero.anim_fps = 0.0
		add_child(hero)
		hero.position = start + Vector3(spacing * i, 0, 0)
		hero.rotation.y = PI
		var player := hero.find_children("*", "AnimationPlayer", true, false).front() as AnimationPlayer
		player.play(clips[i], 0.0)
		player.seek(player.current_animation_length * at, true)
		player.speed_scale = 0.0
		heroes.append(hero)
	# Stand them on whatever is below once the level's collision exists.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	for hero in heroes:
		var from := hero.global_position + Vector3.UP * 3.0
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, 1))
		if hit:
			hero.global_position.y = hit.position.y
