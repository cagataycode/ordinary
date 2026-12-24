extends CanvasLayer
## Developer overlay, toggled with F1. Shows and changes values the player
## never sees:
## - Color everywhere: a floor of color over the whole map, which drives the
##   grade (shaders/pixel_outline.gdshader) and every Area's dressing.
## - Spread here: a patch of color at the hero's feet, at once instead of
##   overnight. Pressed again in the same spot, it grows to the next story
##   state's size (6, 20, then 50 m). Clear removes them.
## - The Clock, with buttons to jump an hour or sleep.
## - Timeless: residents always out and situations open at any hour, each
##   outcome applied as soon as it ends (Stories.timeless).

## Pressing Spread here this close to the last patch grows it.
const SAME_SPOT := 3.0

var _slider: HSlider
var _label: Label
var _time_label: Label
var _stories_label: Label
var _last_spot := Vector3.INF


func _ready() -> void:
	layer = 100
	PixelScreen.fit(self)
	visible = false
	_build_ui()


func _process(_delta: float) -> void:
	if visible:
		_time_label.text = Clock.describe() + ("" if Clock.is_running() else "  (stopped)") \
				+ ("  (waiting)" if Clock.waiting else "")
		var rows := PackedStringArray()
		for s in Stories.book.all():
			var next := s.situation()
			rows.append("%s: %s, next %s" % [s.story.resident, s.describe(),
					"\"%s\"" % next.title if next else "none"])
		_stories_label.text = "\n".join(rows)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F1:
		visible = not visible
		get_viewport().set_input_as_handled()


func _spread() -> ColorSpread:
	return get_tree().get_first_node_in_group(&"color_spread") as ColorSpread


func _set_floor(value: float) -> void:
	_label.text = "Color everywhere  %.2f" % value
	var spread := _spread()
	if spread:
		spread.color_floor = value


func _spread_here() -> void:
	var spread := _spread()
	var hero := get_tree().current_scene.get_node_or_null(^"Player") as Node3D
	if not spread or not hero:
		return
	var at := hero.global_position
	var sizes := StoryState.PATCH_SIZES.slice(1)
	if not spread.debug_patches.is_empty() and at.distance_to(_last_spot) < SAME_SPOT:
		var last: Dictionary = spread.debug_patches.back()
		var next := sizes.find(last.radius) + 1
		if next > 0 and next < sizes.size():
			last.radius = sizes[next]
			spread.repaint()
		return
	if spread.add_debug_patch(at, sizes[0]):
		_last_spot = at


func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(8, 8)
	add_child(panel)

	var box := VBoxContainer.new()
	panel.add_child(box)

	_label = Label.new()
	_label.text = "Color everywhere  0.00"
	box.add_child(_label)

	_slider = HSlider.new()
	_slider.min_value = 0.0
	_slider.max_value = 1.0
	_slider.step = 0.01
	_slider.custom_minimum_size = Vector2(160, 0)
	_slider.value_changed.connect(_set_floor)
	box.add_child(_slider)

	var spread_row := HBoxContainer.new()
	box.add_child(spread_row)
	var here := Button.new()
	here.text = "Spread here"
	here.pressed.connect(_spread_here)
	spread_row.add_child(here)
	var clear := Button.new()
	clear.text = "Clear"
	clear.pressed.connect(func() -> void:
		var spread := _spread()
		if spread:
			spread.clear_debug_patches()
		_last_spot = Vector3.INF)
	spread_row.add_child(clear)

	_time_label = Label.new()
	box.add_child(_time_label)
	_stories_label = Label.new()
	box.add_child(_stories_label)

	var row := HBoxContainer.new()
	box.add_child(row)
	var hour := Button.new()
	hour.text = "+1 hour"
	hour.pressed.connect(func() -> void: Clock.advance(60))
	row.add_child(hour)
	var sleep := Button.new()
	sleep.text = "Sleep"
	sleep.pressed.connect(func() -> void: Clock.sleep())
	row.add_child(sleep)

	var timeless := CheckBox.new()
	timeless.text = "Timeless (no hours, no train)"
	timeless.button_pressed = Stories.timeless
	timeless.toggled.connect(func(on: bool) -> void: Stories.timeless = on)
	box.add_child(timeless)

	var hint := Label.new()
	hint.text = "F1 to hide"
	box.add_child(hint)
