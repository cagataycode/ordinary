class_name ColorField
extends RefCounted
## The neighborhood's color on a top-down grid, painted from the stories'
## patches (docs/design.md#color-spreads-from-peoples-places).
##
## Distances are measured along walkable ground, so a patch goes round
## corners but never through a building. It climbs a short way onto the faces
## beside that ground, so a building's street front takes the color of the
## pavement in front of it while its back stays grey. The edge wanders with
## fixed noise and fades over a short band, which the post-process dithers.
##
## Build one from a baked navigation mesh (from_navigation), or by hand in
## tests (mark_walkable, then finish). Then add_source for each place, and
## paint with patches.

const CELL := 0.5  ## Meters per cell.
## How far color climbs onto the faces beside walkable ground.
const FRONT_REACH := 1.5
## Distances are worked out this far from a place, enough for the biggest patch.
const MAX_REACH := 60.0
## Snapping a place to walkable ground looks this far.
const SNAP_REACH := 6.0
const BLOCKED := 255
# Neighbor steps and their chamfer costs (5 straight, 7 diagonal ~ 5√2).
const STEP_X: Array[int] = [1, -1, 0, 0, 1, 1, -1, -1]
const STEP_Z: Array[int] = [0, 0, 1, -1, 1, -1, 1, -1]
const STEP_COST: Array[int] = [5, 5, 5, 5, 7, 7, 7, 7]

## How far the edge wanders in and out, in meters. Small patches wander less.
var ragged := 3.0
## The band the edge fades over, in meters.
var feather := 2.0

## World x and z of the grid's corner.
var origin := Vector2.ZERO
## Cells across x and z.
var size := Vector2i.ZERO
## One byte per cell, 0 for the starting grey to 255 for full color. Updated by paint.
var image: Image

var _walkable := PackedByteArray()
var _depth := PackedByteArray()  # 0 walkable, 1..n cells into a face, BLOCKED otherwise.
var _noise := PackedFloat32Array()  # -1..1 per cell, fixed.
var _amount := PackedFloat32Array()
var _sources := {}  # id -> cell index on walkable ground
var _reach := {}  # cell index -> {cells, dist}: reachable cells in order of distance


func _init(corner: Vector2, cells: Vector2i) -> void:
	origin = corner
	size = cells
	var n := size.x * size.y
	_walkable.resize(n)
	_amount.resize(n)
	image = Image.create(size.x, size.y, false, Image.FORMAT_R8)


## A field over a navigation mesh's walkable polygons, with a margin of grey
## around them.
static func from_navigation(nav: NavigationMesh, xform: Transform3D, margin := 4.0) -> ColorField:
	var points := PackedVector2Array()
	for v in nav.get_vertices():
		var w := xform * v
		points.append(Vector2(w.x, w.z))
	if points.is_empty():
		return null
	var lo := points[0]
	var hi := points[0]
	for p in points:
		lo = lo.min(p)
		hi = hi.max(p)
	lo -= Vector2(margin, margin)
	hi += Vector2(margin, margin)
	var field := ColorField.new(lo, Vector2i(ceili((hi.x - lo.x) / CELL), ceili((hi.y - lo.y) / CELL)))
	for i in nav.get_polygon_count():
		var poly := PackedVector2Array()
		for k in nav.get_polygon(i):
			poly.append(points[k])
		field.mark_walkable(poly)
	field.finish()
	return field


## Marks the cells whose centers fall in a polygon (world x, z), grown by a
## little so narrow paths aren't lost. Gaps across walls stay closed.
func mark_walkable(poly: PackedVector2Array) -> void:
	var grown := Geometry2D.offset_polygon(poly, CELL * 0.25)
	if grown.is_empty():
		return
	var shape: PackedVector2Array = grown[0]
	var lo := shape[0]
	var hi := shape[0]
	for p in shape:
		lo = lo.min(p)
		hi = hi.max(p)
	var c0 := _cell_xz(lo).clamp(Vector2i.ZERO, size - Vector2i.ONE)
	var c1 := _cell_xz(hi).clamp(Vector2i.ZERO, size - Vector2i.ONE)
	for z in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			if Geometry2D.is_point_in_polygon(_center(x, z), shape):
				_walkable[z * size.x + x] = 1


## Marks a rectangle of cells walkable (world x, z), for tests.
func mark_walkable_rect(r: Rect2) -> void:
	var c0 := _cell_xz(r.position)
	var c1 := _cell_xz(r.end - Vector2(0.001, 0.001))
	for z in range(maxi(c0.y, 0), mini(c1.y + 1, size.y)):
		for x in range(maxi(c0.x, 0), mini(c1.x + 1, size.x)):
			_walkable[z * size.x + x] = 1


## Call once the walkable ground is marked: works out the faces beside it and
## the edge's noise.
func finish() -> void:
	var n := size.x * size.y
	_depth.resize(n)
	_depth.fill(BLOCKED)
	var frontier := PackedInt32Array()
	for i in n:
		if _walkable[i] == 1:
			_depth[i] = 0
			frontier.append(i)
	var deepest := ceili(FRONT_REACH / CELL)
	for d in range(1, deepest + 1):
		var next := PackedInt32Array()
		for i in frontier:
			var x := i % size.x
			@warning_ignore("integer_division")
			var z := i / size.x
			for s in 4:
				var nx := x + STEP_X[s]
				var nz := z + STEP_Z[s]
				if nx < 0 or nz < 0 or nx >= size.x or nz >= size.y:
					continue
				var j := nz * size.x + nx
				if _depth[j] == BLOCKED:
					_depth[j] = d
					next.append(j)
		frontier = next

	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.35 * CELL  # blotches a few meters across
	var img := noise.get_image(size.x, size.y, false, false, true)
	img.convert(Image.FORMAT_L8)
	var bytes := img.get_data()
	_noise.resize(n)
	for i in n:
		_noise[i] = bytes[i] / 127.5 - 1.0
	_reach.clear()


## Adds a place color can spread from, snapped to the nearest walkable cell.
## Returns false if there's no walkable ground near it.
func add_source(id: StringName, world: Vector3) -> bool:
	var c := cell_of(world)
	var steps := ceili(SNAP_REACH / CELL)
	var best := -1
	var best_d := INF
	for dz in range(-steps, steps + 1):
		for dx in range(-steps, steps + 1):
			var x := c.x + dx
			var z := c.y + dz
			if x < 0 or z < 0 or x >= size.x or z >= size.y or _walkable[z * size.x + x] != 1:
				continue
			var d := dx * dx + dz * dz
			if d < best_d:
				best_d = d
				best = z * size.x + x
	if best < 0:
		return false
	_sources[id] = best
	return true


func has_source(id: StringName) -> bool:
	return _sources.has(id)


## Paints the color from patches, [{source = place id, radius = meters}].
## Where patches overlap, the stronger color wins.
func paint(patches: Array) -> void:
	_amount.fill(0.0)
	for p: Dictionary in patches:
		if not _sources.has(p.source):
			continue
		var reach := _reach_from(_sources[p.source])
		var radius: float = p.radius
		var wander := ragged * clampf(radius / 12.0, 0.0, 1.0)
		var outer := radius + wander + feather * 0.5
		var cells: PackedInt32Array = reach.cells
		var dist: PackedFloat32Array = reach.dist
		for k in cells.size():
			var d := dist[k]
			if d > outer:
				break
			var i := cells[k]
			var edge := radius + _noise[i] * wander
			var v := clampf((edge - d) / feather + 0.5, 0.0, 1.0)
			if v > _amount[i]:
				_amount[i] = v
	var bytes := PackedByteArray()
	bytes.resize(_amount.size())
	for i in _amount.size():
		bytes[i] = roundi(_amount[i] * 255.0)
	image.set_data(size.x, size.y, false, Image.FORMAT_R8, bytes)


## The color at a world position: 0 for the starting grey, 1 for full color.
func value_at(world: Vector3) -> float:
	var c := cell_of(world)
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
		return 0.0
	return _amount[c.y * size.x + c.x]


func is_walkable(world: Vector3) -> bool:
	var c := cell_of(world)
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y and _walkable[c.y * size.x + c.x] == 1


## The ground the field covers, for the shader: corner x and z, then width and depth.
func rect() -> Vector4:
	return Vector4(origin.x, origin.y, size.x * CELL, size.y * CELL)


func cell_of(world: Vector3) -> Vector2i:
	return _cell_xz(Vector2(world.x, world.z))


func _cell_xz(p: Vector2) -> Vector2i:
	return Vector2i(floori((p.x - origin.x) / CELL), floori((p.y - origin.y) / CELL))


func _center(x: int, z: int) -> Vector2:
	return origin + Vector2(x + 0.5, z + 0.5) * CELL


# Every cell color can reach from `start`, in order of distance along walkable
# ground, out to MAX_REACH. Walkable cells lead anywhere walkable and onto
# the first cell of a face; a face cell leads only deeper into the face, so
# color never travels along or through a wall. Worked out once per place.
func _reach_from(start: int) -> Dictionary:
	if _reach.has(start):
		return _reach[start]
	var limit := int(MAX_REACH / CELL) * 5
	var best := PackedInt32Array()
	best.resize(size.x * size.y)
	best.fill(limit + 1)
	var buckets := []
	buckets.resize(limit + 1)
	for c in buckets.size():
		buckets[c] = []
	var cells := PackedInt32Array()
	var dist := PackedFloat32Array()
	best[start] = 0
	buckets[0].append(start)
	for c in limit + 1:
		for i: int in buckets[c]:
			if best[i] != c:
				continue
			cells.append(i)
			dist.append(c * CELL / 5.0)
			var x := i % size.x
			@warning_ignore("integer_division")
			var z := i / size.x
			var here := _depth[i]
			for s in 8:
				var nx := x + STEP_X[s]
				var nz := z + STEP_Z[s]
				if nx < 0 or nz < 0 or nx >= size.x or nz >= size.y:
					continue
				var j := nz * size.x + nx
				var there := _depth[j]
				if there == BLOCKED or (here == 0 and there > 1) or (here > 0 and there != here + 1):
					continue
				var nc := c + STEP_COST[s]
				if nc < best[j]:
					best[j] = nc
					buckets[nc].append(j)
		buckets[c] = []
	_reach[start] = {cells = cells, dist = dist}
	return _reach[start]
