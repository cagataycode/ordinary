extends Node
## Plays a new file through the normal controls, including the commute, nights
## and the final procession. No time, position or story state is injected.
## tools/godot.sh --headless --fixed-fps 15 res://tools/play_kilnside.tscn
const Chapter = preload("res://scenes/kilnside.tscn")
const Mode = preload("res://scripts/kilnside/chapter.gd").Mode
const SAVE_PATH := "user://kilnside-playtest.cfg"
var game
var ui: TalkUI
var encounters := 0
var failed := false


func _ready() -> void:
	DirAccess.remove_absolute(SAVE_PATH)
	game = Chapter.instantiate()
	game.save.path = SAVE_PATH
	add_child(game)
	ui = game.get_node("TalkUI")
	await _ready_to_play()
	_key(KEY_ENTER)
	await _idle()
	for day in 8:
		print("Day ",Clock.day," ",Clock.describe())
		if not Clock.is_weekend():
			if day < 3:
				if day == 0:
					await _resume()
					_key(KEY_J)
					await get_tree().process_frame
					if not game.guide.reading or Stories.book.state_of("fiona").memory.is_empty():
						_fail("street notes")
						return
					_click(game.guide._buttons["clay_step"])
					await _idle()
					if Stories.book.state_of("edna").can_play(Clock.day):
						_fail("walk from notebook")
						return
				else:
					await _go("Lyle's")
					await _go("Clay Street")
			await _go("Boiler house")
			await _go("Square gardens")
			await _until(1050)
		if day != 1 and not Clock.is_weekend():
			await _go("Kilnside Cars")
		if day >= 3:
			await _until(1080)
			await _go("Laundrette")
			await _go("Lucky Star")
		await _go("Library")
		await _go("Kiln chimney")
		await _go("Basin Café")
		await _go("Square gardens")
		await _go("Primary school")
		await _go("Ginnel")
		await _until(1260)
		if day == 1:
			await _go("Kilnside Cars")
		await _go("Arches Lane")
		await _go("Moorings")
		await _go("Laundrette")
		for retry in 5:
			if Clock.day != day or game.mode != Mode.FREE:
				break
			_key(KEY_M)
			await get_tree().process_frame
			_click(game.guide._buttons["Home"])
			await _idle()
		for s in Stories.book.all():
			if s.state:
				print(s.story.id," ",s.state)
		if game.mode == Mode.END:
			break
		if Clock.day == day:
			_fail("couldn't sleep")
			return
	var save = game.save.read()
	if not save or game.mode != Mode.END or not Stories.book.ready_for_festival():
		_fail("did not reach ending")
		return
	print("PASS Kilnside, ",encounters," encounters, ",Clock.day," nights, final walk complete")
	DirAccess.remove_absolute(SAVE_PATH)
	get_tree().quit()


func _resume() -> void:
	var position_before: Vector3 = game.player.position
	var minute_before := Clock.minute
	game.queue_free()
	await get_tree().process_frame
	game = Chapter.instantiate()
	game.save.path = SAVE_PATH
	add_child(game)
	ui = game.get_node("TalkUI")
	await _ready_to_play()
	_key(KEY_ENTER)
	await _idle()
	if game.player.position.distance_to(position_before)>0.5 or absi(Clock.minute-minute_before)>1 \
			or Stories.book.state_of("fiona").can_play(Clock.day):
		_fail("reload lost pending choice or position")
	else:
		print("Restored the day at Lyle's")


func _ready_to_play() -> void:
	for i in 2000:
		await get_tree().process_frame
		if game.mode == Mode.TITLE:
			return
	_fail("title")


func _until(minute: int) -> void:
	for i in 70:
		if Clock.minute >= minute:
			return
		var left := minute-Clock.minute
		_key(KEY_M)
		await get_tree().process_frame
		_click(game.guide._buttons["+3 hours" if left >= 180 else ("+1 hour" if left >= 60 else "+15 min")])
		await _idle()
	_fail("wait")


func _go(title: String) -> void:
	for i in 4:
		if game.mode != Mode.FREE:
			return
		_key(KEY_M)
		await get_tree().process_frame
		if game.mode != Mode.MAP:
			_fail("map " + title)
			return
		var dest: Button = game.guide._buttons[title]
		_click(dest)
		var target: Vector3 = game.player.agent.target_position
		await _idle()
		if game.player.position.distance_to(target)<3.6 or game.mode != Mode.FREE:
			return
		if Clock.minute in range(1050,1052):
			return
	_fail("did not reach " + title)


func _idle() -> void:
	for i in 2000:
		await get_tree().process_frame
		if game.mode == Mode.END:
			return
		if game.mode != Mode.FREE or game.routine.is_busy():
			continue
		if ui._choices.visible:
			var spot = game.town.spots[ui.other.story_id]
			print("  ",Clock.describe()," ",spot.story_id," / ",spot.state().situation().title)
			encounters += 1
			if encounters == 1:
				# Handle Fiona’s keys in the street instead of using a number.
				var at: Vector3 = game.staging.items["fiona"].global_position
				_tap(game.camera_rig.camera.unproject_position(at+Vector3.UP*0.1))
				if ui._choice != ui._choices.get_child_count()-1:
					_fail("couldn't pick up keys")
					return
			else:
				_key(KEY_1 + ui._choices.get_child_count()-1)
		elif ui.is_showing():
			_key(KEY_ENTER)
		elif Clock.is_running() and not game.player.is_moving():
			await get_tree().process_frame
			if game.mode == Mode.FREE and not game.routine.is_busy() and Clock.is_running() and not game.player.is_moving():
				return
	_fail("stalled")


func _click(button: Button) -> void:
	_tap(button.get_global_transform_with_canvas()*(button.size*0.5))


func _tap(at: Vector2) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = event.position
		get_viewport().push_input(event,true)


func _key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		get_viewport().push_input(event)


func _fail(reason: String) -> void:
	if not failed:
		print("FAIL ",reason," ",Clock.describe()," mode ",game.mode," position ",game.player.position,
			" goal ", game.player.agent.target_position," next ",game.player.agent.get_next_path_position())
	failed = true
	get_tree().quit(1)
