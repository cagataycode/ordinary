class_name HeadTurn
extends SkeletonModifier3D
## Turns the head (and a little of the neck) toward a point, on top of
## whatever clip plays and after Posture. The hero's only talk hint: they look
## at someone close they can talk to (docs/design.md#dialogue).
##
## Yaw only, so a slumped or stooped head keeps its carriage. A point too far
## behind the body isn't looked at: the head eases back to straight ahead.
## Bones use SkeletonProfileHumanoid names; see tools/art/library_import.gd.

## Where to look, in world space; null to look straight ahead.
var target: Variant = null
## Furthest the head turns from the body's forward, in degrees.
@export var max_degrees := 70.0
## A point further round than this isn't looked at.
@export var give_up_degrees := 110.0
## Share of the turn the neck takes; the head takes the rest.
@export_range(0.0, 1.0) var neck_share := 0.35
## How quickly the turn eases in and out (per second).
@export var sharpness := 6.0

## The turn in degrees now, + to the character's left.
var degrees := 0.0

var _head := -1
var _neck := -1
var _up := Vector3.UP
var _forward := Vector3.BACK
var _ready_bones := false


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if not _ready_bones:
		_setup(skeleton)
	if _head < 0:
		return
	var delta := get_viewport().get_process_delta_time() if is_inside_tree() else 0.0
	var want := _wanted(skeleton)
	degrees = lerpf(degrees, want, 1.0 - exp(-sharpness * delta))
	if absf(degrees) < 0.05:
		return
	var bones := [[_neck, neck_share], [_head, 1.0 - neck_share]] if _neck >= 0 else [[_head, 1.0]]
	for entry: Array in bones:
		var bone: int = entry[0]
		var turn := Quaternion(_up, deg_to_rad(degrees * entry[1]))
		# Rotate in skeleton space about the bone's joint, as Posture does.
		var parent := skeleton.get_bone_parent(bone)
		var parent_rot := Quaternion.IDENTITY
		if parent >= 0:
			parent_rot = skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
		var local := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, (parent_rot.inverse() * turn * parent_rot) * local)


# The turn the target asks for, in degrees, or 0 when there's none or it's
# behind.
func _wanted(skeleton: Skeleton3D) -> float:
	if target == null:
		return 0.0
	var to: Vector3 = skeleton.global_transform.affine_inverse() * (target as Vector3)
	to -= to.dot(_up) * _up
	if to.length() < 0.05:
		return 0.0
	var angle := rad_to_deg(_forward.signed_angle_to(to.normalized(), _up))
	if absf(angle) > give_up_degrees:
		return 0.0
	return clampf(angle, -max_degrees, max_degrees)


func _setup(skeleton: Skeleton3D) -> void:
	_ready_bones = true
	_head = skeleton.find_bone("Head")
	_neck = skeleton.find_bone("Neck")
	# Forward is where the toes point in the rest pose, as in Posture.
	var foot := skeleton.find_bone("LeftFoot")
	var toes := skeleton.find_bone("LeftToes")
	if foot >= 0 and toes >= 0:
		var along := skeleton.get_bone_global_rest(toes).origin - skeleton.get_bone_global_rest(foot).origin
		along.y = 0.0
		if along.length() > 0.001:
			_forward = along.normalized()
