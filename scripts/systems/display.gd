extends Node
## The game's window. It opens full screen (project.godot); F switches to a
## window and back. Letters are drawn at the size they show, not enlarged.


func _ready() -> void:
	var window := get_window()
	window.oversampling_override = PixelScreen.UI_SCALE
	window.size_changed.connect(_fit)
	_fit()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F:
		toggle_full_screen()
		get_viewport().set_input_as_handled()


func is_full_screen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]


func toggle_full_screen() -> void:
	var window := get_window()
	if is_full_screen():
		window.mode = Window.MODE_WINDOWED
		window.size = window.content_scale_size
		window.move_to_center()
	else:
		window.mode = Window.MODE_FULLSCREEN


# Whole pixels need a screen at least twice the picture (1440p and up), or
# exactly its size. Anything between would leave the picture small in a black
# frame, so there it fills the screen instead.
func _fit() -> void:
	var window := get_window()
	var fit := Vector2(window.size) / Vector2(window.content_scale_size)
	var times := minf(fit.x, fit.y)
	window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER \
			if times >= 2.0 or is_equal_approx(times, 1.0) else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
