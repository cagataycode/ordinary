class_name Wheelchair
extends Node3D
## A manual wheelchair and the resident in it (docs/plan.md, mobility aids).
## The rider is any character scene (a CharacterModel): it sits with the
## library's seated clip, hips on the chair's Seat marker, and pushes the hand
## rims while the chair moves. Each wheel turns by the ground it covers, so
## nothing slides whatever moves the chair (the player, a path, a cutscene),
## and a turn on the spot turns the two wheels opposite ways.
##
## The chair comes from tools/art/kenney_aid.py: nodes WheelL, WheelR,
## CasterL, CasterR (origin on the hub, axle along X) and Seat. It faces +Z,
## like the characters. Wheels and hands move in steps at the rider's
## anim_fps, like the rest of the body.

## The character in the chair. Ignored if the scene already has one as a child.
@export var rider: PackedScene
@export var seated_clip := "Sitting_Idle"
## Where a push grips and lets go of the rim, in degrees from its top
## (+ is forward). Going backwards, the hands pull the other way.
@export var grab_angle := -40.0
@export var release_angle := 45.0
## Seconds to bring a hand back over the rim for the next push.
@export var recovery := 0.3
## Seconds standing still before the hands go back to the lap.
@export var rest_after := 0.5
## Seconds to move the hands between lap and rims.
@export var hands_blend := 0.25
## The wrist's place when gripping: out from the tyre's side, and beyond the
## tyre's edge (the hand wraps the rim; the wrist is the IK end).
@export var wrist_out := 0.07
@export var wrist_beyond := 0.02
## How far a hand lifts off the rim on its way back.
@export var lift := 0.08

## Pole for each elbow, in the chair's space: behind and out, so the elbows
## bend back like a push, not out like a flap.
const POLE := Vector3(0.5, 0.9, -0.6)
## A hub moving further than this in one frame was placed there, not
## pushed, so the wheels don't spin.
const TELEPORT := 0.5

var _rider: CharacterModel
var _ik: TwoBoneIK3D
var _hands: Array[Hand] = []
var _rollers: Array[Roller] = []
var _step_time := 0.0
var _still_time := 0.0
var _hands_on := 0.0


## One wheel or caster: how far it has turned, from the ground under its hub.
class Roller:
	var node: Node3D
	var radius := 0.3
	var angle := 0.0
	var last_hub := Vector3.ZERO
	var stepped_angle := 0.0


## One hand on a rim.
class Hand:
	var side := 1.0  # +1 left (+X), -1 right
	var wheel: Roller
	var target: Node3D
	var angle := 0.0  # where on the rim, degrees from the top
	var gripping := true
	var from := 0.0
	var to := 0.0
	var t := 0.0


func _ready() -> void:
	_rider = _find_rider()
	if _rider == null and rider:
		_rider = rider.instantiate() as CharacterModel
		add_child(_rider)
	if _rider == null:
		push_error("Wheelchair: no rider")
		return
	_rider.idle_clip = seated_clip
	for roller_name in ["WheelL", "WheelR", "CasterL", "CasterR"]:
		var node := find_child(roller_name, true, false) as Node3D
		if node == null:
			push_error("Wheelchair: no %s in the chair" % roller_name)
			return
		var roller := Roller.new()
		roller.node = node
		roller.radius = _radius_of(node)
		roller.last_hub = node.global_position
		_rollers.append(roller)
	_seat_rider()
	_setup_hands()


func _find_rider() -> CharacterModel:
	for child in get_children():
		if child is CharacterModel:
			return child
	return null


## A wheel's radius from its mesh: half its height.
func _radius_of(node: Node3D) -> float:
	for mesh_node in node.find_children("*", "MeshInstance3D", true, true) + [node]:
		if mesh_node is MeshInstance3D:
			return (mesh_node as MeshInstance3D).get_aabb().size.y * 0.5
	return 0.3


## Puts the rider's hip joints on the Seat marker, in the seated clip's pose.
func _seat_rider() -> void:
	var player := _rider.find_children("*", "AnimationPlayer", true, false).front() as AnimationPlayer
	var skeleton := _rider.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	var seat := find_child("Seat", true, false) as Node3D
	_rider.transform = Transform3D.IDENTITY
	player.play(seated_clip, 0.0)
	player.seek(0.0, true)
	var hips := skeleton.find_bone("Hips")
	var hips_at := skeleton.global_transform * skeleton.get_bone_global_pose(hips).origin
	_rider.global_position += seat.global_position - hips_at


func _setup_hands() -> void:
	var skeleton := _rider.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	_ik = TwoBoneIK3D.new()
	_ik.name = "RimPush"
	_ik.influence = 0.0
	skeleton.add_child(_ik)  # after Posture, so the push goes on top of it
	_ik.setting_count = 2
	for i in 2:
		var hand := Hand.new()
		hand.side = 1.0 if i == 0 else -1.0
		hand.wheel = _rollers[i]
		hand.angle = grab_angle
		hand.target = Node3D.new()
		hand.target.name = "HandTarget" + ("L" if i == 0 else "R")
		add_child(hand.target)
		var pole := Node3D.new()
		pole.name = "ElbowPole" + ("L" if i == 0 else "R")
		pole.position = POLE * Vector3(hand.side, 1, 1)
		add_child(pole)
		var side := "Left" if i == 0 else "Right"
		_ik.set_root_bone_name(i, side + "UpperArm")
		_ik.set_middle_bone_name(i, side + "LowerArm")
		_ik.set_end_bone_name(i, side + "Hand")
		_ik.set_target_node(i, _ik.get_path_to(hand.target))
		_ik.set_pole_node(i, _ik.get_path_to(pole))
		_hands.append(hand)
		_place_hand(hand, 0.0)


## Same interface as CharacterModel: the chair works out its own speed from
## how it moves, so these only exist for callers that drive either.
func move(_speed: float) -> void:
	pass


func idle(_clip := "") -> void:
	pass


func _process(delta: float) -> void:
	if _rider == null or _rollers.is_empty():
		return
	var forward := global_basis.z.normalized()
	var moved := 0.0
	for roller in _rollers:
		var hub := roller.node.global_position
		var travel := (hub - roller.last_hub).dot(forward)
		roller.last_hub = hub
		if absf(travel) > TELEPORT:
			travel = 0.0  # placed, not pushed
		roller.angle += travel / roller.radius
		moved = maxf(moved, absf(travel))
	_still_time = 0.0 if moved > 0.05 * delta else _still_time + delta

	var step := 1.0 / _rider.anim_fps if _rider.anim_fps > 0.0 else 0.0
	_step_time += delta
	if _step_time < step:
		return
	var dt := _step_time if step == 0.0 else floorf(_step_time / step) * step
	_step_time -= dt
	for roller in _rollers:
		roller.node.rotation.x = roller.angle
	var resting := _still_time > rest_after
	_hands_on = move_toward(_hands_on, 0.0 if resting else 1.0, dt / hands_blend)
	_ik.influence = smoothstep(0.0, 1.0, _hands_on)
	for hand in _hands:
		var turned := rad_to_deg(hand.wheel.angle - hand.wheel.stepped_angle)
		if resting:
			hand.angle = grab_angle
			hand.gripping = true
		else:
			_push(hand, turned, dt)
		_place_hand(hand, _lift_of(hand))
	for roller in _rollers:
		roller.stepped_angle = roller.angle


## Moves a hand round the push: gripping, it turns with the rim; past the end
## of the push it lets go and comes back over the top for the next one.
func _push(hand: Hand, turned: float, dt: float) -> void:
	if hand.gripping:
		hand.angle += turned
		if hand.angle > release_angle or hand.angle < grab_angle - 15.0:
			hand.gripping = false
			hand.from = hand.angle
			hand.to = grab_angle if hand.angle > release_angle else release_angle
			hand.t = 0.0
	else:
		hand.t += dt
		var u := clampf(hand.t / recovery, 0.0, 1.0)
		hand.angle = lerpf(hand.from, hand.to, smoothstep(0.0, 1.0, u))
		if u >= 1.0:
			hand.gripping = true


func _lift_of(hand: Hand) -> float:
	if hand.gripping:
		return 0.0
	return sin(PI * clampf(hand.t / recovery, 0.0, 1.0))


func _place_hand(hand: Hand, lifted: float) -> void:
	var hub := to_local(hand.wheel.node.global_position)
	var a := deg_to_rad(hand.angle)
	var r := hand.wheel.radius + wrist_beyond + lift * lifted
	var out := wrist_out + lift * 0.5 * lifted
	hand.target.position = hub + Vector3(hand.side * out, r * cos(a), r * sin(a))
