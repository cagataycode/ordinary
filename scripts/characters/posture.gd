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
@export_range(-15.0, 30.0) var arms_out := 0.0
## How far the feet are brought in under the hips: 0 as animated, 1 right
## below them. The library's standing clips plant them far apart.
@export_range(0.0, 1.0) var feet_in := 0.0
## How far the feet reach ahead and behind, as a share of the clip's own
## stride. The library's jog is a long run; a slower one takes shorter steps.
@export_range(0.0, 1.0) var stride := 1.0
## Where the hands rest in this clip: "arms" (folded), "ear" (a phone in the
## right hand) or "lap". The clips were made for one body, so on any other the
## hands miss. `hold` eases it in and out, 0 to 1.
var rest_on := &""
var hold := 0.0
## How far the front of the torso is ahead of the shoulders, in metres.
var front := 0.11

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
	if skeleton == null or (is_zero_approx(slump) and is_zero_approx(stoop) and is_zero_approx(arms_out)
			and is_zero_approx(feet_in) and is_equal_approx(stride, 1.0) and is_zero_approx(hold)):
		return
	if _bones.is_empty():
		_setup(skeleton)
	var held := {}
	if hold > 0.0:
		for side: String in ["Left", "Right"]:
			held[side] = skeleton.get_bone_global_pose(skeleton.find_bone(side + "Hand")).basis.get_rotation_quaternion()
	var table := 1 if slump > 0.0 else 2
	for entry: Array in _bones:
		var bone: int = entry[0]
		var degrees: Vector3 = entry[table] * absf(slump) + entry[3] * stoop + entry[4] * arms_out
		var turn := Quaternion(_axes.x, deg_to_rad(degrees.x)) \
				* Quaternion(_axes.y, deg_to_rad(degrees.y)) \
				* Quaternion(_axes.z, deg_to_rad(degrees.z))
		_rotate(skeleton, bone, turn)
	if not is_zero_approx(feet_in):
		_close_stance(skeleton)
	elif stride < 1.0:
		_shorten_stride(skeleton)
	if hold > 0.0:
		_rest_hands(skeleton, held)


# Rotates the bone in skeleton space about its own joint: in the parent's
# frame that is parent⁻¹ · turn · parent, before the bone's own rotation.
func _rotate(skeleton: Skeleton3D, bone: int, turn: Quaternion) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var parent_rot := Quaternion.IDENTITY
	if parent >= 0:
		parent_rot = skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var local := skeleton.get_bone_pose_rotation(bone)
	skeleton.set_bone_pose_rotation(bone, (parent_rot.inverse() * turn * parent_rot) * local)


# Moves both feet toward the hips along the ground, bending each knee to fit,
# and raises the hips by what the straighter legs gain. The feet keep their
# angle to the ground.
func _close_stance(skeleton: Skeleton3D) -> void:
	var legs: Array[Dictionary] = []
	var rise := INF
	for side: String in ["Left", "Right"]:
		var leg := {thigh = skeleton.find_bone(side + "UpperLeg"),
				shin = skeleton.find_bone(side + "LowerLeg"), foot = skeleton.find_bone(side + "Foot")}
		if leg.values().has(-1):
			return
		leg.hip = skeleton.get_bone_global_pose(leg.thigh).origin
		leg.flat = skeleton.get_bone_global_pose(leg.foot).basis.get_rotation_quaternion()
		var reach: Vector3 = skeleton.get_bone_global_pose(leg.foot).origin - leg.hip
		leg.to = Vector3(reach.x * (1.0 - feet_in), reach.y, reach.z * (1.0 - feet_in))
		var across := Vector2(leg.to.x, leg.to.z).length_squared()
		rise = minf(rise, sqrt(maxf(reach.length_squared() - across, 0.0)) + reach.y)
		legs.append(leg)
	for leg in legs:
		leg.to.y -= rise
		var knee := skeleton.get_bone_global_pose(leg.shin).origin
		var upper: Vector3 = knee - leg.hip
		var lower := skeleton.get_bone_global_pose(leg.foot).origin - knee
		var bend := upper.angle_to(lower)
		var a := upper.length()
		var b := lower.length()
		var wanted := acos(clampf((leg.to.length_squared() - a * a - b * b) / (2.0 * a * b), -1.0, 1.0))
		var hinge := upper.cross(lower).normalized() if bend > 0.01 else _axes.x
		_rotate(skeleton, leg.shin, Quaternion(hinge, wanted - bend))
		var now: Vector3 = skeleton.get_bone_global_pose(leg.foot).origin - leg.hip
		_rotate(skeleton, leg.thigh, Quaternion(now.normalized(), leg.to.normalized()))
		var turned := skeleton.get_bone_global_pose(leg.foot).basis.get_rotation_quaternion()
		_rotate(skeleton, leg.foot, leg.flat * turned.inverse())
	var hips := skeleton.find_bone("Hips")
	var parent := skeleton.get_bone_parent(hips)
	var up := Vector3.UP * rise
	if parent >= 0:
		up = skeleton.get_bone_global_pose(parent).basis.inverse() * up
	skeleton.set_bone_pose_position(hips, skeleton.get_bone_pose_position(hips) + up)


# Brings the feet toward the hips fore and aft only, bending the knees to fit.
# The hips keep the clip's own bounce.
func _shorten_stride(skeleton: Skeleton3D) -> void:
	for side: String in ["Left", "Right"]:
		var foot := skeleton.find_bone(side + "Foot")
		if foot < 0:
			return
		var hip := skeleton.get_bone_global_pose(skeleton.find_bone(side + "UpperLeg")).origin
		var pose := skeleton.get_bone_global_pose(foot)
		var knee := skeleton.get_bone_global_pose(skeleton.find_bone(side + "LowerLeg")).origin
		var ahead := (pose.origin - hip).dot(_axes.z)
		_reach(skeleton, side + "UpperLeg", side + "LowerLeg", side + "Foot",
				pose.origin - _axes.z * ahead * (1.0 - stride), knee + _axes.z * 0.2)
		_turn_to(skeleton, foot, pose.basis.get_rotation_quaternion())


# Puts the hands where this body's own chest, ear or legs are.
func _rest_hands(skeleton: Skeleton3D, held: Dictionary) -> void:
	var at := func(bone: String) -> Vector3: return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	var left := _axes.x
	var up := _axes.y
	var ahead := _axes.z
	var middle: Vector3 = (at.call("LeftUpperArm") + at.call("RightUpperArm")) * 0.5
	var arm: float = (at.call("LeftLowerArm") as Vector3).distance_to(at.call("LeftUpperArm"))
	for side: String in ["Left", "Right"]:
		var out := left if side == "Left" else -left
		var shoulder: Vector3 = at.call(side + "UpperArm")
		var hand := skeleton.find_bone(side + "Hand")
		var was: Vector3 = at.call(side + "Hand")
		var elbow: Vector3 = at.call(side + "LowerArm")
		var goal := was
		var facing: Quaternion = held[side]
		match rest_on:
			&"arms":
				# The left forearm lies over the right one, each hand on the other arm.
				var over := side == "Left"
				var half := absf((shoulder - middle).dot(left))
				goal = middle - out * maxf(half - 0.05, 0.0) - up * arm * (0.66 if over else 0.84) \
						+ ahead * (front + (0.07 if over else 0.015))
				elbow = shoulder + out * 0.35 - up + ahead * 0.15
			&"ear":
				if side == "Left":
					continue
				var head: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
				goal = head.origin + out * 0.125 - up * 0.07 + ahead * 0.03
				elbow = shoulder + out * 0.6 - up + ahead * 0.5
			&"lap":
				var hip: Vector3 = at.call(side + "UpperLeg")
				var knee: Vector3 = at.call(side + "LowerLeg")
				# A fuller waist leaves less lap: the hands go nearer the knees.
				goal = hip.lerp(knee, clampf(0.5 + (front - 0.11) * 3.0, 0.5, 0.72)) + up * 0.105
				elbow = shoulder + out * 0.35 - up - ahead * 0.35
		_reach(skeleton, side + "UpperArm", side + "LowerArm", side + "Hand", was.lerp(goal, hold), elbow)
		if rest_on == &"arms":
			# Fingers across the body, the lower hand tucked under the other arm.
			var points := skeleton.get_bone_global_pose(hand).basis.y.normalized()
			var across := (-out + up * 0.12 - ahead * (0.25 if side == "Left" else 0.5)).normalized()
			_rotate(skeleton, hand, Quaternion.IDENTITY.slerp(Quaternion(points, across), hold))
		else:
			_turn_to(skeleton, hand, facing)


# Bends a two-bone limb so its end lands on `goal`, its middle joint toward
# `pole`. Points are in skeleton space.
func _reach(skeleton: Skeleton3D, upper: String, lower: String, tip: String, goal: Vector3, pole: Vector3) -> void:
	var u := skeleton.find_bone(upper)
	var l := skeleton.find_bone(lower)
	var t := skeleton.find_bone(tip)
	var root := skeleton.get_bone_global_pose(u).origin
	var joint := skeleton.get_bone_global_pose(l).origin
	var a := root.distance_to(joint)
	var b := joint.distance_to(skeleton.get_bone_global_pose(t).origin)
	var to := goal - root
	var far := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.002)
	var along := to.normalized()
	var side := (pole - root) - along * (pole - root).dot(along)
	if side.length() < 0.001:
		return
	var cosine := clampf((a * a + far * far - b * b) / (2.0 * a * far), -1.0, 1.0)
	var bent := root + along * a * cosine + side.normalized() * a * sqrt(1.0 - cosine * cosine)
	_rotate(skeleton, u, Quaternion((joint - root).normalized(), (bent - root).normalized()))
	joint = skeleton.get_bone_global_pose(l).origin
	var end := skeleton.get_bone_global_pose(t).origin
	_rotate(skeleton, l, Quaternion((end - joint).normalized(), (root + along * far - joint).normalized()))


# Gives a bone this rotation in skeleton space.
func _turn_to(skeleton: Skeleton3D, bone: int, wanted: Quaternion) -> void:
	_rotate(skeleton, bone, wanted * skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion().inverse())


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
