class_name Captions
extends CanvasLayer
## Sound captions (docs/plan.md, "Captions for sound cues"): what an object
## can be heard doing nearby, in words, for players who can't hear it.
## Noticing sounds is core to the game, so the caption carries the same news
## as the sound and no more.
##
## Only objects get captions; people get speech bubbles (docs/design.md#dialogue).
## A caption sits over its source in the world. When the source is off
## screen, it holds on to the nearest edge with an arrow pointing toward it.
## Captions step out of the way of passing bubbles (TalkUI.overhear) and of
## each other.

## Off: no captions (a setting, once there's a settings screen).
@export var enabled := true

const FONT_SIZE := 9
const ABOVE := 0.3  # Meters above the source the caption sits.
const MARGIN := 4.0

var _root: Control
var _lines := {}  # source (Node3D) -> Label
var _talk: TalkUI


func _enter_tree() -> void:
	add_to_group(&"captions")


func _ready() -> void:
	layer = 9
	var theme := Theme.new()
	theme.default_font_size = FONT_SIZE
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = theme
	add_child(_root)


## Shows a source's caption over it until hide_caption(source).
func show_caption(source: Node3D, text: String) -> void:
	var label: Label = _lines.get(source)
	if not label:
		label = Label.new()
		label.add_theme_color_override(&"font_color", Color(0.86, 0.86, 0.92))
		label.add_theme_color_override(&"font_outline_color", Color(0.05, 0.05, 0.08))
		label.add_theme_constant_override(&"outline_size", 3)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_root.add_child(label)
		_lines[source] = label
	label.set_meta(&"text", "[%s]" % text)


func hide_caption(source: Node3D) -> void:
	var label: Label = _lines.get(source)
	if label:
		label.queue_free()
		_lines.erase(source)


## The captions on screen now, for tests.
func shown() -> PackedStringArray:
	var out := PackedStringArray()
	for label: Label in _lines.values():
		if label.visible:
			out.append(label.text)
	return out


## Where a source's caption is on screen, for tests (Vector2.INF if none).
func position_of(source: Node3D) -> Vector2:
	var label: Label = _lines.get(source)
	return label.position + label.size / 2.0 if label and label.visible else Vector2.INF


func _process(_delta: float) -> void:
	if not _talk:
		_talk = get_tree().get_first_node_in_group(&"talk_ui") as TalkUI
	var cam := get_viewport().get_camera_3d()
	var screen := get_viewport().get_visible_rect().size
	var taken: Array[Rect2] = _talk.passing_rects() if _talk else []
	for source: Node3D in _lines.keys():
		var label: Label = _lines[source]
		label.visible = enabled and (not _talk or not _talk.is_showing()) and cam != null and is_instance_valid(source)
		if not label.visible:
			continue
		var at := cam.unproject_position(source.global_position + Vector3.UP * ABOVE)
		label.text = edge_text(label.get_meta(&"text"), at, screen)
		var size := label.get_combined_minimum_size()
		label.size = size
		var lo := Vector2(MARGIN, TalkUI.TOP)
		var hi := screen - size - Vector2(MARGIN, MARGIN)
		var p := (at.clamp(Vector2.ZERO, screen) - size / 2.0).clamp(lo, hi)
		label.position = _clear_of(Rect2(p, size), taken, lo, hi).round()
		taken.append(Rect2(label.position, size))


## The text with an arrow on the side the point is off screen, if it is.
static func edge_text(text: String, at: Vector2, screen: Vector2) -> String:
	if at.x < 0.0:
		return "< " + text
	if at.x > screen.x:
		return text + " >"
	if at.y < 0.0:
		return "^ " + text
	if at.y > screen.y:
		return text + " v"
	return text


# Where the rect goes so it overlaps nothing taken: moved sideways off what it
# hits, on the side its source is (so it stays by its object rather than
# under a person's bubble), or, with no room there, just below it.
static func _clear_of(r: Rect2, taken: Array[Rect2], lo: Vector2, hi: Vector2) -> Vector2:
	for i in taken.size() + 1:
		var hit := false
		for t in taken:
			if not r.grow(1.0).intersects(t):
				continue
			hit = true
			var left := r.get_center().x < t.get_center().x
			var x := t.position.x - r.size.x - 3.0 if left else t.end.x + 3.0
			if x >= lo.x and x <= hi.x:
				r.position.x = x
			else:
				r.position.y = t.end.y + 2.0 if t.end.y + 2.0 <= hi.y else t.position.y - r.size.y - 2.0
			break
		if not hit:
			break
	return r.position.clamp(lo, hi)
