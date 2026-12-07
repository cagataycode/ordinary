@tool
class_name Room
extends Node3D
## A room behind a shopfront that the hero can walk into (docs/interiors.md).
## Put it as a child of a Building with `interior` on, at the building's
## origin; it fills the shopfront's width and `depth` meters back. Fittings
## go under it, placed by hand.
##
## Its walls face inward only, so from outside, with the building cut away,
## the camera looks over the near walls into the room, like a doll's house.
## While the hero is inside, the building's outside is hidden (cut_away), and
## so is any other building that stands between the camera and the room.

## How far back the room goes from the front wall.
@export_range(2.0, 16.0, 0.5, "suffix:m") var depth := 6.0:
	set(v): depth = v; _queue()
@export_range(2.4, 3.5, 0.1, "suffix:m") var height := 3.0:
	set(v): height = v; _queue()
## Floor tiles, two palette tokens in a check; the same twice for a plain floor.
@export var floor_tiles := PackedStringArray(["render-cream", "render-grey"]):
	set(v): floor_tiles = v; _queue()
@export_range(0.25, 1.0, 0.25, "suffix:m") var tile := 0.5:
	set(v): tile = v; _queue()
## Wall below the dado rail, and above it.
@export var dado := "paint-green":
	set(v): dado = v; _queue()
@export var wall := "render-cream":
	set(v): wall = v; _queue()
@export_range(0.0, 1.6, 0.1, "suffix:m") var dado_height := 1.1:
	set(v): dado_height = v; _queue()

## The front wall's thickness: the shop door's reveal (Building's door inset).
const FRONT := 0.45
const SKIRT := 0.1

var _mesh_node: MeshInstance3D
var _body: StaticBody3D
var _queued := false
var _hero: Node3D
var hero_inside := false
var _cut: Array[Building] = []  # Other buildings cut away while the hero is inside.


func _enter_tree() -> void:
	add_to_group(&"rooms")


func _ready() -> void:
	_rebuild()
	# The building lays out its openings when it builds; build again after.
	_queue.call_deferred()


func _queue() -> void:
	if _queued or not is_inside_tree():
		return
	_queued = true
	_rebuild.call_deferred()


func building() -> Building:
	return get_parent() as Building


## The room's width: its building's shopfront, or 6 m on its own.
func width() -> float:
	var b := building()
	return b.shop_span() if b else 6.0


## True when `point` (world) is inside the room or in its doorway.
func contains(point: Vector3) -> bool:
	var p := global_transform.affine_inverse() * point
	return p.x > 0.0 and p.x < width() and p.z > -depth and p.z < 0.0 and p.y > -0.5 and p.y < height


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not _hero:
		_hero = get_tree().get_first_node_in_group(&"hero") as Node3D
		if not _hero:
			return
	var inside := contains(_hero.global_position)
	if inside != hero_inside:
		hero_inside = inside
		var b := building()
		if b:
			b.cut_away = inside
	_cut_in_front(hero_inside)


# Cuts away the buildings in front of the room on screen, while `on`, and
# puts back the ones no longer in the way.
func _cut_in_front(on: bool) -> void:
	var cam := get_viewport().get_camera_3d()
	var now: Array[Building] = []
	if on and cam:
		var mine := _screen_box(cam, Vector3(width(), height, -depth), global_transform)
		var my_depth := _depth(cam, global_transform * Vector3(width() / 2.0, 0, -depth / 2.0))
		for b: Building in _buildings():
			if b == building():
				continue
			var size := Vector3(b.width, b.top(), -b.depth)
			var centre := b.global_transform * Vector3(b.width / 2.0, 0, -b.depth / 2.0)
			if _depth(cam, centre) < my_depth and _screen_box(cam, size, b.global_transform).intersects(mine):
				now.append(b)
	for b in _cut:
		if is_instance_valid(b) and b not in now:
			b.cut_away = false
	for b in now:
		b.cut_away = true
	_cut = now


func _buildings() -> Array[Building]:
	var out: Array[Building] = []
	var area := building().get_parent() if building() else null
	if area:
		for n in area.get_children():
			if n is Building:
				out.append(n)
	return out


# The screen rect around a box from the origin to `size` in `xf`'s space.
static func _screen_box(cam: Camera3D, size: Vector3, xf: Transform3D) -> Rect2:
	var r := Rect2()
	var first := true
	for i in 8:
		var p := Vector3(size.x if i & 1 else 0.0, size.y if i & 2 else 0.0, size.z if i & 4 else 0.0)
		var s := cam.unproject_position(xf * p)
		if first:
			r = Rect2(s, Vector2.ZERO)
			first = false
		else:
			r = r.expand(s)
	return r


# How far a point is in front of the camera.
static func _depth(cam: Camera3D, p: Vector3) -> float:
	return -(cam.global_transform.affine_inverse() * p).z


func _rebuild() -> void:
	_queued = false
	var m := MeshKit.new()
	_build(m)
	if _mesh_node == null:
		_mesh_node = MeshInstance3D.new()
		_mesh_node.name = "Mesh"
		add_child(_mesh_node, false, Node.INTERNAL_MODE_FRONT)
		_body = StaticBody3D.new()
		_body.name = "Body"
		add_child(_body, false, Node.INTERNAL_MODE_FRONT)
		_body.add_child(CollisionShape3D.new())
	var mesh := m.build()
	_mesh_node.mesh = mesh
	(_body.get_child(0) as CollisionShape3D).shape = mesh.create_trimesh_shape()


func _build(m: MeshKit) -> void:
	var w := width()
	var back := -depth
	var front := -FRONT

	# floor, in a check, from the door's reveal to the back wall
	var nx := ceili(w / tile)
	var nz := ceili((depth - FRONT) / tile)
	for i in nx:
		for k in nz:
			var x0 := i * tile
			var z1 := front - k * tile
			var a := Vector3(x0, 0.01, maxf(z1 - tile, back))
			var b := Vector3(minf(x0 + tile, w), 0.01, z1)
			m.quad(Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), Vector3(a.x, a.y, a.z),
					floor_tiles[(i + k) % floor_tiles.size()])

	# walls, facing in: left, right, back, and the front's inner face
	_wall(m, Vector3(0, 0, front), Vector3(0, 0, back), [])
	_wall(m, Vector3(w, 0, back), Vector3(w, 0, front), [])
	_wall(m, Vector3(0, 0, back), Vector3(w, 0, back), [])
	_wall(m, Vector3(w, 0, front), Vector3(0, 0, front), _front_holes(w))


# The building's ground floor openings, as spans along the front wall seen
# from inside (x runs from the right-hand end, w, to 0).
func _front_holes(w: float) -> Array:
	var b := building()
	var out := []
	if not b:
		return out
	for o: Dictionary in b.ground_openings():
		if o.get("open", false):
			out.append(Rect2(w - o.x - o.w, o.y, o.w, o.h))
	return out


# A wall from `a` to `b` along the floor, facing to the left of a->b (into the
# room when walking it anticlockwise from above), with a dado, a skirting and
# holes (Rect2 in the wall's own (distance along, height)).
func _wall(m: MeshKit, a: Vector3, b: Vector3, holes: Array) -> void:
	var along := (b - a).normalized()
	var length := a.distance_to(b)
	var inward := Vector3(-along.z, 0, along.x)  # the room side
	var xs := {0.0: true, length: true}
	var ys := {0.0: true, dado_height: true, height: true}
	for h: Rect2 in holes:
		xs[clampf(h.position.x, 0.0, length)] = true
		xs[clampf(h.end.x, 0.0, length)] = true
		ys[h.position.y] = true
		ys[minf(h.end.y, height)] = true
	var xl := xs.keys(); xl.sort()
	var yl := ys.keys(); yl.sort()
	for i in xl.size() - 1:
		for j in yl.size() - 1:
			var c := Vector2((xl[i] + xl[i + 1]) / 2.0, (yl[j] + yl[j + 1]) / 2.0)
			if holes.any(func(h: Rect2) -> bool: return h.has_point(c)):
				continue
			var mat := dado if c.y < dado_height else wall
			var p0: Vector3 = a + along * xl[i]
			var p1: Vector3 = a + along * xl[i + 1]
			m.quad(p0 + Vector3.UP * yl[j], p1 + Vector3.UP * yl[j], p1 + Vector3.UP * yl[j + 1], p0 + Vector3.UP * yl[j + 1], mat)
	# skirting and dado rail, as thin strips proud of the wall
	for strip: Vector2 in [Vector2(0.0, SKIRT), Vector2(dado_height - 0.03, dado_height + 0.03)]:
		var s0 := 0.0
		var cuts := holes.filter(func(h: Rect2) -> bool: return h.position.y <= strip.x + 0.001 or h.position.y < strip.y)
		cuts.sort_custom(func(p: Rect2, q: Rect2) -> bool: return p.position.x < q.position.x)
		var spans: Array[Vector2] = []
		for h: Rect2 in cuts:
			spans.append(Vector2(s0, h.position.x))
			s0 = h.end.x
		spans.append(Vector2(s0, length))
		for sp in spans:
			if sp.y - sp.x < 0.05:
				continue
			var p0 := a + along * sp.x + Vector3.UP * strip.x
			var p1 := a + along * sp.y + Vector3.UP * strip.y + inward * 0.03
			m.box(Vector3(minf(p0.x, p1.x), p0.y, minf(p0.z, p1.z)), Vector3(maxf(p0.x, p1.x), p1.y, maxf(p0.z, p1.z)),
					"wood" if strip.x == 0.0 else "render-cream")
