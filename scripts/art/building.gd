@tool
class_name Building
extends Node3D
## A street building generated from a few settings, in the editor and in game.
## The origin is the bottom-left-front corner; the front faces +Z and the
## building runs +X for `width` and -Z for `depth`.
##
## Windows are lit by rank: each window draws a fixed random rank from `variation_seed`,
## and is lit when its rank is below `lit_fraction`. Raising lit_fraction
## lights more windows without reshuffling the ones already lit, so a street
## can light up as color spreads along it (design system: a quarter at the
## starting grey, about half at full color). In the game, `dress_at` decides
## each window, flower box and tag from the color at its own spot.

enum GroundFloor { HOUSES, SHOP, SHUTTERED, PLAIN }
enum Roof { PITCHED, FLAT }

const FLOOR_H := 3.0
const SHOP_H := 3.5  # top of the fascia
const WIN_W := 1.2
const WIN_H := 1.5
const SILL := 0.9
## A shop door the hero walks through (with `interior`): wide enough for the
## 0.4 m navigation agent on the 0.1 m navmesh grid (docs/interiors.md).
const OPEN_DOOR_W := 1.4

@export_group("Size")
@export_range(3.0, 30.0, 1.0, "suffix:m") var width := 8.0:
	set(v): width = v; _queue()
@export_range(4.0, 16.0, 1.0, "suffix:m") var depth := 8.0:
	set(v): depth = v; _queue()
@export_range(1, 6) var floors := 3:
	set(v): floors = v; _queue()

@export_group("Walls")
@export_enum("brick", "brick_dark", "render_cream", "render_grey", "concrete") var wall := "brick":
	set(v): wall = v; _queue()
## Wall above the ground floor; "same" uses `wall`.
@export_enum("same", "brick", "brick_dark", "render_cream", "render_grey", "concrete") var upper_wall := "same":
	set(v): upper_wall = v; _queue()
@export_enum("render_grey", "brick", "brick_dark", "render_cream", "concrete") var back_wall := "render_grey":
	set(v): back_wall = v; _queue()
## Palette token for stone lintels over windows; empty for none.
@export var lintel := "":
	set(v): lintel = v; _queue()
@export var band_courses := false:
	set(v): band_courses = v; _queue()
## 0 places windows by width (one per 2.5m).
@export_range(0, 12) var windows_per_floor := 0:
	set(v): windows_per_floor = v; _queue()

@export_group("Ground floor")
@export var ground_floor := GroundFloor.HOUSES:
	set(v): ground_floor = v; _queue()
## Front doors along a HOUSES ground floor, one house each.
@export_range(1, 6) var houses := 1:
	set(v): houses = v; _queue()
## Width of the shopfront (SHOP, SHUTTERED); 0 is the whole width. The rest
## gets a front door and a window.
@export_range(0.0, 30.0, 0.5, "suffix:m") var shop_width := 0.0:
	set(v): shop_width = v; _queue()
@export var shop_sign := "":
	set(v): shop_sign = v; _queue()
@export var sign_board := "paint-green":
	set(v): sign_board = v; _queue()
@export var sign_letters := "render-cream":
	set(v): sign_letters = v; _queue()
## A lit (neon) sign. One per block at most.
@export var sign_lit := false:
	set(v): sign_lit = v; _queue()
@export_enum("market", "laundry") var shop_interior := "market":
	set(v): shop_interior = v; _queue()
@export var shop_open := true:
	set(v): shop_open = v; _queue()
## Shop door position from the shopfront's left edge; negative places it automatically.
@export var door_offset := -1.0:
	set(v): door_offset = v; _queue()
@export var awning := false:
	set(v): awning = v; _queue()
## A room behind the shopfront the hero can enter (a Room child, see
## docs/interiors.md): the door stands open and the shop windows show the
## room instead of a painted interior.
@export var interior := false:
	set(v): interior = v; _queue()

@export_group("Roof")
@export var roof := Roof.PITCHED:
	set(v): roof = v; _queue()
@export_range(1.0, 5.0, 0.1, "suffix:m") var roof_rise := 2.6:
	set(v): roof_rise = v; _queue()
@export_range(0, 4) var chimneys := 1:
	set(v): chimneys = v; _queue()

@export_group("Variation")
@export var variation_seed := 0:
	set(v): variation_seed = v; _queue()
@export_range(0.0, 1.0, 0.01) var lit_fraction := 0.25:
	set(v): lit_fraction = v; _queue()

@export_group("Dressing")
## Share of front windows with a flower box. Ranked like lit windows.
@export_range(0.0, 1.0, 0.01) var window_boxes := 0.0:
	set(v): window_boxes = v; _queue()
## Share of the ground floor's tag spots that carry graffiti. Ranked.
@export_range(0.0, 1.0, 0.01) var graffiti := 0.0:
	set(v): graffiti = v; _queue()

## Set by Area in the game: func(key, world position) -> value, the dressing
## value for one piece at its own spot. Unset: the values above, everywhere.
var dress_at := Callable():
	set(v): dress_at = v; _queue()

var _mesh_node: MeshInstance3D
var _body: StaticBody3D
var _queued := false
var _rng := RandomNumberGenerator.new()
var _overrides := {}
var _light_spots: Array[Vector3] = []
var _lights: Node3D
var _ground_ops: Array = []

## Hides the building's outside (walls, upper floors, roof) so the room
## inside can be seen: set by Room while the hero is in it. Collision stays.
var cut_away := false:
	set(v):
		cut_away = v
		if _mesh_node:
			_mesh_node.visible = not v


func _ready() -> void:
	_rebuild()


func _queue() -> void:
	if _queued or not is_inside_tree():
		return
	_queued = true
	_rebuild.call_deferred()


## The ground floor's doors and windows on the front, as rects in the
## building's own XY (x, y, w, h) with their kind, for rooms behind them.
func ground_openings() -> Array:
	return _ground_ops.duplicate(true)


## The shopfront's width: the part of the ground floor a Room fills.
func shop_span() -> float:
	return width if shop_width <= 0.0 else minf(shop_width, width)


## The middle of the shop door at the pavement, in the world.
func shop_door() -> Vector3:
	var span := shop_span()
	var wide := OPEN_DOOR_W if interior else 1.0
	var x := clampf(door_offset if door_offset >= 0.0 else span * 0.55, 0.35, span - 0.35 - wide)
	return to_global(Vector3(x + wide / 2.0, 0, 0))


func top() -> float:
	return (SHOP_H if _is_shop() else FLOOR_H) + (floors - 1) * FLOOR_H


## A dressing value for one piece at `local`, a point on this building.
func _dress(key: String, local: Vector3) -> float:
	if dress_at.is_valid():
		return dress_at.call(key, global_transform * local)
	return get(key)


func _is_shop() -> bool:
	return ground_floor == GroundFloor.SHOP or ground_floor == GroundFloor.SHUTTERED


func _rebuild() -> void:
	_queued = false
	_rng.seed = hash([variation_seed, "building"])
	_overrides.clear()
	_light_spots.clear()
	_ground_ops.clear()
	var m := MeshKit.new()
	_build(m)
	var mesh := m.build(_overrides)
	if _mesh_node == null:
		_mesh_node = MeshInstance3D.new()
		_mesh_node.name = "Mesh"
		add_child(_mesh_node, false, Node.INTERNAL_MODE_FRONT)
		_body = StaticBody3D.new()
		_body.name = "Body"
		add_child(_body, false, Node.INTERNAL_MODE_FRONT)
		_body.add_child(CollisionShape3D.new())
		_lights = Node3D.new()
		_lights.name = "Lights"
		add_child(_lights, false, Node.INTERNAL_MODE_FRONT)
	_mesh_node.mesh = mesh
	_mesh_node.visible = not cut_away
	for child in _lights.get_children():
		child.queue_free()
	for spot in _light_spots:
		var light := PropKit.make_light("shop")
		light.position = spot
		_lights.add_child(light)
	(_body.get_child(0) as CollisionShape3D).shape = mesh.create_trimesh_shape()


# --- layout ---------------------------------------------------------------------

func _build(m: MeshKit) -> void:
	var w := width
	var upper := ("t_" + wall) if upper_wall == "same" else ("t_" + upper_wall)
	var ground := "t_" + wall
	var t := top()
	var base := SHOP_H if _is_shop() else FLOOR_H

	# ground floor
	match ground_floor:
		GroundFloor.HOUSES:
			_house_fronts(m, 0.0, w, houses, ground)
		GroundFloor.PLAIN:
			_facade(m, 0.0, w, 0.0, base, ground, _window_row(0.0, w, 0))
		GroundFloor.SHOP, GroundFloor.SHUTTERED:
			var sw := w if shop_width <= 0.0 else minf(shop_width, w)
			_shopfront(m, 0.0, sw, ground_floor == GroundFloor.SHUTTERED)
			if sw < w - 2.0:
				_house_fronts(m, sw, w, 1, ground)
			elif sw < w:
				_facade(m, sw, w, 0.0, base, ground, [])
	# upper floors
	if floors > 1:
		var ops := []
		for f in range(1, floors):
			ops.append_array(_window_row(0.0, w, f))
		_facade(m, 0.0, w, base, t, upper, ops)
	_graffiti(m, w, base)
	if band_courses:
		for f in range(1, floors):
			m.box(Vector3(0, f * FLOOR_H - 0.05, 0), Vector3(w, f * FLOOR_H + 0.05, 0.03), "render-cream", ["back"])

	# sides and back
	m.quad(Vector3(0, 0, -depth), Vector3(0, 0, 0), Vector3(0, t, 0), Vector3(0, t, -depth), upper)
	m.quad(Vector3(w, 0, 0), Vector3(w, 0, -depth), Vector3(w, t, -depth), Vector3(w, t, 0), upper)
	var back_ops := []
	for f in floors:
		var n := maxi(1, int(w / 4.0))
		for i in n:
			if _rng.randf() < 0.45:
				var x := (i + 0.5) * w / n - WIN_W / 2
				var y := f * FLOOR_H + SILL
				# the back facade is turned about the middle: x mirrors, z is -depth
				var o := _window(x, y, Vector3(w - x - WIN_W / 2, y, -depth))
				back_ops.append(o)
	m.xf = MeshKit.turned_about(w / 2.0, -depth / 2.0)
	_facade(m, 0.0, w, 0.0, t, "t_" + back_wall, back_ops)
	m.xf = func(p: Vector3) -> Vector3: return p

	# roof
	if roof == Roof.PITCHED:
		_pitched_roof(m, w, t, upper)
		for i in chimneys:
			_chimney(m, w * (i + 1) / (chimneys + 1), t + roof_rise * 0.6, t + roof_rise + 1.0, 1.0, 1 + _rng.randi() % 3)
	else:
		_flat_roof(m, w, t, upper)
	_downpipe(m, w - 0.12, t)


func _window_row(x0: float, x1: float, f: int) -> Array:
	var span := x1 - x0
	var n := windows_per_floor if windows_per_floor > 0 else maxi(1, int(span / 2.5))
	var out := []
	for i in n:
		out.append(_window(x0 + (i + 0.5) * span / n - WIN_W / 2, f * FLOOR_H + SILL))
	return out


## A window at (x, y) on the front; `spot` is where it is on the building
## when that's not the front.
func _window(x: float, y: float, spot := Vector3.INF) -> Dictionary:
	var rank := _rng.randf()  # drawn for every window, so ranks never reshuffle
	var variant := _rng.randi() % 3
	var box_rank := _rng.randf()
	if spot == Vector3.INF:
		spot = Vector3(x + WIN_W / 2, y, 0.0)
	var tex := ("e_window_lit_%d" if rank < _dress("lit_fraction", spot) else "t_window_dark_%d") % variant
	return {x = x, y = y, w = WIN_W, h = WIN_H, tex = tex, kind = "window", lintel = lintel,
			planter = box_rank < _dress("window_boxes", spot)}


func _house_fronts(m: MeshKit, x0: float, x1: float, count: int, mat: String) -> void:
	var hw := (x1 - x0) / count
	var ops := []
	for i in count:
		var hx := x0 + i * hw
		var door_tex: String = ["t_door_oxblood", "t_door_green"][(variation_seed + i) % 2]
		ops.append({x = hx + 0.6, y = 0.15, w = 1.0, h = 2.2, tex = door_tex, kind = "door", inset = 0.15})
		if hw >= 3.5:
			ops.append(_window(hx + hw - WIN_W - 0.7, SILL))
		m.box(Vector3(hx + 0.45, 0, 0), Vector3(hx + 1.75, 0.15, 0.4), "stone")  # step
		m.box(Vector3(hx + 0.5, 2.35, 0), Vector3(hx + 1.7, 2.5, 0.25), "render-cream")  # door hood
	var h := SHOP_H if _is_shop() else FLOOR_H
	_facade(m, x0, x1, 0.0, h, mat, ops)


func _shopfront(m: MeshKit, x0: float, x1: float, closed: bool) -> void:
	const PW := 0.35
	var ops := []
	if closed:
		ops.append({x = x0 + PW, y = 0.0, w = x1 - x0 - 2 * PW, h = 2.6, tex = "t_shutter", kind = "shutter",
				inset = 0.06, reveal = "metal-dark"})
	else:
		var dw := OPEN_DOOR_W if interior else 1.0
		var dx := x0 + (door_offset if door_offset >= 0.0 else (x1 - x0) * 0.55)
		dx = clampf(dx, x0 + PW, x1 - PW - dw)
		ops.append({x = dx, y = 0.0, w = dw, h = 2.2, tex = "t_shop_door", kind = "door", inset = 0.45,
				floor = "stone", reveal = "paint-green", open = interior})
		var backdrop := ("e_shop_" if shop_open else "t_shop_") + shop_interior
		for span: Vector2 in [Vector2(x0 + PW, dx - 0.15), Vector2(dx + dw + 0.15, x1 - PW)]:
			if span.y - span.x > 0.6:
				ops.append({x = span.x, y = 0.55, w = span.y - span.x, h = 2.15, tex = backdrop, kind = "shopwindow",
						inset = 0.12, mullion = 0.5 if span.y - span.x > 2.4 else -1.0, open = interior})
				if shop_open:
					_light_spots.append(Vector3((span.x + span.y) / 2.0, 2.0, 0.8))
	_facade(m, x0, x1, 0.0, SHOP_H, "paint-green", ops)
	m.box(Vector3(x0, 0, 0), Vector3(x0 + PW, 3.0, 0.14), "paint-green")  # pilasters
	m.box(Vector3(x1 - PW, 0, 0), Vector3(x1, 3.0, 0.14), "paint-green")
	m.box(Vector3(x0 - 0.02, 2.6, 0), Vector3(x0 + PW + 0.02, 2.9, 0.16), "paint-green")  # consoles
	m.box(Vector3(x1 - PW - 0.02, 2.6, 0), Vector3(x1 + 0.02, 2.9, 0.16), "paint-green")
	var board := sign_board if not closed else "render-grey"
	var front := board
	if shop_sign != "" and not closed:
		front = "sign:" + shop_sign
		var art := SignPainter.paint(shop_sign, x1 - x0, 0.6, Palette.color(sign_board), Palette.color(sign_letters), sign_lit)
		var mat := KitMaterials.textured(art.albedo, sign_lit, art.emission)
		_overrides[front] = mat
	m.box(Vector3(x0, 2.9, 0), Vector3(x1, SHOP_H, 0.25), board, [], {"front": front})  # fascia
	m.box(Vector3(x0 - 0.05, SHOP_H, 0), Vector3(x1 + 0.05, SHOP_H + 0.12, 0.37), "paint-green")  # cornice
	if closed:
		m.box(Vector3(x0 + PW, 2.6, 0), Vector3(x1 - PW, 2.9, 0.22), "metal-dark")  # shutter box
	else:
		for o: Dictionary in ops:  # plinth, broken by a door you can walk through
			if o.kind == "door" and o.open:
				m.box(Vector3(x0 + PW, 0, 0), Vector3(o.x, 0.12, 0.03), "stone", ["back"])
				m.box(Vector3(o.x + o.w, 0, 0), Vector3(x1 - PW, 0.12, 0.03), "stone", ["back"])
				break
		if not interior:
			m.box(Vector3(x0 + PW, 0, 0), Vector3(x1 - PW, 0.12, 0.03), "stone", ["back"])  # plinth
	if awning and not closed:
		var ax1 := minf(x0 + 4.4, x1 - 0.4)
		m.quad(Vector3(x0 + 0.4, 2.75, 1.3), Vector3(ax1, 2.75, 1.3), Vector3(ax1, 3.05, 0.14), Vector3(x0 + 0.4, 3.05, 0.14), "paint-green")
		m.box(Vector3(x0 + 0.4, 2.55, 1.27), Vector3(ax1, 2.75, 1.32), "render-cream")


# --- facades ------------------------------------------------------------------------

## A wall plane at z = 0 facing +Z from (x0, y0) to (x1, y1), split around openings.
func _facade(m: MeshKit, x0: float, x1: float, y0: float, y1: float, wall_mat: String, openings: Array) -> void:
	if y0 == 0.0 and m.xf.call(Vector3.ONE) == Vector3.ONE:
		_ground_ops.append_array(openings)
	var xs := {x0: true, x1: true}
	var ys := {y0: true, y1: true}
	for o: Dictionary in openings:
		xs[o.x] = true; xs[o.x + o.w] = true
		ys[o.y] = true; ys[o.y + o.h] = true
	var xl := xs.keys().filter(func(v: float) -> bool: return v >= x0 and v <= x1)
	var yl := ys.keys().filter(func(v: float) -> bool: return v >= y0 and v <= y1)
	xl.sort(); yl.sort()
	for i in xl.size() - 1:
		for j in yl.size() - 1:
			var cx: float = (xl[i] + xl[i + 1]) / 2.0
			var cy: float = (yl[j] + yl[j + 1]) / 2.0
			var inside := false
			for o: Dictionary in openings:
				if cx > o.x and cx < o.x + o.w and cy > o.y and cy < o.y + o.h:
					inside = true
					break
			if not inside:
				m.quad(Vector3(xl[i], yl[j], 0), Vector3(xl[i + 1], yl[j], 0), Vector3(xl[i + 1], yl[j + 1], 0),
						Vector3(xl[i], yl[j + 1], 0), wall_mat)
	for o: Dictionary in openings:
		if o.y >= y0 - 0.001 and o.y + o.h <= y1 + 0.001:
			_opening(m, o, wall_mat)


func _opening(m: MeshKit, o: Dictionary, wall_mat: String) -> void:
	var x: float = o.x; var y: float = o.y; var w: float = o.w; var h: float = o.h
	var d: float = o.get("inset", 0.12)
	var reveal: String = o.get("reveal", wall_mat)
	m.quad(Vector3(x, y, 0), Vector3(x, y, -d), Vector3(x, y + h, -d), Vector3(x, y + h, 0), reveal)  # left jamb
	m.quad(Vector3(x + w, y, -d), Vector3(x + w, y, 0), Vector3(x + w, y + h, 0), Vector3(x + w, y + h, -d), reveal)
	m.quad(Vector3(x, y + h, -d), Vector3(x + w, y + h, -d), Vector3(x + w, y + h, 0), Vector3(x, y + h, 0), reveal)  # head
	m.quad(Vector3(x, y, 0), Vector3(x + w, y, 0), Vector3(x + w, y, -d), Vector3(x, y, -d), o.get("floor", reveal))
	if not o.get("open", false):  # the door or backdrop at the back of the opening
		m.quad(Vector3(x, y, -d), Vector3(x + w, y, -d), Vector3(x + w, y + h, -d), Vector3(x, y + h, -d), o.tex, MeshKit.FILL)
	match o.kind:
		"window":
			const F := 0.05  # 2-3 texel frame
			var zf := -d + 0.04
			m.box(Vector3(x, y, -d), Vector3(x + F, y + h, zf), "frame", ["back"])
			m.box(Vector3(x + w - F, y, -d), Vector3(x + w, y + h, zf), "frame", ["back"])
			m.box(Vector3(x + F, y + h - F, -d), Vector3(x + w - F, y + h, zf), "frame", ["back"])
			m.box(Vector3(x + F, y, -d), Vector3(x + w - F, y + F, zf), "frame", ["back"])
			m.box(Vector3(x - 0.06, y - 0.07, -d), Vector3(x + w + 0.06, y, 0.07), o.get("sill", "stone"), ["back"])
			if o.get("lintel", "") != "":
				m.box(Vector3(x - 0.1, y + h, 0), Vector3(x + w + 0.1, y + h + 0.22, 0.02), o.lintel, ["back"])
			if o.get("planter", false):
				_planter(m, x, y, w)
		"shopwindow":
			m.box(Vector3(x, y, -d), Vector3(x + w, y + 0.06, -d + 0.05), "frame", ["back"])
			m.box(Vector3(x, y + h - 0.06, -d), Vector3(x + w, y + h, -d + 0.05), "frame", ["back"])
			if o.get("mullion", -1.0) > 0.0:
				var mx: float = x + w * o.mullion
				m.box(Vector3(mx - 0.04, y, -d), Vector3(mx + 0.04, y + h, -d + 0.06), "frame", ["back"])


# --- dressing ----------------------------------------------------------------------

const FLOWERS := ["cloth-mustard", "neon-rose", "cloth-cream", "cloth-burgundy"]
const TAG_INKS := ["paint-oxblood", "neon-cyan", "frame", "cloth-mustard"]


func _planter(m: MeshKit, x: float, y: float, w: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([variation_seed, x, y, "planter"])
	var y0 := y - 0.3
	m.box(Vector3(x - 0.02, y0, 0.07), Vector3(x + w + 0.02, y - 0.07, 0.32), ["paint-green", "wood"][rng.randi() % 2])
	m.box(Vector3(x, y - 0.1, 0.09), Vector3(x + w, y - 0.07, 0.3), "soil")
	var fx := x + 0.04
	while fx < x + w - 0.1:  # leaves, then flower heads
		var fw := rng.randf_range(0.08, 0.14)
		var fh := rng.randf_range(0.1, 0.22)
		m.box(Vector3(fx, y - 0.07, 0.12), Vector3(fx + fw, y - 0.07 + fh, 0.26), "foliage")
		if rng.randf() < 0.6:
			var c: String = FLOWERS[rng.randi() % FLOWERS.size()]
			m.box(Vector3(fx + 0.02, y - 0.07 + fh, 0.15), Vector3(fx + fw - 0.02, y - 0.03 + fh, 0.23), c)
		fx += fw + rng.randf_range(0.0, 0.04)


## Tags on the ground floor: on bare wall or across a shutter, never over a
## door or window. Each spot has a fixed rank and fixed candidate places; it is
## tagged when its rank is below `graffiti`, at its first place that is clear.
func _graffiti(m: MeshKit, w: float, base: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([variation_seed, "graffiti"])
	var spots := maxi(1, int(w / 2.5))
	for i in spots:
		var rank := rng.randf()
		var ink: String = TAG_INKS[rng.randi() % TAG_INKS.size()]
		var tag_seed := rng.randi()
		var places: Array[Rect2] = []
		for k in 6:
			var tw := rng.randf_range(0.7, 1.3)
			var th := rng.randf_range(0.3, 0.5)
			places.append(Rect2(rng.randf_range(0.1, w - tw - 0.1), rng.randf_range(0.45, minf(1.6, base - th - 0.4)), tw, th))
		if rank >= _dress("graffiti", Vector3(places[0].get_center().x, 1.0, 0.0)):
			continue
		for r in places:
			var depth_at := _tag_surface(r)
			if not is_nan(depth_at):
				_tag(m, r, ink, tag_seed, depth_at)
				break


## The wall depth a tag at `r` would sit on: 0 for bare wall, the shutter's
## inset across a shutter, NAN when it would cross a door or window.
func _tag_surface(r: Rect2) -> float:
	var z := 0.0
	for o: Dictionary in _ground_ops:
		var hole := Rect2(o.x, o.y, o.w, o.h)
		if o.kind == "shutter":
			if hole.encloses(r.grow(0.05)):
				z = -o.get("inset", 0.06)
			elif r.intersects(hole):
				return NAN
		elif r.grow(0.1).intersects(hole):
			return NAN
	return z


## A scrawled tag: a looping stroke of 2-texel blocks just proud of the wall.
func _tag(m: MeshKit, r: Rect2, ink: String, tag_seed: int, z := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = tag_seed
	const P := 2.0 / 48.0
	var p := Vector2(r.position.x, r.position.y + r.size.y * 0.5)
	var ang := 0.0
	var steps := int(r.size.x / P * 1.6)
	for i in steps:
		ang += rng.randfn(0.0, 0.7)
		var d := Vector2(cos(ang), sin(ang))
		d.x = absf(d.x) * 0.8 + 0.2  # keep moving right, loop up and down
		p += d * P
		p.y = clampf(p.y, r.position.y, r.end.y)
		var q := (p / P).floor() * P  # snap to the texel grid
		m.box(Vector3(q.x, q.y, z), Vector3(q.x + P, q.y + P, z + 0.012), ink, ["back"])


# --- roofs and trims ----------------------------------------------------------------

func _pitched_roof(m: MeshKit, w: float, t: float, gable_mat: String) -> void:
	const OV := 0.3
	var zc := -depth / 2.0
	var half := depth / 2.0
	var slope := roof_rise / half
	var ye := t - OV * slope
	var run := Vector2(half + OV, roof_rise + OV * slope).length()
	var r := t + roof_rise
	m.quad(Vector3(0, ye, OV), Vector3(w, ye, OV), Vector3(w, r, zc), Vector3(0, r, zc), "t_slate_roof",
			[Vector2(0, 0), Vector2(w / 2, 0), Vector2(w / 2, -run / 2), Vector2(0, -run / 2)])
	m.quad(Vector3(w, ye, -depth - OV), Vector3(0, ye, -depth - OV), Vector3(0, r, zc), Vector3(w, r, zc), "t_slate_roof",
			[Vector2(-w / 2, 0), Vector2(0, 0), Vector2(0, -run / 2), Vector2(-w / 2, -run / 2)])
	m.poly([Vector3(0, t, -depth), Vector3(0, t, 0), Vector3(0, r, zc)], gable_mat)
	m.poly([Vector3(w, t, 0), Vector3(w, t, -depth), Vector3(w, r, zc)], gable_mat)
	m.box(Vector3(0, r - 0.02, zc - 0.06), Vector3(w, r + 0.08, zc + 0.06), "slate")  # ridge
	m.box(Vector3(0, ye - 0.12, OV - 0.12), Vector3(w, ye, OV), "metal-dark")  # gutters
	m.box(Vector3(0, ye - 0.12, -depth - OV), Vector3(w, ye, -depth - OV + 0.12), "metal-dark")


func _flat_roof(m: MeshKit, w: float, t: float, parapet_mat: String) -> void:
	const P := 0.6
	const T := 0.25
	m.quad(Vector3(0, t, 0), Vector3(w, t, 0), Vector3(w, t, -depth), Vector3(0, t, -depth), "concrete-dark")
	m.box(Vector3(0, t, -T), Vector3(w, t + P, 0), parapet_mat)
	m.box(Vector3(0, t, -depth), Vector3(w, t + P, -depth + T), parapet_mat)
	m.box(Vector3(0, t, -depth + T), Vector3(T, t + P, -T), parapet_mat)
	m.box(Vector3(w - T, t, -depth + T), Vector3(w, t + P, -T), parapet_mat)
	m.box(Vector3(-0.05, t + P, -T - 0.05), Vector3(w + 0.05, t + P + 0.1, 0.06), "stone")


func _chimney(m: MeshKit, x: float, y0: float, y1: float, w: float, pots: int) -> void:
	var zc := -depth / 2.0
	const D := 0.6
	m.box(Vector3(x - w / 2, y0, zc - D / 2), Vector3(x + w / 2, y1, zc + D / 2), "t_brick_dark")
	m.box(Vector3(x - w / 2 - 0.05, y1, zc - D / 2 - 0.05), Vector3(x + w / 2 + 0.05, y1 + 0.1, zc + D / 2 + 0.05), "stone")
	for i in pots:
		var px := x - w / 2 + (i + 0.5) * w / pots
		m.box(Vector3(px - 0.09, y1 + 0.1, zc - 0.09), Vector3(px + 0.09, y1 + 0.42, zc + 0.09), "rust")


func _downpipe(m: MeshKit, x: float, t: float) -> void:
	m.box(Vector3(x - 0.05, 0, 0.02), Vector3(x + 0.05, t, 0.12), "metal-dark")
	m.box(Vector3(x - 0.09, 0, 0.02), Vector3(x + 0.09, 0.15, 0.16), "metal-dark")
