class_name TalkUI
extends CanvasLayer
## What a conversation puts on screen (docs/design.md#dialogue): a speech
## bubble over the speaker's head, a trait's voice beside the hero, up to
## three options beside the hero with "…" last, and, for now, stage
## directions over the person they're about. Nothing shows as a subtitle at
## the bottom of the screen.
##
## It also shows passing bubbles: lines overheard from across the street
## (StoryCue.line), which need no answer and nothing to move them on.
##
## It only shows things and reports input; SituationSpot decides what to say.
## The bubble moves on with a click on it, Enter or Space; options are picked
## with a click, their number key, or up/down and Enter.

## Stage directions stand in for animation that doesn't exist yet. Turn off
## once the residents act them out.
@export var show_directions := true
## Moves bubbles on by itself (the setting in docs/design.md#dialogue).
@export var auto_advance := false
## Seconds per character when auto-advancing, and the least per bubble.
@export var auto_seconds_per_char := 0.06
@export var auto_min_seconds := 1.6

const FONT_SIZE := 12
const BLUE := Color("2a4660")
const INK := Color("141b2e")
const PAPER := Color("fff1cf")
const GOLD := Color("ffc165")
const MINT := Color("89dfc6")
const HEAD := 1.95  # Meters above a person's feet the bubble's tail points at.
const MARGIN := 4.0
const TOP := 36.0  # Kept clear at the top of the screen for the money and the bag.

var _bubble: PanelContainer
var _bubble_label: Label
var _name := Label.new()
var _portrait := preload("res://scripts/ui/portrait.gd").new()
var can_leave := false
var _bubble_anchor: Node3D
var _voice: Label
var _choices: VBoxContainer
var _choice_anchor: Node3D
## The person the hero is talking to: options and voices go on the hero's
## other side, so they never cover them.
var other: Node3D
var _direction: Label
var _direction_anchor: Node3D
var _passing := {}  # anchor (Node3D) -> PanelContainer
var _root: Control
var _advanced := false
var _choice := -1
var _focus := 0
var _auto_left := 0.0


func _enter_tree() -> void:
	add_to_group(&"talk_ui")


func _ready() -> void:
	layer = 10
	PixelScreen.fit(self)
	var theme := Theme.new()
	theme.default_font_size = FONT_SIZE
	var root := Control.new()
	_root = root
	root.size = PixelScreen.UI_SIZE
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	add_child(root)

	_bubble = PanelContainer.new()
	var speech := _box(PAPER,INK)
	speech.set_content_margin_all(6)
	speech.shadow_color = Color("10192a66")
	speech.shadow_size = 3
	_bubble.add_theme_stylebox_override(&"panel",speech)
	_bubble.gui_input.connect(_on_bubble_input)
	_bubble.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bubble.draw.connect(func():
		var at := Vector2(floorf(_bubble.size.x/2),_bubble.size.y)
		for j in 6:
			_bubble.draw_rect(Rect2(at+Vector2(j-6,j-1),Vector2(12-j*2,1)),INK)
			_bubble.draw_rect(Rect2(at+Vector2(j-5,j-1),Vector2(10-j*2,1)),PAPER))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.add_child(row)
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_portrait)
	var lines := VBoxContainer.new()
	lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation",1)
	row.add_child(lines)
	_name.add_theme_font_size_override("font_size",10)
	_name.add_theme_color_override("font_color",Color("923e29"))
	lines.add_child(_name)
	_bubble_label = Label.new()
	_bubble_label.add_theme_color_override(&"font_color", INK)
	lines.add_child(_bubble_label)
	root.add_child(_bubble)

	_voice = Label.new()
	_voice.add_theme_color_override(&"font_color", Color(0.98, 0.86, 0.55))
	_voice.add_theme_color_override(&"font_outline_color", Color(0.08, 0.07, 0.12))
	_voice.add_theme_constant_override(&"outline_size", 3)
	_voice.autowrap_mode = TextServer.AUTOWRAP_WORD
	_voice.custom_minimum_size = Vector2(150, 0)
	root.add_child(_voice)

	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override(&"separation", 2)
	root.add_child(_choices)

	_direction = Label.new()
	_direction.mouse_filter = Control.MOUSE_FILTER_STOP
	_direction.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_advanced = true
			_direction.accept_event())
	_direction.add_theme_color_override(&"font_color", Color(0.78, 0.78, 0.84))
	_direction.add_theme_color_override(&"font_outline_color", Color(0.05, 0.05, 0.08))
	_direction.add_theme_constant_override(&"outline_size", 3)
	_direction.autowrap_mode = TextServer.AUTOWRAP_WORD
	_direction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_direction.custom_minimum_size = Vector2(282, 0)
	_direction.add_theme_stylebox_override("normal",_box(Color("141b2eed"),Color("c49357")))
	_direction.add_theme_color_override("font_color",PAPER)
	_direction.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	root.add_child(_direction)
	clear()


## Shows one bubble over a person. Empty text hides it.
func say(anchor: Node3D, text: String) -> void:
	_bubble_anchor = anchor
	if anchor:
		var resident := anchor as CharacterModel
		_portrait.subject = String(resident.story_id) if resident else "hero"
		_portrait._tick = 0.0
		_portrait.queue_redraw()
		var s := Stories.book.state_of(resident.story_id) if resident else null
		_name.text = s.story.resident.to_upper() if s else "YOU"
	_bubble_label.text = text
	_bubble.visible = anchor != null and not text.is_empty()
	_bubble.reset_size()
	_advanced = false
	_auto_left = maxf(auto_min_seconds, text.length() * auto_seconds_per_char)
	_place()


## A stage direction over the person it's about, in brackets, or "" to clear
## it. Moves on like a bubble.
func direct(anchor: Node3D, text: String) -> void:
	_direction_anchor = anchor
	_direction.text = text if show_directions and not text.is_empty() else ""
	_direction.visible = show_directions and anchor != null and not text.is_empty()
	_direction.reset_size()
	_advanced = not show_directions
	_auto_left = maxf(auto_min_seconds, text.length() * auto_seconds_per_char * 0.6)
	_place()


## A passing bubble over a person: a line overheard, with no answer and
## nothing to move it on. Empty text takes it down.
func overhear(anchor: Node3D, text: String) -> void:
	var b: PanelContainer = _passing.get(anchor)
	if text.is_empty():
		if b:
			b.queue_free()
			_passing.erase(anchor)
		return
	if not b:
		b = PanelContainer.new()
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_theme_stylebox_override(&"panel", _box(Color(0.96, 0.94, 0.88, 0.85), Color(0.12, 0.1, 0.14, 0.85)))
		var l := Label.new()
		l.add_theme_color_override(&"font_color", Color(0.12, 0.1, 0.14))
		b.add_child(l)
		_root.add_child(b)
		_passing[anchor] = b
	b.set_meta(&"text", text)
	(b.get_child(0) as Label).text = text
	b.reset_size()
	_place()


## The passing bubbles on screen now, for tests.
func overheard() -> PackedStringArray:
	var out := PackedStringArray()
	for b: PanelContainer in _passing.values():
		if b.visible:
			out.append(b.get_meta(&"text"))
	return out


## Where the passing bubbles are on screen, so captions can keep out of them.
func passing_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for b: PanelContainer in _passing.values():
		if b.visible:
			out.append(b.get_rect())
	return out


## A trait's line beside the hero: "SPIRIT: Stay a minute." Empty hides it.
func voice(anchor: Node3D, trait_name: String, text: String) -> void:
	_choice_anchor = anchor
	_voice.text = "" if text.is_empty() else "%s: %s" % [trait_name.to_upper(), text]
	_voice.visible = not text.is_empty()
	_place()


func show_choices(anchor: Node3D, labels: PackedStringArray) -> void:
	_choice_anchor = anchor
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	for i in labels.size():
		var b := Button.new()
		b.text = " %d     %s" % [i + 1, labels[i]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_stylebox_override(&"normal", _box(Color("121b2ef5"),Color("3c566a")))
		b.add_theme_stylebox_override(&"hover", _box(BLUE,GOLD))
		b.add_theme_color_override(&"font_color", MINT if i == labels.size()-1 else PAPER)
		b.add_theme_color_override(&"font_hover_color", GOLD)
		b.custom_minimum_size = Vector2(220,24)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func() -> void: _choice = i)
		_choices.add_child(b)
	_choices.visible = not labels.is_empty()
	_choice = -1
	_focus = -1
	_place()


func clear() -> void:
	say(null, "")
	direct(null, "")
	voice(null, "", "")
	show_choices(null, PackedStringArray())


## True once, after the player moves the current bubble on.
func take_advance() -> bool:
	var was := _advanced
	_advanced = false
	return was


## The option picked since show_choices(), once, or -1.
func take_choice() -> int:
	var was := _choice
	_choice = -1
	return was


func is_showing() -> bool:
	return _bubble.visible or _direction.visible or _choices.visible


func _process(delta: float) -> void:
	_place()
	if auto_advance and (_bubble.visible or _direction.visible) and not _choices.visible:
		_auto_left -= delta
		if _auto_left <= 0.0:
			_advanced = true


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo:
		return
	if _choices.visible:
		var n := _choices.get_child_count()
		if key.keycode >= KEY_1 and key.keycode < KEY_1 + n:
			_choice = key.keycode - KEY_1
		elif key.keycode == KEY_UP:
			_focus = n-1 if _focus < 0 else posmod(_focus - 1, n)
			_highlight()
		elif key.keycode == KEY_DOWN:
			_focus = posmod(_focus + 1, n)
			_highlight()
		elif key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			if _focus < 0:
				_focus = 0
				_highlight()
			else:
				_choice = _focus
		else:
			return
		get_viewport().set_input_as_handled()
	elif (_bubble.visible or _direction.visible) and key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_advanced = true
		get_viewport().set_input_as_handled()


func _on_bubble_input(event: InputEvent) -> void:
	var b := event as InputEventMouseButton
	if b and b.pressed and b.button_index == MOUSE_BUTTON_LEFT:
		_advanced = true
		_bubble.accept_event()


func _highlight() -> void:
	for i in _choices.get_child_count():
		var b := _choices.get_child(i) as Button
		var active := i == _focus
		b.add_theme_stylebox_override(&"normal",_box(BLUE if active else INK,GOLD if active else BLUE))
		b.add_theme_color_override(&"font_color",GOLD if active else PAPER)


func _place() -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var screen := PixelScreen.UI_SIZE
	if _bubble.visible and is_instance_valid(_bubble_anchor):
		_over_head(_bubble, _bubble_anchor, cam, screen)
	if _direction.visible and is_instance_valid(_direction_anchor):
		_over_head(_direction, _direction_anchor, cam, screen)
	for anchor: Node3D in _passing.keys():
		var b: PanelContainer = _passing[anchor]
		# A conversation's bubble over the same person takes its place.
		b.visible = is_instance_valid(anchor) and anchor.is_visible_in_tree() \
				and not is_showing()
		if b.visible:
			# Off screen, it holds on to the edge and points toward them.
			var head := PixelScreen.from_world(cam, anchor.global_position + Vector3.UP * HEAD)
			(b.get_child(0) as Label).text = Captions.edge_text(b.get_meta(&"text"), head, screen)
			_over_head(b, anchor, cam, screen)
	if is_instance_valid(_choice_anchor):
		var at := PixelScreen.from_world(cam, _choice_anchor.global_position + Vector3.UP * 1.2)
		var left := is_instance_valid(other) and \
				PixelScreen.from_world(cam, other.global_position + Vector3.UP * 1.2).x > at.x
		# Keep the faces clear even when the camera rotates into the two-shot.
		if _voice.visible:
			var vs := _voice.get_combined_minimum_size()
			_voice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_voice.position = Vector2(at.x-vs.x/2,36).clamp(Vector2(8,8),screen-vs).round()
		if _choices.visible:
			var cs := _choices.get_combined_minimum_size()
			_choices.size = cs
			var x := at.x - cs.x * (0.78 if left else 0.22)
			_choices.position = Vector2(clampf(x,12,screen.x-cs.x-12),screen.y-cs.y-36).round()


# Puts a control over a person's head, kept on screen.
func _over_head(c: Control, anchor: Node3D, cam: Camera3D, screen: Vector2) -> void:
	var head := PixelScreen.from_world(cam, anchor.global_position + Vector3.UP * HEAD)
	var size := c.get_combined_minimum_size()
	c.size = size
	var p := head - Vector2(size.x / 2.0, size.y + 4.0)
	c.position = p.clamp(Vector2(MARGIN, TOP), screen - size - Vector2(MARGIN, MARGIN)).round()


static func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1)
	s.set_content_margin_all(3)
	s.content_margin_left = 5
	s.content_margin_right = 5
	return s
