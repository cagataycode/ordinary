extends Node
## Scene test, run by tools/check.sh: at 19:00 a click on Winston walks the
## hero up to him and his situation starts. Loads the real main scene, clicks
## where Winston is drawn, and quits with 0 if the situation started (the
## talk holds the Clock), 1 if not.
##   godot --headless --path . res://tests/scenes/click_winston.tscn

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
	# Give the walk up to 10 seconds.
	for i in 600:
		if not player.is_moving():
			break
		await get_tree().process_frame
	var distance := player.global_position.distance_to(winston.global_position)
	_finish(not Clock.is_running(),
			"hero stopped %.2f m from Winston, situation %s" % [distance, "started" if not Clock.is_running() else "didn't start"])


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
	print("%s click_winston: %s" % ["PASS" if ok else "FAIL", message])
	get_tree().quit(0 if ok else 1)
