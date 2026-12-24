extends Node
## Kiln Road's shops, played: walk in, buy, give, feed the cat, take the bus,
## save and load. Every usable thing has to be reachable from the hero's door,
## and the passers-by have to get where they're going.
const Level = preload("res://scenes/kilnside.tscn")
const Goods = preload("res://scripts/kilnside/goods.gd")
const Save = preload("res://scripts/kilnside/save.gd")
const Plan = preload("res://scripts/kilnside/plan.gd")

var failed := false


func _ready() -> void:
	var game := Level.instantiate()
	game.save.path = "user://kiln-road-test.cfg"
	add_child(game)
	while game.mode != game.Mode.TITLE:
		await get_tree().process_frame
	game._transition(game.Mode.FREE)
	Clock.set_time(0, 17 * 60 + 35)
	await get_tree().physics_frame
	var street = game.amenities
	var hero: Player = game.player
	var map: RID = game.get_world_3d().navigation_map

	var home := Plan.point("home")
	for t: Usable in street.things:
		var path := NavigationServer3D.map_get_path(map, home, t.stand, true)
		_check(not path.is_empty() and path[-1].distance_to(t.stand) < 0.5, "%s can be reached" % t.title)
		_check(t.stand.distance_to(t.global_position) < t.reach + t.half_width, "%s can be used from there" % t.title)

	# In at Hana's door and up to the till.
	game._place_hero(Vector3(-3, 0, 6))
	var till: Usable = street.things.filter(func(t: Usable) -> bool: return t.title == "Hana's till")[0]
	street.approach(till, true)
	for i in 400:
		await get_tree().physics_frame
		if street.view.is_open():
			break
	_check(street.view.is_open(), "the till opens the shop (hero at %s)" % hero.position)
	_check(not Clock.is_running(), "the clock waits while the hero shops")
	street._buy(&"tea")
	street._buy(&"milk")
	_check(street.bag.items == ([&"tea", &"milk"] as Array[StringName]), "tea and milk are in the bag")
	_check(street.bag.pence == Bag.START - Goods.ITEMS[&"tea"].price - Goods.ITEMS[&"milk"].price, "and paid for")
	street.view.close()
	_check(Clock.is_running(), "the clock goes on")

	# The same with the mouse and the keyboard.
	game._place_hero(Vector3(-3.6, 0, 13.5))
	game.camera_rig.snap_to_target()
	await get_tree().process_frame
	var box: Usable = street.things.filter(func(t: Usable) -> bool: return t.title == "Phone box")[0]
	game._click(game.camera_rig.camera.unproject_position(box.global_position + Vector3.UP * 1.3), false)
	for i in 200:
		await get_tree().physics_frame
		if street.view.is_open():
			break
	_check(street.view.is_open(), "clicking the phone box walks up and uses it")
	await _press(KEY_ESCAPE)
	_check(not street.view.is_open() and game.mode == game.Mode.FREE, "Esc puts the phone down")
	await _press(KEY_ENTER)
	_check(street.view.is_open(), "Enter picks it up again")
	await _press(KEY_ESCAPE)
	await _press(KEY_B)
	_check(street.view.is_open(), "B opens the bag")
	await _press(KEY_2)
	_check(street.view.chosen() == &"milk", "2 looks at the second thing")
	await _press(KEY_B)
	_check(not street.view.is_open() and Clock.is_running(), "B shuts it")

	# A shut shop says so and doesn't open.
	var news: Usable = street.things.filter(func(t: Usable) -> bool: return t.title == Goods.SHOPS[&"news"].title)[0]
	street.use(news)
	_check(not street.view.is_open(), "the newsagent is shut in the evening")

	var winston: Node3D = game.town.spots["winston"].resident
	_check(not street.give(0, winston), "a stranger won't take a present")
	Stories.book.state_of(&"winston")._played_day = 0
	_check(street.give(0, winston), "Winston takes the tea once they've met")
	_check(street.liked.get(&"winston") == &"tea", "and it goes in the notes")
	_check(street.give(0, street.cat), "the cat takes the milk")
	_check(street.cat.meals == 1 and street.bag.items.is_empty(), "one meal, and an empty bag")

	# The 14 to Civic Street.
	var before: int = Clock.minute
	var money: int = street.bag.pence
	await street._ride(1)
	_check(hero.global_position.distance_to(street.STOPS[1][1]) < 1.0, "the bus gets to Civic Street")
	_check(street.bag.pence == money - street.FARE and Clock.minute >= before + 10, "for a fare and ten minutes")

	street.bag.add(&"flowers")
	game.checkpoint()
	var file: ConfigFile = game.save.read()
	var town: Dictionary = game.save.town(file)
	street.restore({})
	_check(street.bag.items.is_empty() and street.cat.meals == 0, "a new game starts afresh")
	street.restore(town)
	_check(street.bag.items == ([&"flowers"] as Array[StringName]) and street.cat.meals == 1 \
			and street.liked.has(&"winston"), "the bag, the cat and the notes come back")

	# Four minutes of the crowd, faster than it happens.
	var trips := 0
	var was := {}
	for step in 2400:
		street.crowd.update(0.1, true)
		for w: Dictionary in street.crowd._walkers:
			var there: bool = w.step >= w.path.size() and not w.path.is_empty()
			if there and not was.get(w.body, true):
				trips += 1
			was[w.body] = there
	var lost: int = street.crowd._walkers.filter(func(w: Dictionary) -> bool:
		return absf(w.body.global_position.y) > 0.6 or w.goal.is_empty()).size()
	_check(trips > 24, "passers-by arrive (%d trips)" % trips)
	_check(lost == 0, "nobody is lost (%d)" % lost)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save.path))
	if not failed:
		print("PASS Kiln Road: shops, gifts, cat, bus, save and %d trips" % trips)
	get_tree().quit(1 if failed else 0)


func _press(code: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		await get_tree().process_frame
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		print("FAIL ", what)
