class_name HeroRoutine
extends CanvasLayer
## The hero's own day (docs/design.md#days-and-time), around the free time:
## - Waking at home: on weekdays the routine from 6:00 to 6:30, which a click
##   or a key skips; at weekends a lie-in until nine.
## - The 8:20 train: wherever the hero is, they catch it. A situation still
##   running ends as a walk-away. Work passes as a short time-lapse, and the
##   hero steps off at the Halt at 17:30.
## - From 8:00 to the train, the hero keeps glancing at their watch. They
##   also glance when they start waiting and when the clock jumps after a
##   situation.
## - Timeless mode (Stories.timeless) skips the waking card and the train.
## - Sleep: walk to the front door from 18:00 (go_home). At 3:00 the Clock
##   sends them to bed wherever they are.
##
## Stand-ins until the art exists: the home and the Halt are Place markers
## in the street block (ids `home` and `halt`), the routine and the work
## time-lapse are a fade with a line of text, and the watch glance shows the
## time over the hero's head instead of a clip.

@export var player: Player
## Off in the test scenes that reuse main.tscn (scenes/tests/), so the hero
## stays where the scene puts them and no card covers the shot.
@export var enabled := true
## The chapter owns the opening and the last morning.
var manual_start := false
var suspended := false
signal returned_from_work

const HOME := &"home"
const HALT := &"halt"
## Seconds the work time-lapse holds the screen.
const WORK_SECONDS := 2.5
## In-game minutes between glances while the train is near.
const WATCH_EVERY := 5
## Seconds a glance stays up.
const GLANCE_SECONDS := 1.4
const FADE := 0.4

var _gone_day := -1  # The weekday the hero last caught the train.
var _last_glance := -1000
var _was_waiting := false
var _going_home := false
var _card: ColorRect
var _card_label: Label
var _railway := preload("res://scripts/ui/railway.gd").new()
var _watch: Label
var _glance_left := 0.0
var _skip := false
var _busy := false  # A card is up.


func _ready() -> void:
	layer = 20
	_build_ui()
	if not enabled:
		_card.visible = false
		set_process(false)
		set_process_input(false)
		return
	Clock.minute_passed.connect(_on_minute)
	Clock.jumped.connect(func(_from: int, _to: int) -> void: _glance())
	Clock.day_started.connect(func(day: int) -> void:
		_going_home = false
		_last_glance = -1000
		wake.call_deferred(day))
	player.destination_reached.connect(_on_arrived)
	# The first morning: the game starts at waking.
	if not manual_start:
		wake.call_deferred(Clock.day)


## Walks the hero to their front door; from 18:00 they go in and sleep.
func go_home() -> void:
	var home := place(HOME)
	if not home:
		return
	_going_home = true
	var to := home.global_position - player.global_position
	if Vector2(to.x, to.z).length() < 1.0:
		player.stop()
		_on_arrived()
		return
	player.move_to(home.global_position, true)
	player.planned_stop = home.global_position


## Turns off every routine under `root` before it enters the tree.
static func disable_all(root: Node) -> void:
	for node in root.find_children("*", "", true, false):
		if node is HeroRoutine:
			node.enabled = false


func is_busy() -> bool:
	return _busy


func place(id: StringName) -> Node3D:
	for p: Place in get_tree().get_nodes_in_group(&"places"):
		if p.id == id:
			return p
	return null


func _put_hero(id: StringName) -> void:
	var at := place(id)
	if at:
		player.stop()
		player.global_position = at.global_position + Vector3.UP * 0.05


func _on_arrived() -> void:
	if not _going_home:
		return
	_going_home = false
	if GameTime.can_sleep(Clock.minute) and player.global_position.distance_to(place(HOME).global_position) < 1.0:
		_sleep()


func _sleep() -> void:
	_busy = true
	_railway.travelling = false
	_railway.time = 0.0
	Clock.hold(&"sleep")
	await _fade_to("")
	Clock.release(&"sleep")
	Clock.sleep()  # day_started puts the hero back out in the morning.


func wake(day: int) -> void:
	if suspended:
		_card.visible = false
		_busy = false
		return
	if day != Clock.day or Stories.timeless:
		return
	_busy = true
	_railway.travelling = false
	_railway.time = 0.0
	_card.visible = true
	_card.modulate.a = 1.0
	_put_hero(HOME)
	if GameTime.hero_phase(day, Clock.minute) == GameTime.HeroPhase.MORNING:
		# The routine runs fast until 6:30, unless skipped.
		_card_label.text = "%s." % GameTime.weekday_name(day)
		_skip = false
		Clock.waiting = true
		while Clock.minute < GameTime.OUT_OF_DOOR and not _skip:
			await get_tree().process_frame
		Clock.waiting = false
		if Clock.minute < GameTime.OUT_OF_DOOR:
			Clock.advance(GameTime.OUT_OF_DOOR - Clock.minute)
		_put_hero(HOME)
	else:
		_card_label.text = "%s." % GameTime.weekday_name(day)
		await get_tree().create_timer(1.2).timeout
	await _fade_from()


func _on_minute(minute: int) -> void:
	if suspended or Stories.timeless:
		return
	if GameTime.train_due(Clock.day, minute) and _gone_day != Clock.day:
		_catch_train()
	elif GameTime.checks_watch(Clock.day, minute) and minute - _last_glance >= WATCH_EVERY:
		_glance()


func _catch_train() -> void:
	_gone_day = Clock.day
	_busy = true
	Clock.waiting = false
	Clock.hold(&"work")
	_going_home = false
	for spot: SituationSpot in get_tree().get_nodes_in_group(&"situation_spots"):
		spot.abandon()
	_railway.travelling = true
	_railway.time = 0.0
	_skip = false
	await _fade_to("The 8:20.")
	player.stop()
	Clock.set_time(Clock.day, GameTime.TRAIN_BACK)
	while _railway.time < WORK_SECONDS and not _skip:
		await get_tree().process_frame
	_put_hero(HALT)
	Clock.release(&"work")
	returned_from_work.emit()
	_card_label.text = ""
	await _fade_from()


## A short ride: fades to a line of text, sets the hero down, fades back.
func trip(text: String, to: Vector3, minutes: int) -> void:
	_busy = true
	_railway.visible = false
	Clock.hold(&"trip")
	await _fade_to(text)
	player.stop()
	player.global_position = to + Vector3.UP * 0.05
	player.show()
	await get_tree().create_timer(1.1).timeout
	Clock.release(&"trip")
	Clock.advance(minutes)
	await _fade_from()
	_railway.visible = true


func _glance() -> void:
	if _busy or not player:
		return
	_last_glance = Clock.minute
	_watch.text = GameTime.format(Clock.minute)
	_watch.visible = true
	_glance_left = GLANCE_SECONDS


func _process(delta: float) -> void:
	if Clock.waiting and not _was_waiting:
		_glance()
	_was_waiting = Clock.waiting
	if _watch.visible:
		_glance_left -= delta
		var cam := get_viewport().get_camera_3d()
		if _glance_left <= 0.0 or not cam:
			_watch.visible = false
		else:
			var head := PixelScreen.from_world(cam, player.global_position + Vector3.UP * 2.0)
			_watch.position = (head - _watch.get_combined_minimum_size() / 2.0 - Vector2(0, 6)).round()


func _fade_to(text: String) -> void:
	_card.visible = true
	_card_label.text = text
	var t := create_tween()
	t.tween_property(_card, ^"modulate:a", 1.0, FADE).from(0.0)
	await t.finished


func _fade_from() -> void:
	var t := create_tween()
	t.tween_property(_card, ^"modulate:a", 0.0, FADE)
	await t.finished
	_card.visible = false
	_busy = false


func _build_ui() -> void:
	PixelScreen.fit(self)
	var theme := Theme.new()
	theme.default_font_size = 9
	_card = ColorRect.new()
	_card.color = Color(0.04, 0.035, 0.06)
	_card.size = PixelScreen.UI_SIZE
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.theme = theme
	_card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_skip = true)
	add_child(_card)
	_card.add_child(_railway)
	_card_label = Label.new()
	_card_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card_label.offset_top = 143
	_card_label.add_theme_font_size_override(&"font_size",24)
	_card_label.add_theme_color_override(&"font_color",Color("fff0ce"))
	_card.add_child(_card_label)
	_card.visible = false

	_watch = Label.new()
	_watch.theme = theme
	_watch.add_theme_color_override(&"font_color", Color(0.98, 0.86, 0.55))
	_watch.add_theme_color_override(&"font_outline_color", Color(0.08, 0.07, 0.12))
	_watch.add_theme_constant_override(&"outline_size", 3)
	_watch.visible = false
	add_child(_watch)


func _input(event: InputEvent) -> void:
	if _card.visible and event is InputEventKey and event.pressed and not event.echo \
			and event.keycode not in [KEY_F1, KEY_F]:
		_skip = true
		get_viewport().set_input_as_handled()
