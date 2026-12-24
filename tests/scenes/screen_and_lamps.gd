extends Node
## The interface sits on its own 640x360 grid over a 1280x720 picture: every
## layer must be scaled up to it, and menus must take clicks where they show.
## Also checks that lamp shadows stay within their limit while the hero walks.
const Chapter = preload("res://scenes/kilnside.tscn")
const Mode = preload("res://scripts/kilnside/chapter.gd").Mode
const Plan = preload("res://scripts/kilnside/plan.gd")


func _ready() -> void:
	var game := Chapter.instantiate()
	game.save.path = "user://screen-test.cfg"
	add_child(game)
	for i in 2000:
		await get_tree().process_frame
		if game.mode == Mode.TITLE:
			break
	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if layer.scale != Vector2.ONE * PixelScreen.UI_SCALE:
			_finish("%s isn't scaled to the screen" % layer.get_path())
			return
	var button: Button = game.guide._buttons["Walk down Kiln Road    ↵"]
	var at := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		get_viewport().push_input(event, true)
	await get_tree().process_frame
	if game.mode != Mode.INTRO:
		_finish("a click on the title's button didn't start the story")
		return
	for place in ["laundrette", "bench", "cafe"]:
		game._place_hero(Plan.point(place))
		for i in 90:
			await get_tree().process_frame
		game.lighting.update(game.player.global_position, 1.0)
		var casting := get_tree().get_nodes_in_group(&"lamps").filter(
				func(l: OmniLight3D) -> bool: return l.shadow_enabled).size()
		if casting == 0 or casting > Lighting.CASTERS:
			_finish("%d lamps cast shadows at %s" % [casting, place])
			return
	_finish("")


func _finish(problem: String) -> void:
	print("PASS screen_and_lamps: layers fit, the title takes clicks, lamp shadows within limit"
			if problem.is_empty() else "FAIL screen_and_lamps: " + problem)
	get_tree().quit(0 if problem.is_empty() else 1)
