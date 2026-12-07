@tool
class_name Junction
extends Node3D
## Where streets meet: a square of road with an arm on any of its four sides,
## pavement in the corners with rounded kerbs, and a zebra crossing on each arm.
## A side without an arm is pavement with a straight kerb (a T junction, a
## bend, a dead end).
##
## Each crossing has a dropped kerb at both ends, so a wheelchair can cross:
## the kerb comes down to just above the road with sloped sides, the corner's
## pavement slopes down to it, and red tactile paving marks it.
##
## The origin is the centre. Streets attach at anchor(side): put a Street's
## position and Y rotation there, and give it the same pavement, lanes and
## lane width, with far_pavement equal to pavement.

enum Side { EAST, NORTH, WEST, SOUTH }  # +X, -Z, -X, +Z

const KERB := 0.15
const ROAD_Y := -0.15
## A dropped kerb: its top stands this far above the road, its sides slope
## over FLARE along the kerb, the pavement ramps down to it over RAMP (about
## 1 in 9), and tactile paving covers the first TACTILE of the ramp.
const UPSTAND := 0.01
const FLARE := 0.4
const RAMP := 1.2
const TACTILE := 0.8
## Longest piece of a kerb with a dropped stretch, so the slopes have points.
const KERB_PIECE := 0.25

@export var east := true:
	set(v): east = v; _queue()
@export var north := true:
	set(v): north = v; _queue()
@export var west := true:
	set(v): west = v; _queue()
@export var south := true:
	set(v): south = v; _queue()
@export_range(2.0, 8.0, 0.5, "suffix:m") var pavement := 4.0:
	set(v): pavement = v; _queue()
@export_range(1, 4) var lanes := 2:
	set(v): lanes = v; _queue()
@export_range(2.5, 4.0, 0.1, "suffix:m") var lane_width := 3.2:
	set(v): lane_width = v; _queue()
@export_range(0.5, 4.0, 0.1, "suffix:m") var corner_radius := 2.0:
	set(v): corner_radius = v; _queue()
@export var crossings := true:
	set(v): crossings = v; _queue()
## Ground behind the corners' building lines, like a Street's back_depth.
@export_range(0.0, 30.0, 1.0, "suffix:m") var back_depth := 13.0:
	set(v): back_depth = v; _queue()
## Which corners get that yard. Leave out a corner where both streets have
## something else behind their building lines (garden walls bring their own grass).
@export_flags("North-east", "North-west", "South-west", "South-east") var yards := 15:
	set(v): yards = v; _queue()

var _mesh_node: MeshInstance3D
var _body: StaticBody3D
var _queued := false


func _ready() -> void:
	_rebuild()


func _queue() -> void:
	if _queued or not is_inside_tree():
		return
	_queued = true
	_rebuild.call_deferred()


func half_road() -> float:
	return lanes * lane_width / 2.0


## Half the junction's size: from the centre to the building lines.
func extent() -> float:
	return half_road() + KERB + pavement


## Where a street leaving through `side` starts, in this node's space: its
## position and Y rotation (degrees) for the Street node.
func anchor(side: Side) -> Dictionary:
	var e := extent()
	match side:
		Side.EAST: return {"position": Vector3(e, 0, -e), "yaw": 0.0}
		Side.NORTH: return {"position": Vector3(-e, 0, -e), "yaw": 90.0}
		Side.WEST: return {"position": Vector3(-e, 0, e), "yaw": 180.0}
		_: return {"position": Vector3(e, 0, e), "yaw": -90.0}


func _has(side: Side) -> bool:
	return [east, north, west, south][side]


func _rebuild() -> void:
	_queued = false
	var m := MeshKit.new()
	var e := extent()
	var hw := half_road()
	m.quad(Vector3(-e, ROAD_Y, e), Vector3(e, ROAD_Y, e), Vector3(e, ROAD_Y, -e), Vector3(-e, ROAD_Y, -e), "t_asphalt")
	# Work in one quadrant's frame and turn it four times. Quadrant q spans
	# from side q to side q+1 (east to north, north to west, ...).
	for q in 4:
		var turn := Basis(Vector3.UP, deg_to_rad(90.0 * q))
		m.xf = func(p: Vector3) -> Vector3: return turn * p
		_corner(m, _has(q), _has((q + 1) % 4), hw, e)
		if not _has(q):
			_closed_side(m, hw, e)
		elif crossings:
			_crossing(m, hw, e)
		if back_depth > 0.0 and yards & (1 << q):  # yard behind this corner's building lines
			m.quad(Vector3(e, 0, -e), Vector3(e + back_depth, 0, -e), Vector3(e + back_depth, 0, -e - back_depth),
					Vector3(e, 0, -e - back_depth), "t_concrete")
	m.xf = func(p: Vector3) -> Vector3: return p

	if _mesh_node == null:
		_body = StaticBody3D.new()
		_body.name = "Ground"
		add_child(_body, false, Node.INTERNAL_MODE_FRONT)
		_mesh_node = MeshInstance3D.new()
		_body.add_child(_mesh_node)
		_body.add_child(CollisionShape3D.new())
	var mesh := m.build()
	_mesh_node.mesh = mesh
	(_body.get_child(1) as CollisionShape3D).shape = mesh.create_trimesh_shape()


## The corner between the east side (+X) and the north side (-Z) in the
## quadrant's frame: x from hw to e, z from -hw to -e. Rounded when both
## sides have an arm.
func _corner(m: MeshKit, arm_a: bool, arm_b: bool, hw: float, e: float) -> void:
	var r := corner_radius if arm_a and arm_b else 0.0
	var kerb: Array[Vector3] = []  # the kerb line, from the east arm's edge to the north arm's edge
	var inner: Array[Vector3] = []  # the same line moved KERB onto the pavement
	if r > 0.0:
		var c := Vector3(hw + r, 0, -hw - r)
		kerb.append(Vector3(e, 0, -hw))
		inner.append(Vector3(e, 0, -hw - KERB))
		var steps := 6
		for i in steps + 1:
			var ang := PI / 2.0 * i / steps  # from pointing +Z (toward the east arm) round to -X
			var dir := Vector3(-sin(ang), 0, cos(ang))
			kerb.append(c + dir * r)
			inner.append(c + dir * maxf(r - KERB, 0.01))
		kerb.append(Vector3(hw, 0, -e))
		inner.append(Vector3(hw + KERB, 0, -e))
	else:
		kerb.assign([Vector3(e, 0, -hw), Vector3(hw, 0, -hw), Vector3(hw, 0, -e)])
		inner.assign([Vector3(e, 0, -hw - KERB), Vector3(hw + KERB, 0, -hw - KERB), Vector3(hw + KERB, 0, -e)])
	# Dropped kerbs where the crossings on either arm land: the east arm's
	# crossing spans x, the north arm's spans -z.
	var drop_a := crossings and arm_a
	var drop_b := crossings and arm_b
	var far := Vector3(e, 0, -e)
	var top := inner  # the kerb top's back edge; `inner` becomes the ramp's
	if drop_a or drop_b:
		_subdivide(kerb, inner)
		var span := _crossing_span(hw, e)
		var drops := PackedFloat32Array()
		for i in kerb.size():
			var drop := maxf(_drop(kerb[i].x, span) if drop_a else 0.0, _drop(-kerb[i].z, span) if drop_b else 0.0)
			kerb[i].y = (ROAD_Y + UPSTAND) * drop
			inner[i].y = kerb[i].y
			drops.append(drop)
		# The ramp: a band straight back from the kerb, from the dropped
		# kerb's height up to the pavement's. Narrower on a tight curve.
		var ramp := minf(RAMP, (r - KERB) * 0.8) if r > 0.0 else RAMP
		var back: Array[Vector3] = []
		for i in kerb.size():
			var away := inner[i] - kerb[i]
			away.y = 0.0
			back.append(Vector3(inner[i].x, 0, inner[i].z) + away / KERB * ramp)
		for i in kerb.size() - 1:
			m.quad(back[i], back[i + 1], inner[i + 1], inner[i], "t_pavement")
			if drops[i] > 0.999 and drops[i + 1] > 0.999:  # tactile paving on the ramp
				var lift := Vector3.UP * 0.004
				var t := minf(TACTILE / ramp, 1.0)
				m.quad(inner[i].lerp(back[i], t) + lift, inner[i + 1].lerp(back[i + 1], t) + lift,
						inner[i + 1] + lift, inner[i] + lift, "brick")
		inner = back
	# pavement: a fan from the corner of the building lines
	for i in inner.size() - 1:
		m.poly([far, inner[i + 1], inner[i]], "t_pavement")
	# kerb top, facing up, and face, facing the road (the kerb line runs with
	# the pavement on its left)
	for i in kerb.size() - 1:
		m.quad(top[i], top[i + 1], kerb[i + 1], kerb[i], "kerb")
		var a := kerb[i]
		var b := kerb[i + 1]
		m.quad(Vector3(b.x, ROAD_Y, b.z), Vector3(a.x, ROAD_Y, a.z), a, b, "kerb")


## How far the kerb at distance t along a crossing's arm is dropped: 1 across
## the crossing, sloping to 0 over FLARE either side.
func _drop(t: float, span: Vector2) -> float:
	return clampf(minf(t - span.x + FLARE, span.y + FLARE - t) / FLARE, 0.0, 1.0)


## Splits a kerb line, and the inner line beside it, into pieces no longer
## than KERB_PIECE.
func _subdivide(line: Array[Vector3], beside: Array[Vector3]) -> void:
	var a: Array[Vector3] = [line[0]]
	var b: Array[Vector3] = [beside[0]]
	for i in line.size() - 1:
		var n := maxi(1, ceili(line[i].distance_to(line[i + 1]) / KERB_PIECE))
		for k in range(1, n + 1):
			a.append(line[i].lerp(line[i + 1], float(k) / n))
			b.append(beside[i].lerp(beside[i + 1], float(k) / n))
	line.assign(a)
	beside.assign(b)


## A crossing's near and far edge, as distances from the centre along its arm.
func _crossing_span(hw: float, e: float) -> Vector2:
	return Vector2(hw + 0.6, minf(hw + 3.0, e - 0.3))


## A side with no arm: pavement across the road's width, kerb facing the centre.
func _closed_side(m: MeshKit, hw: float, e: float) -> void:
	m.quad(Vector3(hw + KERB, 0, hw), Vector3(e, 0, hw), Vector3(e, 0, -hw), Vector3(hw + KERB, 0, -hw), "t_pavement")
	m.quad(Vector3(hw, 0, hw), Vector3(hw + KERB, 0, hw), Vector3(hw + KERB, 0, -hw), Vector3(hw, 0, -hw), "kerb")
	m.quad(Vector3(hw, ROAD_Y, -hw), Vector3(hw, ROAD_Y, hw), Vector3(hw, 0, hw), Vector3(hw, 0, -hw), "kerb")


## Zebra stripes across the east arm, just outside the square.
func _crossing(m: MeshKit, hw: float, e: float) -> void:
	var y := ROAD_Y + 0.005
	var span := _crossing_span(hw, e)
	var x0 := span.x
	var x1 := span.y
	var z := -hw + 0.3
	while z + 0.5 <= hw - 0.2:
		m.quad(Vector3(x0, y, z + 0.5), Vector3(x1, y, z + 0.5), Vector3(x1, y, z), Vector3(x0, y, z), "road-line")
		z += 1.0
	m.quad(Vector3(x0 - 0.4, y, hw), Vector3(x0 - 0.3, y, hw), Vector3(x0 - 0.3, y, -hw), Vector3(x0 - 0.4, y, -hw), "road-line")
