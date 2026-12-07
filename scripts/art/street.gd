@tool
class_name Street
extends Path3D
## A street generated along a curve: near pavement, kerbs, road with
## markings, far pavement and what lies beyond, plus ground behind the
## building line. Draw the route with the Path3D curve handles; with no curve
## (fewer than two points) the street runs straight along +X for `length`.
##
## The curve is the building line. Facing along the curve, buildings stand on
## the left and the road lies on the right (+Z when the street runs +X).
## Keep bends wider than the road's far side (about 15m for two lanes), or
## the inside of the bend folds over itself.
##
## Street furniture is placed by the design system's rules: a lamp every
## `lamp_spacing` (12-15m leaves dark gaps on purpose), a bin by every other
## lamp, trees between lamps, litter scattered on the pavement. Trees keep
## clear of the shop windows of buildings you can enter (Building.interior),
## so the room inside can be seen from the street: a tree that would stand in
## the way moves to the nearest clear spot between the same two lamps, or is
## left out.
## To meet a Junction, put the street's start at one of its anchors
## (Junction.anchor) and match `pavement`, `far_pavement`, `lanes` and
## `lane_width` to it.

enum FarSide { NONE, GARDEN_WALL }

const KERB := 0.15
const ROAD_Y := -0.15

@export_group("Layout")
## Length of a straight street. Ignored when the curve has two or more points.
@export_range(8.0, 200.0, 1.0, "suffix:m") var length := 40.0:
	set(v): length = v; _queue()
@export_range(2.0, 8.0, 0.5, "suffix:m") var pavement := 4.0:
	set(v): pavement = v; _queue()
@export_range(1, 4) var lanes := 2:
	set(v): lanes = v; _queue()
@export_range(2.5, 4.0, 0.1, "suffix:m") var lane_width := 3.2:
	set(v): lane_width = v; _queue()
@export_range(0.0, 8.0, 0.5, "suffix:m") var far_pavement := 3.0:
	set(v): far_pavement = v; _queue()
@export var far_side := FarSide.GARDEN_WALL:
	set(v): far_side = v; _queue()
## Ground behind the building line (yards, an alley).
@export_range(0.0, 30.0, 1.0, "suffix:m") var back_depth := 13.0:
	set(v): back_depth = v; _queue()
## Length of the pieces a curve is built from. Smaller is smoother.
@export_range(0.25, 4.0, 0.25, "suffix:m") var segment := 1.0:
	set(v): segment = v; _queue()

@export_group("Furniture")
@export_range(0.0, 30.0, 0.5, "suffix:m") var lamp_spacing := 14.0:
	set(v): lamp_spacing = v; _queue()
@export_range(0.0, 30.0, 0.5, "suffix:m") var lamp_start := 4.0:
	set(v): lamp_start = v; _queue()
@export var bins := true:
	set(v): bins = v; _queue()
@export var trees := true:
	set(v): trees = v; _queue()
## Bus stop position along the street; negative for none.
@export var bus_stop_at := -1.0:
	set(v): bus_stop_at = v; _queue()

@export_group("Variation")
@export var variation_seed := 0:
	set(v): variation_seed = v; _queue()
## Share of lamps that work. Each lamp has a fixed rank; it works when its
## rank is below this.
@export_range(0.0, 1.0, 0.01) var lamps_working := 1.0:
	set(v): lamps_working = v; _queue()
## Pieces of litter per 10m of pavement. Color spreading along the street lowers it.
@export_range(0.0, 20.0, 0.5) var litter := 3.0:
	set(v): litter = v; _queue()

## Set by Area in the game: func(key, world position) -> value, the dressing
## value for one piece at its own spot. Unset: the values above, everywhere.
var dress_at := Callable():
	set(v): dress_at = v; _queue()

var _mesh_node: MeshInstance3D
var _body: StaticBody3D
var _lights: Node3D
var _queued := false
var _curved := false
var _length := 0.0


func _ready() -> void:
	if not curve_changed.is_connected(_queue):
		curve_changed.connect(_queue)
	_rebuild()


func _queue() -> void:
	if _queued or not is_inside_tree():
		return
	_queued = true
	_rebuild.call_deferred()


func road_near() -> float:
	return pavement + KERB


func road_far() -> float:
	return road_near() + lanes * lane_width


## Length along the building line.
func street_length() -> float:
	return _length


# --- the street's frame -------------------------------------------------------------

## Position on the building line at distance s, offset d toward the road and y up.
func at(s: float, d: float, y := 0.0) -> Vector3:
	var p := _line(s)
	return p + _side(s) * d + Vector3.UP * y


## Rotation about Y that turns +X to the street's direction at s.
func yaw_at(s: float) -> float:
	var t := _tangent(s)
	return rad_to_deg(atan2(-t.z, t.x))


func _line(s: float) -> Vector3:
	if _curved:
		return curve.sample_baked(clampf(s, 0.0, _length), true)
	return Vector3(s, 0, 0)


func _tangent(s: float) -> Vector3:
	if not _curved:
		return Vector3.RIGHT
	var e := 0.05
	var t := _line(minf(s + e, _length)) - _line(maxf(s - e, 0.0))
	t.y = 0.0
	return t.normalized() if t.length() > 0.0001 else Vector3.RIGHT


func _side(s: float) -> Vector3:
	return _tangent(s).cross(Vector3.UP)


## Distances along the line where strips are cut: every `segment` on a curve,
## just the ends on a straight street (plus splits at the given marks).
func _cuts(s0: float, s1: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([s0])
	var step := segment if _curved else (s1 - s0)
	var s := s0 + step
	while s < s1 - 0.001:
		out.append(s)
		s += step
	out.append(s1)
	return out


## A flat strip from offset d0 to d1 at height y, facing up.
func _strip(m: MeshKit, s0: float, s1: float, d0: float, d1: float, y: float, mat: String) -> void:
	var c := _cuts(s0, s1)
	for i in c.size() - 1:
		m.quad(at(c[i], d1, y), at(c[i + 1], d1, y), at(c[i + 1], d0, y), at(c[i], d0, y), mat)


## A vertical strip at offset d from y0 to y1, facing the road (+1) or away (-1).
func _wall(m: MeshKit, s0: float, s1: float, d: float, y0: float, y1: float, facing: int, mat: String) -> void:
	var c := _cuts(s0, s1)
	for i in c.size() - 1:
		var a := c[i]
		var b := c[i + 1]
		if facing < 0:
			var tmp := a; a = b; b = tmp
		m.quad(at(a, d, y0), at(b, d, y0), at(b, d, y1), at(a, d, y1), mat)


# --- build ----------------------------------------------------------------------------

func _rebuild() -> void:
	_queued = false
	_curved = curve != null and curve.point_count >= 2
	_length = curve.get_baked_length() if _curved else length
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([variation_seed, "street"])
	var ground := MeshKit.new()
	_ground(ground)
	var dressing := MeshKit.new()
	var lights := _furniture(dressing)
	_markings(dressing, rng)
	_litter(dressing)
	if far_side == FarSide.GARDEN_WALL:
		_garden_wall(dressing, ground, rng)

	if _mesh_node == null:
		_mesh_node = MeshInstance3D.new()
		_mesh_node.name = "Dressing"
		add_child(_mesh_node, false, Node.INTERNAL_MODE_FRONT)
		_body = StaticBody3D.new()
		_body.name = "Ground"
		add_child(_body, false, Node.INTERNAL_MODE_FRONT)
		_body.add_child(MeshInstance3D.new())
		_body.add_child(CollisionShape3D.new())
		_lights = Node3D.new()
		_lights.name = "Lights"
		add_child(_lights, false, Node.INTERNAL_MODE_FRONT)
	var ground_mesh := ground.build()
	(_body.get_child(0) as MeshInstance3D).mesh = ground_mesh
	(_body.get_child(1) as CollisionShape3D).shape = ground_mesh.create_trimesh_shape()
	_mesh_node.mesh = dressing.build() if not dressing.is_empty() else null
	for child in _lights.get_children():
		child.queue_free()
	for l: Dictionary in lights:
		var light := PropKit.make_light(l.kind)
		light.position = l.position
		_lights.add_child(light)


func _ground(m: MeshKit) -> void:
	var L := _length
	var rn := road_near()
	var rf := road_far()
	_strip(m, 0, L, 0, pavement, 0, "t_pavement")
	_strip(m, 0, L, pavement, rn, 0, "kerb")
	_wall(m, 0, L, rn, ROAD_Y, 0, 1, "kerb")
	_strip(m, 0, L, rn, rf, ROAD_Y, "t_asphalt")
	if far_pavement > 0.0:
		_wall(m, 0, L, rf, ROAD_Y, 0, -1, "kerb")
		_strip(m, 0, L, rf, rf + KERB, 0, "kerb")
		_strip(m, 0, L, rf + KERB, rf + KERB + far_pavement, 0, "t_pavement")
	if back_depth > 0.0:
		_strip(m, 0, L, -back_depth, 0, 0, "t_concrete")


## A street tree's crown reaches about this far from its trunk.
const TREE_CROWN := 1.2


## Stretches of the line (s0, s1) in front of the shopfronts of buildings you
## can enter, beside this street, widened by `margin` each way: a camera
## turned 45 degrees sees a thing `d` meters out from the shopfront `d`
## meters to one side of the window behind it.
func _window_spans(margin: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var parent := get_parent()
	if not parent:
		return out
	for n in parent.get_children():
		var b := n as Building
		if not b or not b.interior:
			continue
		var s0 := _s_of(b.global_position)
		var s1 := _s_of(b.global_transform * Vector3(b.shop_span(), 0, 0))
		var near := absf(_offset_of(b.global_transform * Vector3(b.shop_span() / 2.0, 0, 0)))
		if near > pavement + 0.5:  # on another street
			continue
		out.append(Vector2(minf(s0, s1) - margin, maxf(s0, s1) + margin))
	return out


# The distance along the building line nearest a world point.
func _s_of(world: Vector3) -> float:
	var p := global_transform.affine_inverse() * world
	return curve.get_closest_offset(p) if _curved else p.x


# How far a world point is from the building line, toward the road.
func _offset_of(world: Vector3) -> float:
	var s := _s_of(world)
	var p := global_transform.affine_inverse() * world
	return (p - _line(s)).dot(_side(s))


# `want`, or the nearest spot from lo to hi outside every span; NAN if none.
static func _clear_spot(want: float, lo: float, hi: float, spans: Array[Vector2]) -> float:
	var blocked := func(x: float) -> bool:
		return spans.any(func(sp: Vector2) -> bool: return x > sp.x and x < sp.y)
	if not blocked.call(want):
		return want
	var best := NAN
	var step := 0.25
	var k := step
	while want - k >= lo or want + k <= hi:
		for x in [want + k, want - k]:
			if x >= lo and x <= hi and not blocked.call(x):
				return x
		k += step
	return best


func _furniture(m: MeshKit) -> Array:
	var lights := []
	var kerb_line := pavement - 0.45
	var shelter_s0 := bus_stop_at
	var shelter_s1 := bus_stop_at + 4.4 if bus_stop_at >= 0.0 else -1.0
	var i := 0
	var lamp_rng := RandomNumberGenerator.new()
	lamp_rng.seed = hash([variation_seed, "lamps"])
	var clear := _window_spans(pavement - 0.9 + TREE_CROWN)
	if lamp_spacing > 0.0:
		var s := lamp_start
		while s < _length - 0.5:
			var works := lamp_rng.randf() < _dress("lamps_working", at(s, kerb_line))
			if not (s > shelter_s0 - 0.8 and s < shelter_s1 + 0.8):
				lights.append_array(PropKit.place(m, PropKit.Kind.LAMP, at(s, kerb_line), yaw_at(s), 0, works))
				if bins and i % 2 == 0 and s + 2.0 < _length:
					PropKit.place(m, PropKit.Kind.BIN, at(s + 1.6, kerb_line), yaw_at(s + 1.6))
				var ts := _clear_spot(s + lamp_spacing / 2.0, s + 1.5, s + lamp_spacing - 1.5, clear)
				if trees and i % 2 == 1 and not is_nan(ts) and ts < _length - 1.0:
					PropKit.place(m, PropKit.Kind.TREE, at(ts, pavement - 0.9), yaw_at(ts), variation_seed * 31 + i)
			s += lamp_spacing
			i += 1
	if bus_stop_at >= 0.0:
		lights.append_array(PropKit.place(m, PropKit.Kind.SHELTER, at(bus_stop_at, pavement - 0.4), yaw_at(bus_stop_at)))
	return lights


func _markings(m: MeshKit, rng: RandomNumberGenerator) -> void:
	var y := ROAD_Y + 0.005
	var rn := road_near()
	for k in range(1, lanes):  # lane dashes
		var d := rn + k * lane_width
		var s := 1.0
		while s < _length:
			_strip(m, s, minf(s + 2.0, _length), d - 0.05, d + 0.05, y, "road-line")
			s += 5.0
	if bus_stop_at >= 0.0:  # bus stop box in the near lane
		var s0 := maxf(0.0, bus_stop_at - 2.0)
		var s1 := minf(_length, bus_stop_at + 7.0)
		var d0 := rn + 0.25
		var d1 := rn + 2.8
		_strip(m, s0, s1, d0, d0 + 0.1, y, "road-line")
		_strip(m, s0, s1, d1 - 0.1, d1, y, "road-line")
		_strip(m, s0, s0 + 0.1, d0, d1, y, "road-line")
		_strip(m, s1 - 0.1, s1, d0, d1, y, "road-line")
	var gs := 6.0
	while gs < _length - 1.0:  # drain grates along the near kerb
		_strip(m, gs, gs + 0.7, rn + 0.05, rn + 0.45, y, "metal-dark")
		gs += 12.0
	for k in 2:  # puddles that catch lamp light
		var ps := rng.randf_range(2.0, maxf(2.5, _length - 4.0))
		var pd := rn + rng.randf_range(0.3, 1.2)
		var pts := []
		for a in 7:
			var ang := TAU * a / 7.0
			pts.append(at(ps + cos(ang) * rng.randf_range(0.9, 1.4), pd - sin(ang) * rng.randf_range(0.3, 0.5), y))
		m.poly(pts, "water")


## A dressing value for one piece at `local`, a point on this street.
func _dress(key: String, local: Vector3) -> float:
	if dress_at.is_valid():
		return dress_at.call(key, global_transform * local)
	return get(key)


## Candidate pieces at the densest litter allows, each with a fixed spot and
## rank; a piece lies there when its rank is below the density at its spot.
func _litter(m: MeshKit) -> void:
	var most := 20.0  # litter's upper limit
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([variation_seed, "litter"])
	for k in roundi(most * _length / 10.0):
		var s := rng.randf_range(0.2, _length - 0.2)
		var p := at(s, rng.randf_range(0.4, pavement - 0.1))
		var rank := rng.randf()
		var r := rng.randf()
		var tint := rng.randi()
		if rank * most >= _dress("litter", p):
			continue
		if r < 0.4:  # crumpled paper
			m.box(p, p + Vector3(0.12, 0.06, 0.1), "mortar")
		elif r < 0.7:  # a can
			m.box(p, p + Vector3(0.14, 0.07, 0.07), ["neon-cyan", "paint-oxblood", "cloth-mustard"][tint % 3])
		else:  # leaves
			m.box(p, p + Vector3(0.2, 0.02, 0.16), ["cloth-mustard", "rust"][tint % 2])


func _garden_wall(m: MeshKit, ground: MeshKit, rng: RandomNumberGenerator) -> void:
	var d := road_far() + KERB + far_pavement
	var L := _length
	_wall(m, 0, L, d, 0, 0.9, -1, "t_brick")
	_wall(m, 0, L, d + 0.35, 0, 0.9, 1, "t_brick")
	_strip(m, 0, L, d - 0.05, d + 0.4, 1.0, "stone")
	_wall(m, 0, L, d - 0.05, 0.9, 1.0, -1, "stone")
	var s := 0.0
	while s < L:  # hedge behind it
		var w := rng.randf_range(0.9, 1.6)
		var h := rng.randf_range(1.4, 1.9)
		var mid := minf(s + w / 2.0, L)
		var old := m.xf
		var origin := at(mid, d + 0.35)
		var basis := Basis(Vector3.UP, deg_to_rad(yaw_at(mid)))
		m.xf = func(p: Vector3) -> Vector3: return origin + basis * p
		m.box(Vector3(-w / 2.0, 0, 0), Vector3(w / 2.0, h, 1.05), "foliage")
		m.xf = old
		s += w - 0.1
	_strip(ground, 0, L, d, d + 5.0, 0, "grass")
