extends SceneTree
## Sets up a library character or animation file (glTF/FBX) for Godot's
## humanoid retargeting, so every character and every animation shares one set
## of bone names (SkeletonProfileHumanoid: "Hips", "Spine", "LeftUpperArm"...).
##
## It writes <file>.bone_map.tres from a naming table and points the file's
## import at that BoneMap and at tools/art/kit_import.gd (palette materials).
## Run it once per file, then reimport:
##   godot --headless --path . -s res://tools/art/library_import.gd -- \
##       <res://path/model.glb> [naming] [skeleton node path]
##   godot --headless --path . --import
##
## It also turns on the import's silhouette fix, which straightens every rest
## pose to the profile's T-pose. Bodies with different rest poses (our
## arms-down rig, the library's T-pose) can then share one set of clips.
##
## naming: "ue" (Unreal mannequin names, used by Quaternius's universal rig) or
## "rig" (our own, from tools/art/make_character.py).
## skeleton node path: where the Skeleton3D sits in the imported scene
## (default Armature/Skeleton3D).

const SIDES := {"Left": "l", "Right": "r"}
const FINGERS := {"Index": "index", "Middle": "middle", "Ring": "ring", "Little": "pinky"}
const FINGER_JOINTS := {"Proximal": "01", "Intermediate": "02", "Distal": "03"}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("library_import: give the model's res:// path")
		quit(1)
		return
	var model: String = args[0]
	var naming: String = args[1] if args.size() > 1 else "ue"
	var skeleton_path: String = args[2] if args.size() > 2 else "Armature/Skeleton3D"
	quit(_setup(model, naming, skeleton_path))


func _setup(model: String, naming: String, skeleton_path: String) -> int:
	var table := _table(naming)
	if table.is_empty():
		push_error("library_import: unknown naming '%s'" % naming)
		return 1
	var bones := _skeleton_bones(model, skeleton_path)
	if bones.is_empty():
		return 1

	var bone_map := BoneMap.new()
	bone_map.profile = SkeletonProfileHumanoid.new()
	var missing: PackedStringArray = []
	for i in bone_map.profile.bone_size:
		var profile_bone := bone_map.profile.get_bone_name(i)
		var source: String = table.get(String(profile_bone), "")
		if source in bones:
			bone_map.set_skeleton_bone_name(profile_bone, source)
		elif bone_map.profile.is_required(i):
			missing.append("%s (%s)" % [profile_bone, source])
	if not missing.is_empty():
		push_error("library_import: required bones not found: %s" % ", ".join(missing))
		return 1

	var map_path := model.get_basename() + ".bone_map.tres"
	var err := ResourceSaver.save(bone_map, map_path)
	if err != OK:
		push_error("library_import: can't save %s (%s)" % [map_path, error_string(err)])
		return 1

	var import_path := model + ".import"
	var config := ConfigFile.new()
	if config.load(import_path) != OK:
		push_error("library_import: %s missing; run `godot --headless --path . --import` first" % import_path)
		return 1
	config.set_value("params", "import_script/path", "res://tools/art/kit_import.gd")
	var subresources: Dictionary = config.get_value("params", "_subresources", {})
	var nodes: Dictionary = subresources.get("nodes", {})
	nodes["PATH:" + skeleton_path] = {
		"retarget/bone_map": load(map_path),
		"retarget/rest_fixer/fix_silhouette/enable": true,
		# Straighten small bends too (our rig's elbows rest bent about 12 degrees).
		"retarget/rest_fixer/fix_silhouette/threshold": 5.0,
	}
	subresources["nodes"] = nodes
	config.set_value("params", "_subresources", subresources)
	config.save(import_path)
	print("library_import: %s mapped (%d bones); reimport to apply" % [model, bone_map.profile.bone_size])
	return 0


## Bone names as the file has them, read from the file itself rather than its
## import, which may already have renamed them.
func _skeleton_bones(model: String, _skeleton_path: String) -> PackedStringArray:
	var document: GLTFDocument = FBXDocument.new() if model.get_extension().to_lower() == "fbx" else GLTFDocument.new()
	var state: GLTFState = FBXState.new() if document is FBXDocument else GLTFState.new()
	if document.append_from_file(model, state) != OK:
		push_error("library_import: can't read %s" % model)
		return []
	var scene := document.generate_scene(state)
	var names: PackedStringArray = []
	var skeletons := scene.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		push_error("library_import: %s has no skeleton" % model)
	else:
		var skeleton := skeletons.front() as Skeleton3D
		for i in skeleton.get_bone_count():
			names.append(skeleton.get_bone_name(i))
	scene.free()
	return names


## Profile bone name -> the file's bone name.
func _table(naming: String) -> Dictionary:
	if naming == "rig":
		return _rig_table()
	if naming != "ue":
		return {}
	var t := {
		"Root": "root", "Hips": "pelvis", "Spine": "spine_01", "Chest": "spine_02",
		"UpperChest": "spine_03", "Neck": "neck_01", "Head": "Head",
	}
	for side in SIDES:
		var x: String = SIDES[side]
		t[side + "Shoulder"] = "clavicle_" + x
		t[side + "UpperArm"] = "upperarm_" + x
		t[side + "LowerArm"] = "lowerarm_" + x
		t[side + "Hand"] = "hand_" + x
		t[side + "UpperLeg"] = "thigh_" + x
		t[side + "LowerLeg"] = "calf_" + x
		t[side + "Foot"] = "foot_" + x
		t[side + "Toes"] = "ball_" + x
		t[side + "ThumbMetacarpal"] = "thumb_01_" + x
		t[side + "ThumbProximal"] = "thumb_02_" + x
		t[side + "ThumbDistal"] = "thumb_03_" + x
		for finger in FINGERS:
			for joint in FINGER_JOINTS:
				t[side + finger + joint] = "%s_%s_%s" % [FINGERS[finger], FINGER_JOINTS[joint], x]
	return t


## Our scripted rig (tools/art/make_character.py). No fingers.
func _rig_table() -> Dictionary:
	var t := {
		"Root": "root", "Hips": "hips", "Spine": "spine", "Chest": "chest",
		"UpperChest": "upper_chest", "Neck": "neck", "Head": "head",
	}
	for side in SIDES:
		var x: String = ".L" if side == "Left" else ".R"
		t[side + "Shoulder"] = "clavicle" + x
		t[side + "UpperArm"] = "upper_arm" + x
		t[side + "LowerArm"] = "forearm" + x
		t[side + "Hand"] = "hand" + x
		t[side + "UpperLeg"] = "thigh" + x
		t[side + "LowerLeg"] = "shin" + x
		t[side + "Foot"] = "foot" + x
		t[side + "Toes"] = "toes" + x
	return t
