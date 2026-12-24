extends Node3D
## Everything on Kiln Road the hero can use: Hana's shop, the counters, the
## vending machine, the phone box, the bus, and the cat
## (docs/design.md#the-bag-and-money). Works out what using a thing does;
## BagUI shows the lists and reports what was picked.
const Goods = preload("res://scripts/kilnside/goods.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Notebook = preload("res://scripts/kilnside/notebook.gd")
const Plan = preload("res://scripts/kilnside/plan.gd")
const View = preload("res://scripts/ui/bag_ui.gd")

const FARE := 150
const CALL := 40
const TRIM := 600
const HALF := 210
const WASH := 300
## Shops with a counter outside: what they sell and who stands behind it.
const COUNTERS := {
	"News": [&"news", "older_heavy"], "Charity": [&"charity", "older"], "Pharmacy": [&"pharmacy", "thin"],
	"Greengrocer": [&"greengrocer", "broad"], "The Fryer": [&"fryer", "heavy"],
}
const STOPS := [
	["Kilnside Halt", Vector3(34, 0, -42)], ["Civic Street", Vector3(35.6, 0, 11.4)],
	["Basin Walk", Vector3(-31, 0, 50)], ["Pottery Row", Vector3(-19, 0, -30)],
]
const BUS_STOP := Vector3(-13.4, 0, 3.0)
const PHONE := Vector3(-3.6, 0, 11.2)
const VENDING := Vector3(-15.6, 0, 0.05)
## What the Echo prints once someone has given something back.
const NEWS := {
	&"edna": "Long table on Clay Street, Sundays. Bring a chair.", &"dev": "The lamps on Pottery Row are lit again.",
	&"kez": "Paintings under the arches. Nobody has owned up.", &"leon": "Every street sign in town is hand-lettered.",
	&"winston": "Laundrette named a warm space. Kettle's on.", &"fiona": "Lyle's is open. Pay what you can till noon.",
	&"gary": "The Saturday market is back.", &"nadia": "Free lifts to the health centre. Ask at the hatch.",
	&"iris": "Music in Kiln Square on Fridays.", &"pete": "Someone has planted up the square.",
	&"ruth": "Library open late on Thursdays.", &"malcolm": "Forms and CVs, free, at the Kilnside Office.",
	&"priya": "The school yard is open after five.", &"hamid": "A greenhouse at St Saggar's.",
	&"callum": "Lights on the lock. Mind the ropes.", &"sofia": "Basin Café opens Sundays.",
}

var bag := Bag.new()
var view := View.new()
var bus := preload("res://scripts/kilnside/bus.gd").new()
var cat := preload("res://scripts/kilnside/cat.gd").new()
var crowd := preload("res://scripts/kilnside/crowd.gd").new()
var things: Array[Usable] = []
## Resident id -> the thing they liked, for Street Notes.
var liked := {}
var _gift_days := {}
var _keepers: Array[Dictionary] = []
var _game: Node
var _hero: Player
var _talk: TalkUI
var _stalls := Node3D.new()
var _goal: Usable
var _shop := &""
var _stuck := &""  # Paid for, and hanging in the vending machine.
var _calls: Array[StoryState] = []
var _listing := &""
var _bubbles := {}
var _rng := RandomNumberGenerator.new()


## Builds what stands on the street. Call before the navmesh is baked.
func setup(game: Node) -> void:
	_game = game
	_hero = game.player
	_talk = game.get_node("TalkUI")
	_rng.randomize()
	add_child(_stalls)
	_counters()
	_street()
	_rooms()
	add_child(bus)
	bus.setup([_hero])
	add_child(cat)
	cat.setup(_hero)
	add_child(crowd)
	crowd.setup(game.town, _hero)
	bus.watch = crowd.bodies()
	bus.watch.append(_hero)
	view.setup(bag, game.guide)
	game.guide.toolbar.add_child(view)
	view.buy.connect(_buy)
	view.use.connect(_use_item)
	view.give.connect(func(slot: int) -> void: give(slot, receiver()))
	view.drop.connect(func(slot: int) -> void: bag.take(slot))
	view.picked.connect(_picked)
	view.closed.connect(func() -> void:
		_shop = &""
		Clock.release(&"shop"))
	_hero.destination_reached.connect(_arrived)
	_hero.reached_person.connect(_reached)


# --- what stands on the street --------------------------------------------------------

func _thing(at: Vector3, stand: Vector3, title: String, prompt: String, action: Callable) -> Usable:
	var t := Usable.new()
	t.title = title
	t.prompt = prompt
	t.stand = stand
	t.action = action
	add_child(t)
	t.global_position = at
	things.append(t)
	return t


func _keeper(body: String, at: Vector3, turn: float, open: Callable) -> CharacterModel:
	var who := load("res://scenes/characters/%s.tscn" % body).instantiate() as CharacterModel
	_stalls.add_child(who)
	who.global_position = at
	who.rotation.y = turn
	_keepers.append({body = who, open = open, turn = turn})
	return who


func is_open(title: String) -> bool:
	if title == "Barber" and Clock.weekday() == 6:
		return false
	var hours: Vector2i = _game.town.shops[title][1]
	var hour := floori(Clock.minute / 60.0)
	return hour >= hours.x and hour < hours.y


func _shut_line(title: String) -> String:
	return "Shut Sundays." if title == "Barber" and Clock.weekday() == 6 else "Shut. Open from %d." % _game.town.shops[title][1].x


func _counters() -> void:
	for title: String in COUNTERS:
		var shop: Building = _game.town.shops[title][0]
		var stock: StringName = COUNTERS[title][0]
		var door := shop.shop_door()
		var out := shop.global_basis.z
		var turn := shop.global_rotation.y
		var open := is_open.bind(title)
		var stall := Node3D.new()
		_stalls.add_child(stall)
		stall.global_position = door + out * 0.5
		stall.rotation.y = turn
		var counter := Fitting.new()
		counter.kind = RoomKit.Kind.COUNTER
		stall.add_child(counter)
		var goods := Node3D.new()
		stall.add_child(goods)
		_lay_out(goods, stock)
		var keeper := _keeper(COUNTERS[title][1], door + out * 0.12, turn, open)
		_keepers[-1].goods = goods
		var t := _thing(door + out * 0.8, door + out * 1.75, Goods.SHOPS[stock].title, "Buy something", _open_shop.bind(stock, keeper))
		t.open = open
		t.shut_title = title
		t.half_width = 0.9
	var barber: Building = _game.town.shops["Barber"][0]
	var chair := barber.shop_door()
	var facing := barber.global_basis.z
	var cutter := _keeper("tall", chair + facing * 0.12, barber.global_rotation.y, is_open.bind("Barber"))
	var trim := _thing(chair, chair + facing * 1.4, "Barber", "Have a trim  " + Bag.money(TRIM), _trim.bind(cutter))
	trim.open = is_open.bind("Barber")
	trim.shut_title = "Barber"
	for title: String in ["Navigation", "Lucky Star"]:
		var pub: Building = _game.town.shops[title][0]
		var at := pub.shop_door()
		var half := title == "Navigation"
		var t := _thing(at, at + pub.global_basis.z * 1.1, "The Navigation" if half else title,
				"Have a half  " + Bag.money(HALF) if half else "Look in", _half if half else _look_in)
		t.open = is_open.bind(title)
		t.shut_title = title


# Small stacks of what's for sale, in each thing's own colours.
func _lay_out(parent: Node3D, stock: StringName) -> void:
	var goods: Array = Goods.SHOPS[stock].goods
	for i in goods.size():
		var paint: Array = Icons.ITEMS[goods[i]]
		var x := -0.62 + i * 1.24 / maxf(1, goods.size() - 1)
		for j in 3:
			var at := Vector3(x + (j - 1) * 0.07, 1.03 + (0.1 if j == 1 else 0.0), 0.28 + 0.09 * (j % 2))
			_game.town.art.box(parent, at, Vector3(0.12, 0.11, 0.15), paint[1])
			_game.town.art.box(parent, at + Vector3(0, 0, 0.077), Vector3(0.12, 0.04, 0.012), paint[2])


func _street() -> void:
	var stop := Prop.new()
	stop.kind = PropKit.Kind.SHELTER
	add_child(stop)
	stop.global_position = BUS_STOP
	var ride := _thing(BUS_STOP + Vector3(1.8, 0, -0.5), BUS_STOP + Vector3(1.8, 0, 0.45), "Bus stop", "Catch the 14", _bus_list)
	ride.half_width = 1.9
	ride.height = 2.2
	var perch := Marker3D.new()
	stop.add_child(perch)
	perch.position = Vector3(1.8, 0, -0.62)
	perch.add_to_group(&"seats")
	var box := Prop.new()
	box.kind = PropKit.Kind.PHONE_BOX
	add_child(box)
	box.global_position = PHONE
	var ring := _thing(PHONE, PHONE + Vector3(0, 0, 0.95), "Phone box", "Ring someone  " + Bag.money(CALL), _phone_list)
	ring.height = 2.4
	var machine := Fitting.new()
	machine.kind = RoomKit.Kind.VENDING
	machine.label = "DRINKS"
	add_child(machine)
	machine.global_position = VENDING
	_thing(VENDING + Vector3(0, 0, 0.3), VENDING + Vector3(0, 0, 1.3), "Vending machine", "Buy something", _open_shop.bind(&"vending", null)).height = 1.8


func _rooms() -> void:
	var hana_shop: Room = _game.town.rooms["market"]
	var till := hana_shop.to_global(Vector3(0.95, 0, -2.3))
	var hana := _keeper("short", hana_shop.to_global(Vector3(0.4, 0, -2.3)), PI / 2, func() -> bool: return true)
	_thing(till + Vector3(0.3, 0, 0), till + Vector3(1.25, 0, 0), "Hana's till", "Buy something", _open_shop.bind(&"market", hana))
	for spec in [[Vector3(4.3, 0, -3.45), Vector3(4.3, 0, -2.55), &"shelf"], [Vector3(2.6, 0, -5.8), Vector3(2.6, 0, -4.85), &"shelf"],
			[Vector3(6.0, 0, -5.7), Vector3(6.0, 0, -4.6), &"fridge"]]:
		_thing(hana_shop.to_global(spec[0]), hana_shop.to_global(spec[1]), Goods.SHOPS[spec[2]].title,
				"Have a look", _open_shop.bind(spec[2], hana))
	var lyles: Room = _game.town.rooms["bakery"]
	var bread := _thing(lyles.to_global(Vector3(1.4, 0, -3.3)), lyles.to_global(Vector3(1.4, 0, -2.35)), "Lyle's", "Buy bread",
			_open_shop.bind(&"bakery", _game.town.spots["fiona"].resident))
	bread.set_meta(&"when", func() -> bool: return not _game.town.art.shutter_panel.visible)
	var wash: Room = _game.town.rooms["laundrette"]
	_thing(wash.to_global(Vector3(1.87, 0, -5.6)), wash.to_global(Vector3(1.87, 0, -4.75)), "Machine two",
			"Put a wash on  " + Bag.money(WASH), _wash)


# --- every frame ----------------------------------------------------------------------

func update(delta: float, playing: bool) -> void:
	_stalls.visible = playing
	for k in _keepers:
		var who: CharacterModel = k.body
		var here: bool = k.open.call()
		who.visible = here and who.global_position.distance_to(_hero.global_position) < 32
		who.set_process(who.visible)
		if k.has("goods"):
			k.goods.visible = here
	bus.update(delta, playing and Clock.is_running())
	cat.update(delta, playing)
	crowd.update(delta, playing)
	for t in things:
		if t.has_meta(&"when"):
			t.visible = t.get_meta(&"when").call()
	if not playing:
		view.close()
		return
	var who := receiver()
	view.receiver(name_of(who) if who else "")
	_tags()


func _tags() -> void:
	var tags := []
	var all := Input.is_action_pressed(&"highlight")
	var here := near()
	var under := pick(_game.get_viewport().get_mouse_position()) if not view.is_open() else null
	for t in things:
		if t.visible and not view.is_open() and (t == here or t == under or (all and t.distance(_hero.global_position) < 15)):
			tags.append([t.global_position + Vector3.UP * (t.height + 0.25),
					"Enter   " + t.prompt if t == here else t.title, t == here or t == under])
	var who := receiver()
	if who and wants(who) and not view.is_open() and not _bubbles.has(who) and tags.is_empty():
		tags.append([who.global_position + Vector3.UP * (0.75 if who == cat else 2.0), "B   Give something", true])
	view.tags(tags, _talk.passing_rects())


# --- finding and using things ---------------------------------------------------------

## The thing the hero is close enough to use.
func near() -> Usable:
	var best: Usable = null
	for t in things:
		if t.visible and t.distance(_hero.global_position) < t.reach \
				and (best == null or t.distance(_hero.global_position) < best.distance(_hero.global_position)):
			best = t
	return best


## The thing under a point on the screen.
func pick(at: Vector2) -> Usable:
	var cam: Camera3D = _game.camera_rig.camera
	var pixels := get_viewport().get_visible_rect().size.y / cam.size
	var best: Usable = null
	var best_d := INF
	for t in things:
		if not t.visible or t.global_position.distance_to(_hero.global_position) > 40:
			continue
		var foot := cam.unproject_position(t.global_position + Vector3.UP * 0.2)
		var top := cam.unproject_position(t.global_position + Vector3.UP * t.height)
		var d := at.distance_to(Geometry2D.get_closest_point_to_segment(at, foot, top)) / (t.half_width * pixels)
		if d < 1.0 and d < best_d:
			best = t
			best_d = d
	return best


## The passer-by or cat under a point on the screen.
func pick_body(at: Vector2) -> Node3D:
	var cam: Camera3D = _game.camera_rig.camera
	var pixels := get_viewport().get_visible_rect().size.y / cam.size
	for who: Node3D in crowd.bodies() + [cat]:
		if not who.is_visible_in_tree():
			continue
		var top := 0.4 if who == cat else 1.7
		var line := Geometry2D.get_closest_point_to_segment(at, cam.unproject_position(who.global_position),
				cam.unproject_position(who.global_position + Vector3.UP * top))
		if at.distance_to(line) < maxf(16, 0.35 * pixels):
			return who
	return null


func approach(thing: Usable, hurry := false) -> void:
	_goal = thing
	if thing.distance(_hero.global_position) < thing.reach:
		_hero.stop()
		_arrived()
		return
	_hero.move_to(thing.stand, hurry)
	_hero.planned_stop = thing.stand


func forget() -> void:
	_goal = null


func _arrived() -> void:
	var thing := _goal
	_goal = null
	if thing and thing.distance(_hero.global_position) < thing.reach + 0.5:
		use(thing)


func _reached(who: Node3D) -> void:
	if who == cat:
		_stroke()
	elif crowd.has(who):
		say(who, crowd.greet(who))


func use(thing: Usable) -> void:
	_hero.stop()
	_hero.face(thing.global_position)
	if thing.open.call():
		thing.action.call()
	else:
		say(_hero, _shut_line(thing.shut_title))


## A line over someone's head that goes by itself.
func say(who: Node3D, words: String, seconds := 2.8) -> void:
	if words.is_empty():
		return
	_talk.overhear(who, words)
	var token := Time.get_ticks_usec()
	_bubbles[who] = token
	await get_tree().create_timer(seconds).timeout
	if _bubbles.get(who) == token:
		_bubbles.erase(who)
		_talk.overhear(who, "")


func _hold() -> void:
	_hero.stop()
	Clock.hold(&"shop")


# There's time for it before the train, and before the night runs out.
func _time_for(minutes: int) -> bool:
	if not Clock.is_weekend() and Clock.minute < GameTime.TRAIN_OUT and Clock.minute + minutes >= GameTime.TRAIN_OUT:
		say(_hero, "No time. The 8:20.")
		return false
	if Clock.minute + minutes >= GameTime.LATEST:
		say(_hero, "Too late for that. Home.")
		return false
	return true


func _charge(pence: int) -> bool:
	if bag.pay(pence):
		_game.audio.effect("coins")
		return true
	say(_hero, "I haven't got %s." % Bag.money(pence))
	return false


# --- shops ----------------------------------------------------------------------------

func _open_shop(stock: StringName, keeper: Node3D) -> void:
	_shop = stock
	_hold()
	var shop: Dictionary = Goods.SHOPS[stock].duplicate()
	if stock == &"vending" and _stuck != &"":
		shop.hello = "The %s is still hanging there." % Goods.title(_stuck).to_lower()
	view.open_shop(shop)
	if keeper is CharacterModel and keeper.visible:
		keeper.gesture(&"Yes")


func _buy(item: StringName) -> void:
	if _shop == &"":
		return
	if _shop == &"vending" and _stuck != &"":
		_thump()
		return
	if not bag.has_room():
		view.answer("My bag's full.")
		return
	var price: int = Goods.ITEMS[item].price
	if not bag.can_pay(price):
		view.answer("I haven't got %s." % Bag.money(price))
		return
	_game.audio.effect("coins")
	act(&"Interact")
	if _shop == &"vending" and _rng.randf() < 0.25:
		bag.pay(price)
		_stuck = item
		view.answer("It stops halfway. Buy again to hit it.")
		return
	bag.buy(item, price)
	view.answer("%s, %s." % [Goods.title(item), Bag.money(price)] if _shop == &"vending" else _thanks())


func _thump() -> void:
	act(&"Interact")
	_game.audio.effect("thump")
	bag.add(_stuck)
	_stuck = &""
	view.answer("Clunk. There it is.")


func _thanks() -> String:
	return ["Ta.", "Mind how you go.", "There's your change.", "Good choice.", "Anything else?"][_rng.randi() % 5]


# --- the rest of the street -----------------------------------------------------------

func _trim(barber: Node3D) -> void:
	if _time_for(20) and _charge(TRIM):
		await _game.routine.trip("Not too much off.", _hero.global_position, 20)
		say(barber, rumour(1), 5.0)


func _half() -> void:
	if _time_for(20) and _charge(HALF):
		await _game.routine.trip("A half, by the window.", _hero.global_position, 20)
		say(_hero, rumour(2), 5.0)


func _wash() -> void:
	if _time_for(30) and _charge(WASH):
		await _game.routine.trip("Thirty minutes. Round and round.", _hero.global_position, 30)
		say(_hero, "Everything's warm.")


func _look_in() -> void:
	say(_hero, ["Four screens. Nobody's watching any of them.", "The odds are on the window. None of them are good."][Clock.day % 2])


## Someone the hero hasn't met, by the sound they make and when.
func rumours() -> Array[String]:
	var lines: Array[String] = []
	for s in Stories.book.all():
		if s.last_visit() >= 0 or s.is_done():
			continue
		var visit := Notebook.next_visit(s)
		if visit:
			var day := "" if visit.day == Clock.day else GameTime.weekday_name(visit.day) + ", "
			var when := "now" if visit.at == Clock.minute and visit.day == Clock.day else "%sfrom %s" % [day, GameTime.format(visit.at)]
			lines.append("%s. %s, %s." % [s.story.cue.caption, Notebook.address(visit.place), when])
	return lines


func rumour(turn: int) -> String:
	var all := rumours()
	return "Quiet lately. Good quiet." if all.is_empty() else all[posmod(Clock.day * 3 + turn, all.size())]


func _read_paper() -> void:
	var lines: Array[String] = []
	for s in Stories.book.all():
		if s.is_done() and NEWS.has(s.story.id) and lines.size() < 2:
			lines.append(NEWS[s.story.id])
	var heard := rumours()
	for i in mini(4 - lines.size(), heard.size()):
		lines.append(heard[posmod(Clock.day * 3 + i, heard.size())])
	if lines.is_empty():
		lines.append("Nothing to report. The editor calls this progress.")
	_hold()
	view.open_page("Kilnside Echo", "%s   •   heard in town" % GameTime.weekday_name(Clock.day), lines)


func _bus_list() -> void:
	_listing = &"bus"
	_hold()
	var lines: Array[String] = []
	for s in STOPS:
		lines.append(s[0])
	view.open_list("The 14", "Every twenty minutes, it says.", lines, Bag.money(FARE) + " a ride")


func _phone_list() -> void:
	_listing = &"phone"
	_calls.clear()
	var lines: Array[String] = ["The speaking clock"]
	for s in Notebook.remembered():
		if not s.is_done() and _calls.size() < 5 and not s.story.resident.begins_with("The "):
			_calls.append(s)
			lines.append(s.story.resident)
	_hold()
	view.open_list("Phone box", "It smells of rain and pennies.", lines, Bag.money(CALL) + " a call")


func _picked(index: int) -> void:
	var kind := _listing
	view.close()
	if kind == &"bus":
		_ride(index)
	else:
		_ring(index)


func _ride(index: int) -> void:
	if not _time_for(10) or not _charge(FARE):
		return
	Clock.hold(&"bus")
	await bus.board()
	_hero.hide()
	await get_tree().create_timer(0.4).timeout
	bus.leave()
	await get_tree().create_timer(1.3).timeout
	Clock.release(&"bus")
	await _game.routine.trip("The 14, to %s." % STOPS[index][0], STOPS[index][1], 10)
	_game.camera_rig.snap_to_target()


func _ring(index: int) -> void:
	if not _charge(CALL):
		return
	_game.audio.effect("dial")
	if index == 0:
		say(_hero, "“At the third stroke it will be %s.”" % GameTime.format(Clock.minute), 3.6)
		return
	var s := _calls[index - 1]
	var visit := Notebook.next_visit(s)
	var who := name_of(_game.town.spots[s.story.id].resident)
	if visit.is_empty():
		say(_hero, "It rings out.")
	elif visit.day == Clock.day and visit.at == Clock.minute:
		say(_hero, "“%s here. I'm at %s now.”" % [who, Notebook.address(visit.place)], 4.2)
	else:
		var day := "" if visit.day == Clock.day else GameTime.weekday_name(visit.day) + ", "
		say(_hero, "“%s here. %s, %s%s.”" % [who, Notebook.address(visit.place), day, GameTime.format(visit.at)], 4.2)


# --- the bag --------------------------------------------------------------------------

## Plays a clip on the hero once, then lets them stand.
func act(clip: StringName, seconds := 1.4) -> void:
	_hero.play_act(clip)
	await get_tree().create_timer(seconds).timeout
	if _hero._act == clip:
		_hero.stand()


func _use_item(slot: int) -> void:
	var item := bag.items[slot]
	var verb: String = Goods.verb(item)
	if verb.is_empty():
		return
	view.close()
	if item == &"paper":
		_read_paper()
		return
	if verb != "Read":
		bag.take(slot)
		_game.audio.effect("crunch")
	act(&"Consume" if verb != "Read" else &"Idle_FoldArms", 2.4)
	say(_hero, Goods.ITEMS[item].line)


## Who is close enough to be handed something. The cat comes first for its
## own food, and last for anything else.
func receiver() -> Node3D:
	var item := view.chosen()
	if cat.is_visible_in_tree() and _reach(cat) and (item in Goods.CAT_FOOD or (item == &"" and wants(cat))):
		return cat
	var best: Node3D = null
	for who: Node3D in get_tree().get_nodes_in_group(&"residents") + crowd.bodies():
		if who.is_visible_in_tree() and _reach(who) and (best == null or _away(who) < _away(best)):
			best = who
	return best if best or not (cat.is_visible_in_tree() and _reach(cat)) else cat


func _away(who: Node3D) -> float:
	return who.global_position.distance_to(_hero.global_position)


func _reach(who: Node3D) -> bool:
	return _away(who) < 2.7


## Something in the bag is for them: worth a word over their head.
func wants(who: Node3D) -> bool:
	if who == cat:
		return bag.items.any(func(i: StringName) -> bool: return i in Goods.CAT_FOOD)
	if who.story_id == &"" or Stories.book.state_of(who.story_id).last_visit() < 0 or _gift_days.get(who.story_id, -1) == Clock.day:
		return false
	return bag.items.any(func(i: StringName) -> bool: return i in Goods.TREATS or i == Goods.LIKES[who.story_id][0])


func name_of(who: Node3D) -> String:
	if who == cat:
		return "the cat"
	var s := Stories.book.state_of(who.story_id) if who is CharacterModel and who.story_id != &"" else null
	if s == null or s.last_visit() < 0 or s.story.resident.begins_with("The "):
		return "them"
	return s.story.resident.get_slice(" ", 0)


## Hands over what's in a slot, if they'll have it. True if it changed hands.
func give(slot: int, who: Node3D) -> bool:
	if who == null or slot < 0 or slot >= bag.items.size():
		return false
	var item := bag.items[slot]
	view.close()
	_hero.stop()
	_hero.face(who.global_position)
	if who == cat:
		if item not in Goods.CAT_FOOD:
			say(_hero, "It sniffs, and looks away.")
			return false
		bag.take(slot)
		act(&"Fixing", 2.6)
		say(_hero, cat.feed(Clock.day), 3.4)
		return true
	var answer: Dictionary
	var id: StringName = who.story_id
	if id == &"":
		answer = {taken = item in Goods.TREATS, liked = false}
		answer.says = crowd.thanks() if answer.taken else "No, you're all right. Ta, though."
		crowd.stop(who)
	else:
		answer = Goods.offer(id, item, Stories.book.state_of(id).last_visit() >= 0, _gift_days.get(id, -1) == Clock.day)
	say(who, answer.says, 3.4)
	if not answer.taken:
		return false
	bag.take(slot)
	act(&"Interact")
	who.gesture(&"Interact" if id == &"" else &"Yes")
	_pass_across(item, who)
	if id != &"":
		_gift_days[id] = Clock.day
		if answer.liked:
			liked[id] = item
			_game.audio.effect("warm")
	return true


# The thing itself crosses from hand to hand.
func _pass_across(item: StringName, who: Node3D) -> void:
	var paint: Array = Icons.ITEMS[item]
	var thing := Node3D.new()
	add_child(thing)
	_game.town.art.box(thing, Vector3.ZERO, Vector3(0.16, 0.18, 0.12), paint[1])
	_game.town.art.box(thing, Vector3(0, 0, 0.062), Vector3(0.16, 0.07, 0.01), paint[2])
	Lighting.moving(thing)
	var between := (who.global_position - _hero.global_position).normalized()
	thing.global_position = _hero.global_position + between * 0.35 + Vector3.UP * 1.05
	var t := thing.create_tween()
	t.tween_interval(0.35)
	t.tween_property(thing, "global_position", who.global_position - between * 0.3 + Vector3.UP * 1.05, 0.5)
	t.tween_interval(0.3)
	t.tween_callback(thing.queue_free)


func _stroke() -> void:
	_hero.face(cat.global_position)
	if cat.meals == 0:
		cat.shy()
		say(_hero, "Not yet. Maybe if I brought something.")
		return
	cat.stay(4.0)
	act(&"Fixing", 3.2)
	_game.audio.effect("purr")
	say(_hero, "It leans in." if cat.meals < 3 else "It was waiting for me.")


# --- the day --------------------------------------------------------------------------

func pay_day() -> void:
	bag.earn(Bag.WAGE)
	_game.guide.flash("Paid   %s, after rent and bills" % Bag.money(Bag.WAGE))


func snapshot() -> Dictionary:
	return {bag = bag.snapshot(), liked = liked.duplicate(), days = _gift_days.duplicate(), cat = cat.snapshot(), stuck = _stuck}


func restore(saved: Dictionary) -> void:
	bag.restore(saved.get("bag", {}), Goods.ITEMS)
	liked = saved.get("liked", {}).duplicate()
	_gift_days = saved.get("days", {}).duplicate()
	_stuck = saved.get("stuck", &"")
	cat.restore(saved.get("cat", {}))
