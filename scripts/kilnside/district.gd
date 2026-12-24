extends Node3D
## The connected outdoor level. The original street block supplies its
## hand-fitted laundry, neighbours, and props. Only one navmesh is needed.
const Plan = preload("res://scripts/kilnside/plan.gd")
const Art = preload("res://scripts/kilnside/street_art.gd")

var areas := {}
var places := {}
var shops := {}
var spots := {}
var buildings: Array[Building] = []
var rooms := {}
var art := Art.new()
var dressing := preload("res://scripts/kilnside/streetscape.gd").new()
var _hour := -1
var _bakery: Building
var _level: NavigationRegion3D


func build(level: NavigationRegion3D) -> void:
	_level = level
	level.add_child(self)
	for id in Plan.AREAS:
		var area := level.get_node("Area") as Area if id == Plan.SHOPS else Area.new()
		if not area.get_parent():
			area.name = id
			add_child(area)
		areas[id] = area
	for id in Plan.PLACES:
		var p := Place.new()
		p.id = id
		p.name = id
		p.position = Plan.point(id)
		add_child(p)
		places[id] = p

	add_child(art)
	art.build()
	add_child(dressing)
	dressing.build(art)
	_blocks()
	_bake_shop()
	_market()
	_cast()
	for a: Area in areas.values():
		for b in a.get_children():
			if b is Building:
				buildings.append(b)
	Clock.day_started.connect(refresh)
	Clock.minute_passed.connect(_hours)
	refresh(Clock.day)


func _front(area: StringName, x: float, z: float, width: float, title := "", turn := 0,
		floors := 2, hours := Vector2i(8, 19)) -> Building:
	var b := Building.new()
	b.position = Vector3(x, 0, z)
	b.rotation_degrees.y = turn
	b.width = width
	b.floors = floors
	b.variation_seed = int(x * 13 + z * 7)
	b.windows_per_floor = maxi(2, roundi(width / 2.8))
	b.houses = maxi(1, roundi(width / 5.0))
	b.chimneys = b.houses
	b.wall = "brick_dark" if b.variation_seed % 3 == 0 else "brick"
	if x >= 23:
		b.roof = Building.Roof.FLAT
		b.wall = "concrete"
		b.upper_wall = "render_grey"
		b.chimneys = 0
	else:
		b.band_courses = true
		b.lintel = "stone"
	if title != "":
		b.ground_floor = Building.GroundFloor.SHOP
		b.shop_sign = title
		b.sign_board = ["paint-oxblood", "cloth-navy", "paint-green"][posmod(b.variation_seed, 3)]
		b.awning = title in ["Basin Cafe", "Greengrocer", "News"]
		shops[title] = [b, hours]
	areas[area].add_child(b)
	return b


func _blocks() -> void:
	var h := Plan.HOMES
	var s := Plan.SHOPS
	var c := Plan.SQUARE
	var w := Plan.RIVER
	for z in [-35, -16]:
		for x in [-62, -51, -40, -30, -12, -2, 8]:
			_front(h, x, z, 10, "Kilnworkers" if x == -51 and z == -16 else "", 0, 2, Vector2i(16,23))
	_front(h, -2, -52, 10, "Ray's Repairs")
	_front(s, -62, 0, 11, "Navigation", 0, 2, Vector2i(12,23))
	_front(s, -51, 0, 7, "Charity", 0, 2, Vector2i(10,19))
	_front(s, -44, 0, 6, "Pharmacy")
	_front(s, -38, 0, 9, "Lucky Star", 0, 3, Vector2i(9,22))
	_front(s, -15, 15, 8, "News", 180, 2, Vector2i(7,17))
	_front(s, -23, 15, 6, "Barber", 180)
	_front(s, 18, 0, 10, "Greengrocer")
	_front(s, 37, -51, 14, "Kilnside Halt", 0, 1, Vector2i(6,23))
	_front(s, 28, -29, 10, "Kilnside Cars", 90, 1, Vector2i(0,24))
	_front(s, 28, -16, 10, "The Fryer", 90, 2, Vector2i(17,25))
	for z in [-42,-30,-18]:
		_front(s, 42, z, 11, "", -90, 3)
	_front(s, 41, 0, 14, "Bus station", 0, 1, Vector2i(6,24))
	shops["Mini Market"] = [_level.get_node("Area/Market"), Vector2i(0,28)]
	for row in [[14,"Library",10,17],[26,"Health centre",8,18],[36,"Job club",9,16],[46,"Police",9,17]]:
		_front(c, 42, row[0], 12 if row[0] == 14 else 10, row[1], -90, 2, Vector2i(row[2],row[3]))
	_front(c, 24, 36, 10, "Nail bar", 180, 3)
	_front(c, 14, 36, 10, "Grocery", 180, 3)
	_front(c, 4, 36, 10, "To let", 180, 3)
	_front(c, 12, 53, 14, "Riverside Home")
	_front(w, -41, 33, 17, "Kilnside Primary", 90, 1, Vector2i(7,19))
	_front(w, -41, 39, 6, "Boiler", 90, 1)
	_front(w, -25, 26, 11, "St Saggar's", -90, 2)
	_front(w, -25, 37, 7, "Hall", -90, 1)
	_front(w, -29, 53, 11, "Basin Cafe", 0, 1, Vector2i(9,16))
	for x in [-61,-49]:
		_front(w, x, 50, 11)


func _bake_shop() -> void:
	_bakery = _level.get_node("Area/ClosedShop")
	_bakery.ground_floor = Building.GroundFloor.SHOP
	_bakery.door_offset = 2.8
	_bakery.shop_sign = "Lyle's"
	_bakery.sign_board = "paint-oxblood"
	_bakery.interior = true
	_bakery.shop_open = false
	var room := Room.new()
	room.dado = "paint-oxblood"
	_bakery.add_child(room)
	rooms["bakery"] = room
	for pos in [Vector3(1,0,-6), Vector3(3,0,-6), Vector3(5,0,-6)]:
		art.fitting(room, RoomKit.Kind.SHELVES, pos)
		art.fitting(room, RoomKit.Kind.TUBE_LIGHT, pos + Vector3(0,3,2))
	for x in [1.4,5.6]:
		art.fitting(room, RoomKit.Kind.COUNTER, Vector3(x,0,-3.6))
		for n in 5:
			art.box(room, Vector3(x-0.55+n*0.26,1,-3.3), Vector3(0.21,0.15,0.4), "cloth-mustard")
	# Bake the open doorway. A removable shutter covers it until her second night.
	art.shutter(_bakery)
	rooms["laundrette"] = _level.get_node("Area/Laundrette/Room")


# Hana's shop is open all hours, so its door never needs a shutter.
func _market() -> void:
	var shop: Building = _level.get_node("Area/Market")
	shop.interior = true
	var room := Room.new()
	room.name = "Room"
	room.dado = "render-grey"
	room.floor_tiles = PackedStringArray(["render-grey", "render-grey"])
	shop.add_child(room)
	rooms["market"] = room
	for row in [
			[RoomKit.Kind.SHOP_SHELVES, 1.0, -6, 0, 0], [RoomKit.Kind.SHOP_SHELVES, 2.6, -6, 0, 1],
			[RoomKit.Kind.SHOP_SHELVES, 4.2, -6, 0, 2], [RoomKit.Kind.FRIDGE, 6.0, -6, 0, 0],
			[RoomKit.Kind.SHOP_SHELVES, 4.3, -3.75, 0, 3], [RoomKit.Kind.SHOP_SHELVES, 4.3, -3.75, 180, 4],
			[RoomKit.Kind.SHOP_SHELVES, 8, -2.6, -90, 5], [RoomKit.Kind.TILL, 0.95, -2.3, 90, 0],
			[RoomKit.Kind.BASKET, 3.0, -0.8, 0, 0], [RoomKit.Kind.CLOCK, 8, -3.6, -90, 0]]:
		var fit := Fitting.new()
		fit.kind = row[0]
		fit.position = Vector3(row[1], 2.0 if row[0] == RoomKit.Kind.CLOCK else 0.0, row[2])
		fit.rotation_degrees.y = row[3]
		fit.variant = row[4]
		fit.collision = row[0] != RoomKit.Kind.CLOCK
		room.add_child(fit)
	for at in [Vector3(2.2,3,-1.6), Vector3(5.4,3,-1.6), Vector3(2.2,3,-4.6), Vector3(5.4,3,-4.6)]:
		art.fitting(room, RoomKit.Kind.TUBE_LIGHT, at)


func _cast() -> void:
	spots["winston"] = _level.get_node("WinstonSpot")
	for id: String in Plan.RESIDENTS:
		var actor := load("res://scenes/characters/%s.tscn" % id).instantiate() as CharacterModel
		actor.name = id.capitalize()
		actor.story_id = id
		add_child(actor)
		var spot := SituationSpot.new()
		spot.story_id = id
		spot.resident = actor
		spot.name = actor.name + "Spot"
		spot.start_radius = 2.3
		spot.cue_source = Marker3D.new()
		add_child(spot.cue_source)
		if id == "train":
			spot.seat = art.seat(Vector3(43.2,0,-49))
		add_child(spot)
		spots[id] = spot
	for spot: SituationSpot in spots.values():
		var cue := spot.get_node("Cue") as CuePlayer
		cue.hear_radius = 9
		cue.listen_radius = 13


func refresh(_day: int) -> void:
	for id in areas:
		areas[id].warmth = Stories.book.area_warmth(id)
	for id in spots:
		var spot: SituationSpot = spots[id]
		var s := spot.state()
		var address := s.story.place
		if s.situation():
			address = s.situation().place
		elif s.story.contribution:
			address = s.story.contribution.place
		spot.room = rooms.get(address)
		spot.resident.position = Plan.point(address)
		spot.position = spot.resident.position
		spot.resident.rotation.y = -PI / 2 if address in [&"library",&"returns",&"job_club"] else 0.0
		if id != "winston":
			spot.cue_source.position = spot.position + Vector3(-1,0.6,0)
		spot.reset_for_day()
		art.reflect(s)
	_bakery.shop_open = not art.shutter_panel.visible
	var office: Building = shops["Job club"][0]
	if Stories.book.state_of("malcolm").is_done():
		office.shop_sign = "Kilnside Office"
		office.ground_floor = Building.GroundFloor.SHOP
	else:
		office.ground_floor = Building.GroundFloor.SHUTTERED
	var unit: Building = shops["To let"][0]
	var warmth: float = areas[Plan.SQUARE].warmth
	unit.shop_sign = "Cash loans" if warmth < 0 else ("Co-op" if warmth >= 0.6 else "To let")
	_hour = -1
	_hours(Clock.minute)


func _hours(minute: int) -> void:
	var hour := floori(minute / 60.0)
	if hour == _hour:
		return
	_hour = hour
	for title in shops:
		var b: Building = shops[title][0]
		var hours: Vector2i = shops[title][1]
		var open := hour >= hours.x and hour < hours.y
		if title == "Basin Cafe" and Stories.book.state_of("sofia").is_done():
			open = hour >= 9 and hour < 21
		if title == "Library" and Clock.weekday() == 3 and Stories.book.state_of("ruth").is_done():
			open = hour >= 10 and hour < 21
		if b.shop_open != open:
			b.shop_open = open


func cut_away(hero: Vector3, cam: Camera3D, other: Node3D = null) -> void:
	var eye := hero + Vector3.UP
	var end := eye + cam.global_basis.z * 28
	for b in buildings:
		var bounds := AABB(Vector3(-0.4,0,-b.depth-0.4), Vector3(b.width+0.8,b.top()+2,b.depth+0.8))
		var hidden := bounds.intersects_segment(b.to_local(eye), b.to_local(end)) != null
		if other and not hidden:
			var face := other.global_position + Vector3.UP
			hidden = bounds.intersects_segment(b.to_local(face),b.to_local(face + end - eye)) != null
		if b.cut_away != hidden:
			b.cut_away = hidden
	art.cut_away(eye, end)
