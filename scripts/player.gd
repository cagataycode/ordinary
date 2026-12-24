class_name Player
extends CharacterBody3D
## The hero. Point and click, as in docs/plan.md#movement: walks (or hurries)
## to a point on the navmesh, to a person or to a seat, stops, sits, and plays
## the act a situation asks for. Turns their head toward the nearest person
## they can talk to, the only talk hint (docs/design.md#dialogue).

signal destination_reached
## The hero walked up to someone (walk_to) and got there.
signal reached_person(person: Node3D)

@export var move_speed := 4.0
## Hurrying (a double-click) is this much faster. No sprint, no stamina.
@export var hurry_multiplier := 1.4
@export var turn_sharpness := 14.0
## The hero looks at someone they can talk to within this many meters: a
## little beyond where a situation's opening starts (SituationSpot.start_radius).
@export var look_radius := 4.5

@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var model: Node3D = $Model
@onready var character: CharacterModel = $Model/Character

var hurrying := false
var steering := Vector3.ZERO
# A planned walk can pass right by someone without starting their scene.
var planned_stop := Vector3.INF


func steer(direction: Vector3, hurry: bool) -> void:
	if not direction.is_zero_approx():
		if steering.is_zero_approx():
			stop()
		hurrying = hurry
	elif not steering.is_zero_approx():
		hurrying = false
	steering = direction


var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _moving := false
var _follow: Node3D  # Walking to a person: the target moves with them.
var _follow_distance := 0.0
var _seat: Node3D  # Where the hero sits once they get there.
var _act := &""  # A clip playing in place of idle, e.g. a situation's act.


func _enter_tree() -> void:
	add_to_group(&"hero")


func move_to(point: Vector3, hurry := false) -> void:
	_clear()
	hurrying = hurry
	agent.target_position = point
	_moving = true


## Walks up to someone and stops `distance` meters short of them.
func walk_to(target: Node3D, distance := 1.2, hurry := false) -> void:
	move_to(target.global_position, hurry)
	_follow = target
	_follow_distance = distance


## Walks to a seat (a Node3D whose +Z is the way a sitter faces) and sits.
func sit_at(seat: Node3D) -> void:
	move_to(seat.global_position)
	_seat = seat


func stop() -> void:
	_clear()
	_moving = false
	agent.target_position = global_position


func is_moving() -> bool:
	return _moving or not steering.is_zero_approx()


func is_sitting() -> bool:
	return _act == &"Sitting_Idle"


## Plays a clip in place of standing idle, until the hero moves or stand() is
## called. Empty: plain idle.
func play_act(clip: StringName) -> void:
	_act = clip
	if clip.is_empty():
		character.idle()
	else:
		character.idle(clip)


func stand() -> void:
	if is_sitting():
		global_position += model.global_basis.z * 0.45
	play_act(&"")


## Turns to look at a point, without moving.
func face(point: Vector3) -> void:
	var to := point - global_position
	to.y = 0.0
	if to.length() > 0.01:
		model.rotation.y = atan2(to.x, to.z)


## The nearest person the hero can talk to within `radius` meters, or null.
## Everyone who can be talked to counts alike, whether or not anything is
## happening with them.
func nearest_person(radius: float) -> Node3D:
	var best: Node3D = null
	var best_d := radius
	for person: Node3D in get_tree().get_nodes_in_group(&"residents"):
		if not person.is_visible_in_tree():
			continue
		var d := global_position.distance_to(person.global_position)
		if d < best_d:
			best_d = d
			best = person
	return best


func _process(_delta: float) -> void:
	var person := nearest_person(look_radius)
	if person:
		character.look_toward(person.global_position + Vector3.UP * 1.6)
	else:
		character.look_toward(null)


func _clear() -> void:
	steering = Vector3.ZERO
	planned_stop = Vector3.INF
	if is_sitting():
		stand()
	_act = &""
	_follow = null
	_seat = null
	hurrying = false


func _arrive() -> void:
	planned_stop = Vector3.INF
	_moving = false
	var reached := _follow
	if _follow:
		face(_follow.global_position)
		_follow = null
	if _seat:
		var seat := _seat
		_seat = null
		global_position = Vector3(seat.global_position.x, global_position.y, seat.global_position.z)
		model.global_rotation.y = seat.global_rotation.y
		play_act(&"Sitting_Idle")
	destination_reached.emit()
	if reached and is_instance_valid(reached):
		reached_person.emit(reached)


func _physics_process(delta: float) -> void:
	var horizontal := Vector3.ZERO
	if not steering.is_zero_approx():
		horizontal = steering * (move_speed if hurrying else move_speed * 0.62)
		model.rotation.y = lerp_angle(model.rotation.y, atan2(steering.x, steering.z), 1.0 - exp(-turn_sharpness * delta))
	elif _moving:
		# Re-baking a path each tick can alternate between two equally
		# short corners, especially on the way out of the basin.
		if is_instance_valid(_follow) and agent.target_position.distance_to(_follow.global_position) > 0.15:
			agent.target_position = _follow.global_position
		var close_enough := _follow != null and \
				global_position.distance_to(_follow.global_position) <= _follow_distance
		var near_seat := _seat != null and \
				Vector2(global_position.x - _seat.global_position.x,
						global_position.z - _seat.global_position.z).length() < 0.6
		if close_enough or near_seat or agent.is_navigation_finished():
			_arrive()
		else:
			var to_next := agent.get_next_path_position() - global_position
			to_next.y = 0.0
			if to_next.length() > 0.01:
				var dir := to_next.normalized()
				horizontal = dir * move_speed * (hurry_multiplier if hurrying else 1.0)
				var facing := atan2(dir.x, dir.z)
				model.rotation.y = lerp_angle(model.rotation.y, facing, 1.0 - exp(-turn_sharpness * delta))

	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if horizontal != Vector3.ZERO or _act.is_empty():
		character.move(horizontal.length())
	if is_on_floor() or is_sitting():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta
	if not is_sitting():
		move_and_slide()
