extends Node
## Scene test, run by tools/check.sh: in timeless mode (Stories.timeless) a
## whole story plays in one sitting, at an hour when it's normally closed.
## At 7:00 on day 0 Winston is out; the hero walks up, says "…" (be there)
## in each situation, steps back and comes again, and he's Contributing
## before the day ends. Quits with 0 if so, 1 if not.
##   godot --headless --path . res://tests/scenes/timeless_arc.tscn

const MAIN := "res://scenes/main.tscn"


func _ready() -> void:
	Stories.timeless = true
	var scene: Node = (load(MAIN) as PackedScene).instantiate()
	add_child(scene)
	await _frames(30)
	var day := Clock.day
	Clock.set_time(day, 7 * 60)
	await _frames(10)
	var player: Player = scene.get_node("Player")
	var ui := scene.get_node("TalkUI") as TalkUI
	var winston := scene.find_child("Winston", true, false) as CharacterModel
	var state := Stories.book.state_of(&"winston")
	if winston == null or not winston.is_visible_in_tree():
		_finish(false, "Winston isn't out at 7:00 in timeless mode")
		return

	for step in 3:
		player.global_position = winston.global_position + Vector3(6, 0, 0)
		await _frames(3)
		player.global_position = winston.global_position + Vector3(2, 0, 0)
		await _frames(3)
		if Clock.is_running():
			_finish(false, "situation %d didn't start" % (step + 1))
			return
		# Move every bubble on, and pick "…" (always last) when asked.
		for i in 3000:
			if Clock.is_running():
				break
			var choices := ui._choices
			if choices.visible:
				_key(KEY_1 + choices.get_child_count() - 1)
			elif ui.is_showing():
				_key(KEY_ENTER)
			await _frames(2)
		if not Clock.is_running():
			_finish(false, "situation %d didn't end" % (step + 1))
			return
		await _frames(2)
		if state.state != step + 1:
			_finish(false, "after situation %d Winston is %s" % [step + 1, state.describe()])
			return

	_finish(state.is_done() and Clock.day == day,
			"Winston is %s on day %d (started day %d)" % [state.describe(), Clock.day, day])


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		get_viewport().push_input(event)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _finish(ok: bool, message: String) -> void:
	print("%s timeless_arc: %s" % ["PASS" if ok else "FAIL", message])
	get_tree().quit(0 if ok else 1)
