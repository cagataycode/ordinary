extends Node
## Scene test, run by tools/check.sh: the hero's talk hint
## (docs/design.md#dialogue). At 19:00, standing 4 m from Winston with him off
## to the hero's left, the hero's head turns left toward him; 10 m away, it
## doesn't turn. Quits with 0 if both hold, 1 if not.
##   godot --headless --path . res://tests/scenes/hero_looks.tscn

const MAIN := "res://scenes/main.tscn"


func _ready() -> void:
	Stories.timeless = false  # This test checks the hours.
	var scene: Node = (load(MAIN) as PackedScene).instantiate()
	HeroRoutine.disable_all(scene)
	add_child(scene)
	await _frames(30)
	Clock.set_time(Clock.day, 19 * 60)
	await _frames(10)
	var player: Player = scene.get_node("Player")
	var winston := scene.find_child("Winston", true, false) as Node3D
	if winston == null or not winston.is_visible_in_tree():
		_finish(false, "Winston isn't out at 19:00")
		return

	# Winston 60 degrees to the hero's left, 4 m off: inside look_radius,
	# outside the situation's start_radius.
	var near := await _turn_at(player, winston, 4.0, 60.0)
	if near < 20.0:
		_finish(false, "4 m from Winston, 60° to the left, the head turned %.1f°" % near)
		return
	var far := await _turn_at(player, winston, 10.0, 60.0)
	if absf(far) > 2.0:
		_finish(false, "10 m from Winston the head still turned %.1f°" % far)
		return
	_finish(true, "head turned %.1f° toward Winston at 4 m, %.1f° at 10 m" % [near, far])


# Stands the hero `distance` m from the person with them `left` degrees to the
# hero's left, waits a second, and returns how far the head has turned.
func _turn_at(player: Player, person: Node3D, distance: float, left: float) -> float:
	var away := Vector3(1, 0, 0) * distance
	player.stop()
	player.global_position = person.global_position + away
	# Face so the person is `left` degrees round to the left (+ about up).
	var to_person := atan2(-away.x, -away.z)
	player.model.rotation.y = to_person - deg_to_rad(left)
	await get_tree().create_timer(1.5).timeout
	return player.character.head_degrees()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _finish(ok: bool, message: String) -> void:
	print("%s hero_looks: %s" % ["PASS" if ok else "FAIL", message])
	get_tree().quit(0 if ok else 1)
