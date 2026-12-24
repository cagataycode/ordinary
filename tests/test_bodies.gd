extends "res://tests/test_case.gd"
## Every resident's body matches their portrait: same skin and coat, and the
## bones the shared clips move.

const Portrait = preload("res://scripts/ui/portrait.gd")
const Plan = preload("res://scripts/kilnside/plan.gd")
const BONES := ["Hips", "Chest", "Head", "LeftUpperArm", "RightHand", "LeftUpperLeg", "RightFoot"]


func test_residents_match_their_portraits() -> void:
	for id: String in Portrait.CAST:
		var body := (load("res://scenes/characters/%s.tscn" % id) as PackedScene).instantiate()
		var mesh := body.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
		var worn := PackedStringArray()
		for i in mesh.mesh.get_surface_count():
			worn.append(mesh.mesh.surface_get_material(i).resource_name)
		var spec: Array = Portrait.CAST[id]
		check(worn.has("skin-%d" % spec[0]), "%s has their portrait's skin" % id)
		check(worn.has(spec[2]), "%s wears their portrait's coat" % id)
		var skeleton := body.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
		for bone: String in BONES:
			check(skeleton.find_bone(bone) >= 0, "%s has %s" % [id, bone])
		body.free()


func test_every_resident_has_a_portrait() -> void:
	for id: String in Plan.RESIDENTS:
		check(Portrait.CAST.has(id), "%s has a portrait" % id)
