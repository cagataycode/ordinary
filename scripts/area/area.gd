@tool
class_name Area
extends Node3D
## One of the game's areas (docs/design.md#area-warmth). It holds the area's
## warmth, the number behind the ending, and dresses every Building and Street
## under it from the color at each piece's own spot
## (docs/design.md#color-spreads-from-peoples-places): more lit windows,
## flower boxes and working lamps where color has spread, less litter and
## graffiti.
##
## In the game, ColorSpread hands it the color map (set_color_source), which
## changes overnight. In the editor, and until then, `preview_color` stands in
## everywhere.

## Dressing values at the starting grey (0) and at full color (1). In between,
## values follow a straight line. Each is a share or density that Building and
## Street apply by fixed rank, so a change only adds or removes pieces, never
## reshuffles them. The street never gets colder than the start.
const DRESSING := {
	# Building
	"lit_fraction": [0.25, 0.5],
	"window_boxes": [0.05, 0.4],
	"graffiti": [0.5, 0.0],
	# Street
	"lamps_working": [0.8, 1.0],
	"litter": [3.0, 0.5],
}
const BUILDING_KEYS := ["lit_fraction", "window_boxes", "graffiti"]
const STREET_KEYS := ["lamps_working", "litter"]

## The area's warmth: its required stories' sum (StoryBook.area_warmth),
## -0.67 to 1. It decides the ending and drives what belongs to the whole
## area. It doesn't dress the street.
@export_range(-0.67, 1.0, 0.01) var warmth := 0.0
## Color everywhere, while there's no color map: for the editor.
@export_range(0.0, 1.0, 0.01) var preview_color := 0.0:
	set(v):
		preview_color = clampf(v, 0.0, 1.0)
		_apply()

var _color_at := Callable()


func _enter_tree() -> void:
	add_to_group(&"areas")


func _ready() -> void:
	_apply()


## The dressing value for `key` at a spot with `amount` of color, 0 to 1.
static func dressing(key: String, amount: float) -> float:
	var v: Array = DRESSING[key]
	return lerpf(v[0], v[1], clampf(amount, 0.0, 1.0))


## Dresses each piece from `color_at`, func(world position) -> 0..1.
## An empty Callable goes back to preview_color.
func set_color_source(color_at: Callable) -> void:
	_color_at = color_at
	_apply()


func _apply() -> void:
	if not is_inside_tree():
		return
	var dress := Callable()
	if _color_at.is_valid():
		var color_at := _color_at
		dress = func(key: String, world: Vector3) -> float: return dressing(key, color_at.call(world))
	for node in _dressable(self):
		if not dress.is_valid():
			var keys := BUILDING_KEYS if node is Building else STREET_KEYS
			for key: String in keys:
				var value := dressing(key, preview_color)
				if not is_equal_approx(node.get(key), value):
					node.set(key, value)
		node.set(&"dress_at", dress)


func _dressable(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	for child in node.get_children():
		if child is Building or child is Street:
			out.append(child)
		elif not child is Area:
			out.append_array(_dressable(child))
	return out
