class_name Hud
extends CanvasLayer
## What's always on screen (decided 2026-12-07, docs/design.md#days-and-time):
## the day and the time, and under them the hero's next fixed point (the
## train, when they can go home). Top left, small, in the talk UI's style.
## Below the routine's cards, so a fade covers it.

const FONT_SIZE := 9
const MARGIN := 4.0

var _time: Label
var _plan: Label


func _ready() -> void:
	layer = 5
	var theme := Theme.new()
	theme.default_font_size = FONT_SIZE
	var box := VBoxContainer.new()
	box.theme = theme
	box.position = Vector2(MARGIN, MARGIN)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override(&"separation", 0)
	add_child(box)
	_time = _label(Color(0.98, 0.86, 0.55))
	_plan = _label(Color(0.78, 0.78, 0.84))
	box.add_child(_time)
	box.add_child(_plan)
	_update()


func _process(_delta: float) -> void:
	_update()


## The lines on screen now, for tests.
func lines() -> PackedStringArray:
	return PackedStringArray([_time.text, _plan.text])


func _update() -> void:
	_time.text = Clock.describe()
	_plan.text = GameTime.hero_plan(Clock.day, Clock.minute)
	_plan.visible = not _plan.text.is_empty()


static func _label(color: Color) -> Label:
	var l := Label.new()
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", Color(0.08, 0.07, 0.12))
	l.add_theme_constant_override(&"outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
