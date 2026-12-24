extends Node
## Scene test, run by tools/check.sh: at 6:40 Winston is still in the
## laundrette doorway but nothing is open, so a click on him walks the hero
## up and he nods instead of starting a situation. Quits with 0 if he nodded
## once and the clock kept running, 1 if not.
##   godot --headless --path . res://tests/scenes/winston_nods.tscn

const MAIN := "res://scenes/main.tscn"


func _ready() -> void:
	Stories.timeless = false  # This test checks the hours.
	var scene: Node = (load(MAIN) as PackedScene).instantiate()
	HeroRoutine.disable_all(scene)
	add_child(scene)
	await _frames(30)
	Clock.set_time(Clock.day, 6 * 60 + 40)
	await _frames(10)
	var player: Player = scene.get_node("Player")
	var winston := scene.find_child("Winston", true, false) as CharacterModel
	var spot := scene.find_child("WinstonSpot", true, false) as SituationSpot
	if winston == null or not winston.is_visible_in_tree():
		_finish(false, "Winston isn't out at 6:40")
		return
	player.global_position = winston.global_position + Vector3(4, 0, 3)
	await _frames(20)

	var camera := get_viewport().get_camera_3d()
	var at := camera.unproject_position(winston.global_position + Vector3.UP * 0.9)
	_click(at, true)
	await _frames(1)
	_click(at, false)
	await _frames(2)
	if not player.is_moving():
		_finish(false, "the click didn't start the hero walking")
		return
	for i in 600:
		if not player.is_moving():
			break
		await get_tree().process_frame
	await _frames(2)
	if not Clock.is_running():
		_finish(false, "a situation started at 6:40")
		return
	_finish(spot.nods == 1 and winston.is_gesturing(),
			"Winston nodded %d time(s), %s" % [spot.nods, "nodding" if winston.is_gesturing() else "not nodding"])


func _click(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	get_viewport().push_input(event, true)  # `at` is in render pixels, not window ones


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _finish(ok: bool, message: String) -> void:
	print("%s winston_nods: %s" % ["PASS" if ok else "FAIL", message])
	get_tree().quit(0 if ok else 1)
