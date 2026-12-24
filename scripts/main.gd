extends Node3D
## Wires the level together: bakes navigation and turns the mouse into the
## hero's orders, point and click (docs/plan.md#movement):
## - click the ground to walk there, double-click to hurry;
## - click a person to walk up to them, a seat to sit on it, the hero's front
##   door to go home (and sleep, from 18:00);
## - press and hold on the hero to wait (the clock runs fast) until let go;
## - Space stops;
## - hold Tab, the right mouse button or the left shoulder button to outline
##   everyone the hero can talk to within HIGHLIGHT_RANGE (the highlight key,
##   docs/design.md#dialogue). The outline pass draws it.

const WORLD_LAYER := 1
## How close, in render pixels, a click must land to the hero, a seat or the door.
const PICK_RADIUS := 28.0
## A person is clicked anywhere on their body: within this many meters of the
## line from their feet to the top of their head, and never less than
## PERSON_MIN_PIXELS, so they stay easy to hit when zoomed out.
const PERSON_HEIGHT := 1.7
const PERSON_HALF_WIDTH := 0.35
const PERSON_MIN_PIXELS := 16.0
## Held this long on the hero, a press becomes waiting.
const WAIT_HOLD := 0.35
## Meters from the hero the highlight key reaches.
const HIGHLIGHT_RANGE := 15.0

@onready var level: NavigationRegion3D = $Level
@onready var player: Player = $Player
@onready var camera_rig: CameraRig = $CameraRig
@onready var click_marker: Node3D = $ClickMarker
@onready var routine: HeroRoutine = $HeroRoutine

var _press_on_hero := -1.0  # Seconds the button has been held on the hero; -1 if not.


func _ready() -> void:
	click_marker.visible = false
	player.destination_reached.connect(func() -> void: click_marker.visible = false)
	# Generated geometry builds its meshes a frame after entering the tree,
	# so bake once it exists.
	await get_tree().process_frame
	await get_tree().physics_frame
	level.bake_navigation_mesh(true)


func _process(delta: float) -> void:
	var p := player.global_position
	var reach := HIGHLIGHT_RANGE if Input.is_action_pressed(&"highlight") else 0.0
	RenderingServer.global_shader_parameter_set(&"highlight", Vector4(p.x, p.y, p.z, reach))
	if _press_on_hero >= 0.0:
		_press_on_hero += delta
		if _press_on_hero >= WAIT_HOLD and not Clock.waiting:
			player.stop()
			Clock.waiting = true


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_click(button.position, button.double_click)
		else:
			_release()
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_SPACE:
		player.stop()
		click_marker.visible = false
		get_viewport().set_input_as_handled()


func _click(at: Vector2, double: bool) -> void:
	Clock.waiting = false
	if _screen_distance(player, at) < PICK_RADIUS:
		_press_on_hero = 0.0
		return
	var person := _pick_person(at)
	if person:
		click_marker.visible = false
		player.walk_to(person, 1.2, double)
		return
	var home := routine.place(HeroRoutine.HOME)
	if home and _screen_distance(home, at, 1.0) < PICK_RADIUS * 1.5:
		click_marker.visible = false
		routine.go_home()
		return
	var seat := _pick_seat(at)
	if seat:
		click_marker.visible = false
		player.sit_at(seat)
		return
	var hit := pick_world(at)
	if not hit.is_empty():
		move_player_to(hit.position, double)


func _release() -> void:
	_press_on_hero = -1.0
	Clock.waiting = false


func move_player_to(point: Vector3, hurry := false) -> void:
	player.move_to(point, hurry)
	click_marker.global_position = point + Vector3.UP * 0.05
	click_marker.visible = true


## Raycast from the camera through a screen position (render-resolution pixels).
func pick_world(screen_pos: Vector2) -> Dictionary:
	var cam := camera_rig.camera
	var from := cam.project_ray_origin(screen_pos)
	var to := from + cam.project_ray_normal(screen_pos) * 500.0
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(query)


# The nearest visible person (a named resident) under the click, anywhere on
# their body.
func _pick_person(at: Vector2) -> Node3D:
	var cam := camera_rig.camera
	var pixels_per_meter := get_viewport().get_visible_rect().size.y / cam.size
	var best: Node3D = null
	var best_d := maxf(PERSON_HALF_WIDTH * pixels_per_meter, PERSON_MIN_PIXELS)
	for person: Node3D in get_tree().get_nodes_in_group(&"residents"):
		if not person.is_visible_in_tree():
			continue
		var feet := person.global_position
		var head := feet + Vector3.UP * PERSON_HEIGHT
		if cam.is_position_behind(feet) or cam.is_position_behind(head):
			continue
		var d := at.distance_to(Geometry2D.get_closest_point_to_segment(
				at, cam.unproject_position(feet), cam.unproject_position(head)))
		if d < best_d:
			best_d = d
			best = person
	return best


func _pick_seat(at: Vector2) -> Node3D:
	for seat: Node3D in get_tree().get_nodes_in_group(&"seats"):
		if _screen_distance(seat, at, 0.4) < PICK_RADIUS * 1.5:
			return seat
	return null


# Screen distance from a click to a body's middle, about 0.9 m up.
func _screen_distance(node: Node3D, at: Vector2, height := 0.9) -> float:
	var cam := camera_rig.camera
	var p := node.global_position + Vector3.UP * height
	if cam.is_position_behind(p):
		return INF
	return cam.unproject_position(p).distance_to(at)
