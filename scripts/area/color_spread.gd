class_name ColorSpread
extends Node
## Paints the neighborhood's color from the stories' patches
## (docs/design.md#color-spreads-from-peoples-places), and hands it to
## everything that shows it: the outline pass's grade (through shader
## globals), every Area's dressing, and the named residents' own color.
##
## It builds its ColorField once the level's navigation mesh is baked, with a
## source at every Place, and repaints each morning after the stories have
## settled. Debug patches and a floor of color everywhere can be added on top
## for testing (the F1 overlay, tools/capture.gd).

## The level whose walkable ground the color spreads along.
@export var level: NavigationRegion3D

var field: ColorField
## Color everywhere, 0 to 1, on top of the map: for debugging and captures.
var color_floor := 0.0:
	set(v):
		color_floor = clampf(v, 0.0, 1.0)
		RenderingServer.global_shader_parameter_set(&"color_floor", color_floor)
		_dress()
## Patches added by hand, [{source, radius}], painted with the stories' own.
var debug_patches: Array[Dictionary] = []

var _texture: ImageTexture
var _debug_places := 0


func _enter_tree() -> void:
	add_to_group(&"color_spread")


func _ready() -> void:
	if level:
		level.bake_finished.connect(_build)
		if level.navigation_mesh and level.navigation_mesh.get_polygon_count() > 0:
			_build()
	Clock.day_started.connect(func(_day: int) -> void: repaint())


## Paints the map from the stories' patches and the debug ones, and passes it on.
func repaint() -> void:
	if not field:
		return
	var patches := Stories.book.patches()
	patches.append_array(debug_patches)
	field.paint(patches)
	_texture.update(field.image)
	_dress()
	_show_residents()


## The color at a world position, 0 to 1, floor included.
func color_at(world: Vector3) -> float:
	var amount := field.value_at(world) if field else 0.0
	return maxf(amount, color_floor)


## Adds a patch at a world position for testing, right away rather than
## overnight. Returns false if there's no walkable ground near it.
func add_debug_patch(world: Vector3, radius: float) -> bool:
	if not field:
		return false
	var id := StringName("debug_%d" % _debug_places)
	if not field.add_source(id, world):
		return false
	_debug_places += 1
	debug_patches.append({source = id, radius = radius})
	repaint()
	return true


func clear_debug_patches() -> void:
	debug_patches.clear()
	repaint()


func _build() -> void:
	field = ColorField.from_navigation(level.navigation_mesh, level.global_transform)
	if not field:
		return
	for place: Place in get_tree().get_nodes_in_group(&"places"):
		if not field.add_source(place.id, place.global_position):
			push_warning("ColorSpread: place %s isn't near walkable ground" % place.id)
	field.paint([])
	_texture = ImageTexture.create_from_image(field.image)
	RenderingServer.global_shader_parameter_set(&"color_map", _texture)
	RenderingServer.global_shader_parameter_set(&"color_map_rect", field.rect())
	repaint()


func _dress() -> void:
	if not is_inside_tree():
		return
	var source := color_at if field else Callable()
	get_tree().call_group(&"areas", &"set_color_source", source)


func _show_residents() -> void:
	for resident: CharacterModel in get_tree().get_nodes_in_group(&"residents"):
		var s := Stories.book.state_of(resident.story_id)
		if s:
			resident.show_story(s.state, s.strain)
