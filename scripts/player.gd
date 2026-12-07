class_name Player
extends CharacterBody3D
## Click-to-move character driven by a NavigationAgent3D.

signal destination_reached

@export var move_speed := 4.0
@export var turn_sharpness := 14.0

@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var model: Node3D = $Model
@onready var character: CharacterModel = $Model/Character

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _moving := false


func move_to(point: Vector3) -> void:
	agent.target_position = point
	_moving = true


func _physics_process(delta: float) -> void:
	var horizontal := Vector3.ZERO
	if _moving:
		if agent.is_navigation_finished():
			_moving = false
			destination_reached.emit()
		else:
			var to_next := agent.get_next_path_position() - global_position
			to_next.y = 0.0
			if to_next.length() > 0.01:
				var dir := to_next.normalized()
				horizontal = dir * move_speed
				var facing := atan2(dir.x, dir.z)
				model.rotation.y = lerp_angle(model.rotation.y, facing, 1.0 - exp(-turn_sharpness * delta))

	velocity.x = horizontal.x
	velocity.z = horizontal.z
	character.move(horizontal.length())
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
