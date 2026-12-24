extends Node3D
## People with somewhere to go: out of a front door, along the pavement, into
## a shop, home again. More of them at the ends of the working day. They step
## round each other, and stop if they're spoken to.
const Plan = preload("res://scripts/kilnside/plan.gd")
const COUNT := 24
const BODIES := ["broad", "older", "teen", "heavy", "tall", "child", "older_heavy", "thin", "short"]
## How much of the crowd is out, by the hour of the game day.
const BUSY := [[6, 0.35], [7, 0.9], [9, 0.7], [16, 1.0], [19, 0.6], [22, 0.3], [24, 0.12]]
const SEEN := 26.0
const COLD := ["Can't stop.", "Sorry, do I know you?", "Mind yourself.", "Not today, love.", "I'm late as it is."]
const MILD := ["All right?", "Turned cold again.", "The bus is late. It's always late.", "That cat's been in Hana's again.", "Try The Fryer on a Friday."]
const WARM := ["There you are!", "Good to see you out.", "Kettle's on at the laundrette, did you hear?", "Come round some time.", "The long way round today? Me too."]
const THANKS := ["For me? Cheers.", "That's made my day.", "You're kind.", "Oh. Thank you.", "Nobody's done that in a while."]

var _walkers: Array[Dictionary] = []
var _places: Array[Dictionary] = []
var _hero: Player
var _town: Node3D
var _rng := RandomNumberGenerator.new()


func setup(town: Node3D, hero: Player) -> void:
	_town = town
	_hero = hero
	_rng.seed = 1408
	for title: String in town.shops:
		var shop: Building = town.shops[title][0]
		_places.append({at = shop.shop_door() + shop.global_basis.z * 2.1, door = shop.shop_door() + shop.global_basis.z * 0.9, shop = title})
	for z in [-35, -16]:
		for x in [-62, -51, -40, -30, -12, -2, 8]:
			var door := Vector3(x + 1.5, 0, z + 1.4)
			_places.append({at = door + Vector3(0, 0, 1.4), door = door, shop = ""})
	for p in [Vector3(20, 0, 26), Vector3(-30, 0, 47), Vector3(34, 0, -41), Vector3(-14, 0, 58)]:
		_places.append({at = p, door = p, shop = "-"})
	for i in COUNT:
		var who := load("res://scenes/characters/%s.tscn" % BODIES[i % BODIES.size()]).instantiate() as CharacterModel
		add_child(who)
		who.scale = Vector3.ONE * _rng.randf_range(0.95, 1.04)
		_walkers.append({body = who, path = PackedVector3Array(), step = 0, wait = _rng.randf_range(0, 12),
				inside = true, goal = {}, pace = _rng.randf_range(0.95, 1.35), local = i % 5 < 3, rank = i / float(COUNT), talk = 0.0})
		who.hide()


func bodies() -> Array:
	return _walkers.map(func(w: Dictionary) -> Node3D: return w.body)


func has(who: Node3D) -> bool:
	return _walkers.any(func(w: Dictionary) -> bool: return w.body == who)


static func busy(minute: int) -> float:
	var share := 0.0
	for row: Array in BUSY:
		if minute >= row[0] * 60:
			share = row[1]
	return share


func update(delta: float, playing: bool) -> void:
	visible = playing
	if not playing:
		return
	var share := busy(Clock.minute)
	for w in _walkers:
		_walk(w, delta, w.rank < share)


func _walk(w: Dictionary, delta: float, out: bool) -> void:
	var who: CharacterModel = w.body
	if w.talk > 0.0:
		w.talk -= delta
		if w.talk <= 0.0 and not who.is_gesturing():
			who.idle()
		return
	if w.step >= w.path.size():
		w.wait -= delta
		if w.wait > 0.0:
			return
		if not out and w.inside:
			w.wait = 5.0
			return
		_send(w)
		return
	var to: Vector3 = w.path[w.step] - who.global_position
	to.y = 0
	if to.length() < 0.25:
		w.step += 1
		if w.step >= w.path.size():
			_arrive(w)
		return
	var dir := to.normalized()
	var near := who.global_position.distance_to(_hero.global_position) < SEEN
	if near:
		dir = _step_round(w, dir)
	who.global_position += dir * minf(to.length(), w.pace * delta)
	who.rotation.y = lerp_angle(who.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-8.0 * delta))
	who.visible = near
	who.set_process(near)
	if near:
		who.move(w.pace)


# Someone in front: pass them on the side there's already room on.
func _step_round(w: Dictionary, dir: Vector3) -> Vector3:
	var me: Vector3 = w.body.global_position
	var side := Vector3(-dir.z, 0, dir.x)
	var push := Vector3.ZERO
	var others: Array = [_hero]
	for o in _walkers:
		if o != w and not o.inside:
			others.append(o.body)
	for spot: SituationSpot in _town.spots.values():
		if spot.resident.visible:
			others.append(spot.resident)
	for o: Node3D in others:
		var gap := o.global_position - me
		gap.y = 0
		if gap.length() < 1.5 and gap.dot(dir) > 0.1:
			var lean := side.dot(gap)
			push -= side * (1.0 if lean >= 0.0 else -1.0) * (1.5 - gap.length())
	return (dir + push * 1.1).normalized() if push != Vector3.ZERO else dir


func _send(w: Dictionary) -> void:
	var who: CharacterModel = w.body
	if w.goal.is_empty():
		w.goal = _choose(w)
		who.global_position = w.goal.at
	var next := _choose(w)
	for i in 6:
		if next != w.goal:
			break
		next = _choose(w)
	var from: Vector3 = w.goal.door if w.inside else who.global_position
	# Nobody appears in front of the hero out of thin air: they use a door.
	w.path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, from, next.at, true)
	w.step = 0
	w.goal = next
	if w.path.is_empty():
		w.wait = 3.0
		return
	if w.inside:
		who.global_position = from
		who.show()
	w.inside = false


# Three in five keep to Kiln Road, where the shops are.
func _choose(w: Dictionary) -> Dictionary:
	var pool := _places.filter(func(p: Dictionary) -> bool: return not w.local or absf(p.at.z - 7.0) < 11.0)
	return pool[_rng.randi() % pool.size()]


func _arrive(w: Dictionary) -> void:
	var who: CharacterModel = w.body
	var goal: Dictionary = w.goal
	var opens: bool = goal.shop == "" or (goal.shop != "-" and _town.shops[goal.shop][0].shop_open)
	w.inside = opens
	if opens:
		w.wait = _rng.randf_range(5, 20)
		who.hide()
		who.set_process(false)
		return
	# Shut, or just a place to stand a while.
	w.wait = _rng.randf_range(3, 7)
	var to: Vector3 = goal.door - goal.at
	if to.length() > 0.1:
		who.rotation.y = atan2(to.x, to.z)
	who.idle()


## Stops them where they are for a moment, facing the hero.
func stop(who: Node3D, seconds := 3.2) -> void:
	for w in _walkers:
		if w.body == who:
			w.talk = seconds
			var to := _hero.global_position - who.global_position
			who.rotation.y = atan2(to.x, to.z)
			(who as CharacterModel).idle("Idle_Talking")


func greet(who: Node3D) -> String:
	stop(who)
	var warmth := Stories.book.area_warmth(Plan.AREAS[Plan.district(who.global_position)])
	var lines: Array = WARM if warmth >= 0.6 else (MILD if warmth >= 0.3 else COLD)
	return lines[_rng.randi() % lines.size()]


func thanks() -> String:
	return THANKS[_rng.randi() % THANKS.size()]
