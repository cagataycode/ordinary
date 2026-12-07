class_name MeshKit
extends RefCounted
## Collects quads and boxes by material, then builds one ArrayMesh with a
## surface per material (KitMaterials names). Godot axes: Y up; "front" faces +Z.
##
## Polygons are given counter-clockwise as seen from outside. UVs are either
## world-space (textures repeat in meters, see TILE: 1 texel = 1/48 m) or
## "fill" (the texture covers the face once).

## Meters covered by one repeat of a tiling texture.
const TILE := {
	"brick": Vector2(2, 3), "brick_dark": Vector2(2, 3), "render_cream": Vector2(2, 3),
	"render_grey": Vector2(2, 3), "concrete": Vector2(2, 3), "pavement": Vector2(2, 2),
	"asphalt": Vector2(2, 2), "slate_roof": Vector2(2, 2),
}
const FILL := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]

## Applied to every point; set it to build mirrored or moved parts.
var xf: Callable = func(p: Vector3) -> Vector3: return p

var _surfaces := {}  # material name -> [PackedVector3Array, PackedVector3Array, PackedVector2Array]


## pts: Array of Vector3, CCW from outside. uv: [] for world UVs, FILL, or one Vector2 per point.
func poly(pts: Array, mat: String, uv: Array = []) -> void:
	var p: Array[Vector3] = []
	for v in pts:
		p.append(xf.call(v))
	var n := (p[1] - p[0]).cross(p[p.size() - 1] - p[0]).normalized()
	if uv.is_empty():
		uv = _world_uv(p, n, mat)
	if not _surfaces.has(mat):
		_surfaces[mat] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]
	var s: Array = _surfaces[mat]
	# Godot's front faces wind clockwise: emit the fan reversed.
	for i in range(1, p.size() - 1):
		for k in [0, i + 1, i]:
			s[0].append(p[k])
			s[1].append(n)
			s[2].append(uv[k])


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, mat: String, uv: Array = []) -> void:
	poly([a, b, c, d], mat, uv)


## Axis-aligned box from corner a to corner b. faces overrides a side's material
## (front +Z, back -Z, left -X, right +X, top, bottom); skip leaves sides out.
## A side given a non-tiling texture in `faces` gets fill UVs.
func box(a: Vector3, b: Vector3, mat: String, skip: Array = [], faces: Dictionary = {}) -> void:
	var x0 := minf(a.x, b.x); var x1 := maxf(a.x, b.x)
	var y0 := minf(a.y, b.y); var y1 := maxf(a.y, b.y)
	var z0 := minf(a.z, b.z); var z1 := maxf(a.z, b.z)
	var sides := {
		"front": [Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1)],
		"back": [Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0)],
		"right": [Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1)],
		"left": [Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0)],
		"top": [Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0)],
		"bottom": [Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1)],
	}
	for side: String in sides:
		if side in skip:
			continue
		var m: String = faces.get(side, mat)
		var fill := faces.has(side) and _is_art(m)
		poly(sides[side], m, FILL if fill else [])


## The material names used so far, e.g. to make runtime ones for (signs).
func material_names() -> Array:
	return _surfaces.keys()


func is_empty() -> bool:
	return _surfaces.is_empty()


## overrides: material name -> Material, for materials made at runtime (signs).
func build(overrides: Dictionary = {}) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var names := _surfaces.keys()
	names.sort()
	for mat_name: String in names:
		var s: Array = _surfaces[mat_name]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s[0]
		arrays[Mesh.ARRAY_NORMAL] = s[1]
		arrays[Mesh.ARRAY_TEX_UV] = s[2]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var i := mesh.get_surface_count() - 1
		mesh.surface_set_name(i, mat_name)
		mesh.surface_set_material(i, overrides[mat_name] if overrides.has(mat_name) else KitMaterials.get_material(mat_name))
	return mesh


## Rotates 180 degrees about a vertical axis through (cx, cz): builds a back
## facade with the front facade's code.
static func turned_about(cx: float, cz: float) -> Callable:
	return func(p: Vector3) -> Vector3: return Vector3(2.0 * cx - p.x, p.y, 2.0 * cz - p.z)


static func _is_art(mat: String) -> bool:
	return (mat.begins_with("t_") or mat.begins_with("e_")) and not TILE.has(mat.substr(2)) or mat.begins_with("sign:")


func _world_uv(p: Array[Vector3], n: Vector3, mat: String) -> Array:
	var tile := Vector2.ONE
	if mat.begins_with("t_") or mat.begins_with("e_"):
		tile = TILE.get(mat.substr(2), Vector2.ONE)
	var out := []
	var a := n.abs()
	for v in p:
		var uv: Vector2
		if a.y >= a.x and a.y >= a.z:
			uv = Vector2(v.x, v.z if n.y > 0.0 else -v.z)
		elif a.z >= a.x:
			uv = Vector2(v.x if n.z > 0.0 else -v.x, -v.y)
		else:
			uv = Vector2(-v.z if n.x > 0.0 else v.z, -v.y)
		out.append(uv / tile)
	return out
