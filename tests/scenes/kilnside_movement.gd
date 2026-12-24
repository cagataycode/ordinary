extends Node
## Exercise physical travel across the shop threshold from both directions.
## A complete NavigationServer path alone didn't catch a snag on the sill.
const Level = preload("res://scenes/kilnside.tscn")
const Plan = preload("res://scripts/kilnside/plan.gd")


func _ready() -> void:
	var game := Level.instantiate()
	game.save.path = "user://kilnside-walking-test.cfg"
	add_child(game)
	while game.mode != game.Mode.TITLE:
		await get_tree().process_frame
	game._transition(game.Mode.FREE)
	Clock.set_time(0,GameTime.TRAIN_BACK)
	var hero: Player = game.player
	game._place_hero(Vector3(0,0,7))
	var start := hero.position
	_press_d(true)
	for i in 12:
		await get_tree().physics_frame
	_press_d(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if (hero.position-start).dot(game.camera_rig.camera.global_basis.x) < 0.3 or hero.is_moving():
		print("FAIL steering ",start," ",hero.position)
		get_tree().quit(1)
		return
	for p in [Vector3(10,0,2),Vector3(-6,0,3),Vector3(8,0,10),Vector3(2,0,3)]:
		game._place_hero(p)
		game.visit("laundrette")
		for tick in 240:
			await get_tree().physics_frame
			if not hero.is_moving():
				break
		if hero.is_moving() or not game.town.rooms["laundrette"].contains(hero.position) or hero.position.distance_to(Plan.point("laundrette")) > 1.35:
			print("FAIL laundrette approach ",p," stuck at ",hero.position)
			get_tree().quit(1)
			return
	print("PASS Kilnside steering and four shop entrances")
	get_tree().quit()


func _press_d(down: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_D
	key.keycode = KEY_D
	key.pressed = down
	Input.parse_input_event(key)
