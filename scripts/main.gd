extends Node3D
## Wires the sandbox together: bakes navigation, turns clicks into movement.

const WORLD_LAYER := 1

@onready var level: NavigationRegion3D = $Level
@onready var player: Player = $Player
@onready var camera_rig: CameraRig = $CameraRig
@onready var click_marker: Node3D = $ClickMarker


func _ready() -> void:
	click_marker.visible = false
	player.destination_reached.connect(func() -> void: click_marker.visible = false)
	# CSG blockout geometry builds its meshes a frame after entering the tree,
	# so bake once it exists. Real levels can use a navmesh baked in the editor.
	await get_tree().process_frame
	await get_tree().physics_frame
	level.bake_navigation_mesh(true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_action_pressed("move_to"):
		var hit := pick_world(event.position)
		if not hit.is_empty():
			move_player_to(hit.position)


func move_player_to(point: Vector3) -> void:
	player.move_to(point)
	click_marker.global_position = point + Vector3.UP * 0.05
	click_marker.visible = true


## Raycast from the camera through a screen position (render-resolution pixels).
func pick_world(screen_pos: Vector2) -> Dictionary:
	var cam := camera_rig.camera
	var from := cam.project_ray_origin(screen_pos)
	var to := from + cam.project_ray_normal(screen_pos) * 500.0
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(query)
