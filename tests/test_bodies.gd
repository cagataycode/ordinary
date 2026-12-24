extends "res://tests/test_case.gd"
## Every resident's body matches their portrait: same skin and coat, and the
## bones and proportions the shared clips need.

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


func test_forearms_keep_their_length_on_every_build() -> void:
	for file in DirAccess.get_files_at("res://scenes/characters"):
		if not file.ends_with(".tscn"):
			continue
		var body := (load("res://scenes/characters/" + file) as PackedScene).instantiate()
		if body is CharacterModel and file != "mannequin.tscn":
			var skeleton := body.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
			var at := func(bone: String) -> Vector3: return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
			var upper: float = (at.call("LeftUpperArm") as Vector3).distance_to(at.call("LeftLowerArm"))
			var lower: float = (at.call("LeftLowerArm") as Vector3).distance_to(at.call("LeftHand"))
			check(absf(lower / upper - 0.9) < 0.03, "%s: forearm %.2f of the upper arm" % [file, lower / upper])
		body.free()


func test_kneeling_to_fix_something_loops() -> void:
	var hero := (load("res://scenes/characters/hero.tscn") as PackedScene).instantiate() as CharacterModel
	var clips := CharacterModel._shared_clips(hero.clip_sources)
	check(clips.has_animation(&"Fixing"), "the kneeling part is its own clip")
	check_eq(clips.get_animation(&"Fixing").loop_mode, Animation.LOOP_PINGPONG, "it loops")
	hero.free()
