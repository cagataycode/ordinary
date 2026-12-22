class_name CameraRig
extends Node3D
## Tactical isometric camera: orthographic, follows a target, rotates in steps
## and snaps to the pixel grid so static scenery doesn't shimmer while moving.

@export var target: Node3D
## Shallow enough that building fronts and faces carry the detail (docs/design.md).
@export_range(-89.0, -10.0) var pitch_degrees := -25.0
@export var yaw_degrees := 45.0
@export var rotate_step_degrees := 45.0
@export var rotate_duration := 0.25
## Orthographic heights (world units visible top to bottom), smallest = closest.
## 7.5 puts a 1.6-unit character at about 70 render pixels tall at 640x360;
## the wider levels are for travel.
@export var zoom_levels: Array[float] = [7.5, 10.0, 14.0]
@export var zoom_index := 0
@export var follow_sharpness := 8.0
## Only affects clipping for an orthographic camera.
@export var distance := 50.0

@onready var camera: Camera3D = $Camera3D

var _focus := Vector3.ZERO
var _yaw := 0.0
var _rotate_tween: Tween


func _ready() -> void:
	_yaw = yaw_degrees
	camera.size = zoom_levels[zoom_index]
	if target:
		_focus = target.global_position
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_rotate_left"):
		rotate_by(-1)
	elif event.is_action_pressed("camera_rotate_right"):
		rotate_by(1)
	elif event.is_action_pressed("camera_zoom_in"):
		set_zoom(zoom_index - 1)
	elif event.is_action_pressed("camera_zoom_out"):
		set_zoom(zoom_index + 1)


func _process(delta: float) -> void:
	if target:
		_focus = _focus.lerp(target.global_position, 1.0 - exp(-follow_sharpness * delta))
	_update_camera()


func rotate_by(steps: int) -> void:
	yaw_degrees += steps * rotate_step_degrees
	if _rotate_tween:
		_rotate_tween.kill()
	_rotate_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_rotate_tween.tween_property(self, "_yaw", yaw_degrees, rotate_duration)


func set_zoom(index: int) -> void:
	zoom_index = clampi(index, 0, zoom_levels.size() - 1)
	camera.size = zoom_levels[zoom_index]


func _update_camera() -> void:
	var basis := Basis.from_euler(Vector3(deg_to_rad(pitch_degrees), deg_to_rad(_yaw), 0.0))
	var desired := _focus + basis.z * distance

	# Snap the camera to whole render pixels in its own screen plane.
	var texel := camera.size / get_viewport().get_visible_rect().size.y
	var local := basis.inverse() * desired
	local.x = snappedf(local.x, texel)
	local.y = snappedf(local.y, texel)

	camera.global_transform = Transform3D(basis, basis * local)


## Skip interpolation across a cut in the daily routine.
func snap_to_target() -> void:
	_focus = target.global_position
	_update_camera()
