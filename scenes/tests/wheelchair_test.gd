extends Node3D
## Wheelchair users on the street block, for tools/capture.gd: one parked,
## one pushing back and forth (turning on the spot at each end), and a
## standing resident beside them for scale. The player is hidden but placed
## at `view`, so the camera frames them.
## wheelchair_test.tscn: along the pavement.
## crossing_test.tscn: over the junction's east crossing, down one dropped
## kerb and up the other.

@export var chair: PackedScene
@export var riders: Array[PackedScene] = []
@export var standing: PackedScene
## The run, on the ground: there and back, turning on the spot at each end.
@export var from := Vector3(-2.6, 0, 2.9)
@export var to := Vector3(0.8, 0, 2.9)
@export var speed := 0.9
## Degrees per second when turning on the spot.
@export var turn_rate := 120.0
@export var parked_at := Vector3(-3.9, 0, 1.8)
@export var standing_at := Vector3(-3.0, 0, 1.8)
@export var view := Vector3(-3, 0.05, 2)

var _mover: Node3D
var _leg := 0
var _space: PhysicsDirectSpaceState3D


func _enter_tree() -> void:
	HeroRoutine.disable_all(self)


func _ready() -> void:
	for player in find_children("*", "Player", true, false):
		player.get_node("Model").visible = false
		player.global_position = view
	var parked := _spawn(riders[0], parked_at, PI)
	_mover = _spawn(riders[min(1, riders.size() - 1)], from, atan2(to.x - from.x, to.z - from.z))
	var person := standing.instantiate() as Node3D
	add_child(person)
	person.position = standing_at
	person.rotation.y = PI
	await get_tree().physics_frame
	await get_tree().physics_frame
	_space = get_world_3d().direct_space_state
	for node: Node3D in [parked, _mover, person]:
		node.global_position.y = _ground_at(node.global_position)


func _spawn(rider: PackedScene, at: Vector3, facing: float) -> Node3D:
	var node := chair.instantiate() as Wheelchair
	node.rider = rider
	add_child(node)
	node.position = at
	node.rotation.y = facing
	return node


## The height of the ground under a point (pavement, a dropped kerb, road).
func _ground_at(p: Vector3) -> float:
	var origin := Vector3(p.x, 3.0, p.z)
	var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 6.0, 1))
	return hit.position.y if hit else p.y


func _process(delta: float) -> void:
	if _mover == null or _space == null:
		return
	var goal := to if _leg % 2 == 0 else from
	var heading := atan2(goal.x - _mover.global_position.x, goal.z - _mover.global_position.z)
	var diff := wrapf(heading - _mover.rotation.y, -PI, PI)
	if absf(diff) > 0.01:
		_mover.rotation.y += clampf(diff, -deg_to_rad(turn_rate) * delta, deg_to_rad(turn_rate) * delta)
		return
	var gap := goal - _mover.global_position
	gap.y = 0.0
	if gap.length() < speed * delta:
		_mover.global_position = Vector3(goal.x, _mover.global_position.y, goal.z)
		_leg += 1
	else:
		_mover.global_position += gap.normalized() * speed * delta
	_mover.global_position.y = _ground_at(_mover.global_position)
