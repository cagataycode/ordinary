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
## 7.5 is for the title and close work. 10, the everyday view, puts a 1.6-unit
## character at about 115 render pixels, a seventh of the screen. 14 is for travel.
@export var zoom_levels: Array[float] = [7.5, 10.0, 14.0]
@export var zoom_index := 1
@export var follow_sharpness := 8.0
## Only affects clipping for an orthographic camera.
@export var distance := 50.0

@onready var camera: Camera3D = $Camera3D

var companion: Node3D
var framing := Vector3.ZERO
var _angle := 0.0
var _two_shot := 0.0
var _focus := Vector3.ZERO
var _yaw := 0.0
var _rotate_tween: Tween


func _ready() -> void:
	_yaw = yaw_degrees
	camera.size = zoom_levels[zoom_index]
	if target:
		_focus = target.global_position + framing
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
	if not target:
		return
	var aim := target.global_position + framing
	var near := is_instance_valid(companion) and target.global_position.distance_to(companion.global_position) < 4.0
	var blend := 1.0 - exp(-follow_sharpness * delta)
	var turn := 0.0
	if near:
		var separation := companion.global_position - target.global_position
		var axis := rad_to_deg(atan2(-separation.z,separation.x))
		# Preserve screen direction while opening up a head-on encounter.
		var gap := wrapf(axis - _yaw,-90.0,90.0)
		turn = gap - clampf(gap,-25,25)
		aim = target.global_position + separation*0.5 + Vector3.UP*0.72
	_angle = lerpf(_angle,turn,blend)
	_two_shot = lerpf(_two_shot,1.0 if near else 0.0,blend)
	if _two_shot < 0.001:
		_two_shot = 0.0
		_angle = 0.0
	camera.size = lerpf(zoom_levels[zoom_index],4.7,_two_shot)
	_focus = _focus.lerp(aim,blend)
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
	var basis := Basis.from_euler(Vector3(deg_to_rad(pitch_degrees+8*_two_shot), deg_to_rad(_yaw+_angle), 0.0))
	var desired := _focus + basis.z * distance

	# Snap the camera to whole render pixels in its own screen plane.
	var texel := camera.size / get_viewport().get_visible_rect().size.y
	var local := basis.inverse() * desired
	local.x = snappedf(local.x, texel)
	local.y = snappedf(local.y, texel)

	camera.global_transform = Transform3D(basis, basis * local)


## Skip interpolation across a cut in the daily routine.
func snap_to_target() -> void:
	_focus = target.global_position + framing
	_update_camera()
