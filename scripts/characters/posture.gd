@tool
class_name Posture
extends SkeletonModifier3D
## How someone carries themselves, applied on top of whatever clip plays, so a
## slumped person walks, sits and talks slumped too (docs/design.md: traits
## and story states show in posture, never in numbers).
##
## slump: -1 open (chest up, shoulders back and down, head up), 0 as
## animated, 1 slumped (back rounded, shoulders forward, head down).
## stoop: an older body's carriage, 0 upright to 1 stooped (upper back
## rounded, head forward, chin up). The gaze stays level, so age doesn't read
## as a story state, and the two add up: an older resident can be slumped too.
## Bones use SkeletonProfileHumanoid names; see tools/art/library_import.gd.

@export_range(-1.0, 1.0) var slump := 0.0
@export_range(0.0, 1.0) var stoop := 0.0
## Degrees the upper arms are carried out from the body, for heavy builds,
## whose clips would otherwise put the arms through the belly.
@export_range(0.0, 30.0) var arms_out := 0.0

## Per bone, in degrees at full slump and at full openness:
##   x  pitch: the top of the bone tips forward (a bone pointing down swings back)
##   y  turn about the vertical: on the sides, + moves the bone's tip backward
##   z  roll about the forward axis: on the sides, + moves the tip up and out
## Listed for the left side; the right side mirrors it (y and z negated).
## Parents come before children.
const SLUMPED := {
	"Spine": Vector3(6, 0, 0),
	"Chest": Vector3(8, 0, 0),
	"UpperChest": Vector3(8, 0, 0),
	"Neck": Vector3(8, 0, 0),
	"Head": Vector3(16, 0, 0),
	"LeftShoulder": Vector3(0, -14, -5),
	"LeftUpperArm": Vector3(-6, 0, -4),
}
## Arms turn back by the torso's lean, so they hang plumb.
const STOOPED := {
	"Spine": Vector3(2, 0, 0),
	"Chest": Vector3(4, 0, 0),
	"UpperChest": Vector3(9, 0, 0),
	"Neck": Vector3(10, 0, 0),
	"Head": Vector3(-20, 0, 0),
	"LeftShoulder": Vector3(0, -8, 0),
	"LeftUpperArm": Vector3(-13, 0, 0),
}
## Per degree of arms_out.
const ARMS_OUT := {
	"LeftUpperArm": Vector3(0, 0, 1),
}
const OPEN := {
	"Spine": Vector3(-3, 0, 0),
	"Chest": Vector3(-6, 0, 0),
	"UpperChest": Vector3(-6, 0, 0),
	"Neck": Vector3(-3, 0, 0),
	"Head": Vector3(-10, 0, 0),
	"LeftShoulder": Vector3(0, 14, -4),
	"LeftUpperArm": Vector3(4, 0, 9),
}

## A body without one of these bones gives its turn to the next bone down.
const FALLBACK := {"UpperChest": "Chest", "Neck": "Head"}

## [bone, slumped, open, stooped, per degree of arms out], parents first.
var _bones: Array = []
## Skeleton-space axes: x = the character's left (pitch axis), y = up, z = forward.
var _axes := Basis.IDENTITY


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null or (is_zero_approx(slump) and is_zero_approx(stoop) and is_zero_approx(arms_out)):
		return
	if _bones.is_empty():
		_setup(skeleton)
	var table := 1 if slump > 0.0 else 2
	for entry: Array in _bones:
		var bone: int = entry[0]
		var degrees: Vector3 = entry[table] * absf(slump) + entry[3] * stoop + entry[4] * arms_out
		var turn := Quaternion(_axes.x, deg_to_rad(degrees.x)) \
				* Quaternion(_axes.y, deg_to_rad(degrees.y)) \
				* Quaternion(_axes.z, deg_to_rad(degrees.z))
		# Rotate the bone in skeleton space about its own joint: in the parent's
		# frame that is parent⁻¹ · turn · parent, before the bone's own rotation.
		var parent := skeleton.get_bone_parent(bone)
		var parent_rot := Quaternion.IDENTITY
		if parent >= 0:
			parent_rot = skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
		var local := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, (parent_rot.inverse() * turn * parent_rot) * local)


func _setup(skeleton: Skeleton3D) -> void:
	# Forward is where the toes point in the rest pose.
	var forward := Vector3.BACK
	var foot := skeleton.find_bone("LeftFoot")
	var toes := skeleton.find_bone("LeftToes")
	if foot >= 0 and toes >= 0:
		var along := skeleton.get_bone_global_rest(toes).origin - skeleton.get_bone_global_rest(foot).origin
		along.y = 0.0
		if along.length() > 0.001:
			forward = along.normalized()
	_axes = Basis(Vector3.UP.cross(forward), Vector3.UP, forward)
	var by_bone := {}
	var names := {}  # every table's bones, parents first
	for table: Dictionary in [SLUMPED, OPEN, STOOPED, ARMS_OUT]:
		for bone_name: String in table:
			names[bone_name] = true
	var sides: Array[String] = ["", "Left", "Right"]
	for side in sides:
		for bone_name: String in names:
			var is_left := bone_name.begins_with("Left")
			if (side == "") != (not is_left):
				continue
			var actual := bone_name if side != "Right" else "Right" + bone_name.trim_prefix("Left")
			var bone := skeleton.find_bone(actual)
			if bone < 0 and FALLBACK.has(actual):
				bone = skeleton.find_bone(FALLBACK[actual])
			if bone < 0:
				continue
			var mirror := Vector3(1, -1, -1) if side == "Right" else Vector3.ONE
			var degrees: Array[Vector3] = [
				SLUMPED.get(bone_name, Vector3.ZERO) * mirror,
				OPEN.get(bone_name, Vector3.ZERO) * mirror,
				STOOPED.get(bone_name, Vector3.ZERO) * mirror,
				ARMS_OUT.get(bone_name, Vector3.ZERO) * mirror,
			]
			if not by_bone.has(bone):
				by_bone[bone] = [bone, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
				_bones.append(by_bone[bone])
			for i in 4:
				by_bone[bone][i + 1] += degrees[i]
