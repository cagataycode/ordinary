class_name PixelScreen
extends RefCounted
## Two grids share the screen. The world is drawn at 1280x720 render pixels
## (project.godot) and doubled on a 2560x1440 monitor. The interface is laid
## out on its own 640x360 grid, so each of its layers is scaled up to match.

const UI_SIZE := Vector2(640, 360)
const UI_SCALE := 2.0


## Call once from each interface layer's _ready.
static func fit(layer: CanvasLayer) -> void:
	layer.scale = Vector2.ONE * UI_SCALE


## Where a point in the world is on the interface's grid.
static func from_world(cam: Camera3D, point: Vector3) -> Vector2:
	return cam.unproject_position(point) / UI_SCALE
