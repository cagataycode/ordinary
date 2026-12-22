extends CanvasLayer
## Printed street index. No story flags, progress numbers or opening hours.
const Plan = preload("res://scripts/kilnside/plan.gd")
const INK := Color("181929")
const PAPER := Color("f6edd7")
const HONEY := Color("ffc47a")
const MINT := Color("96d5c2")
const MUTED := Color("bcbcca")

signal start(resume: bool)
signal visit(address: String)
signal menu
signal wait_for(minutes: int)
signal home
signal skip
signal replay

var toolbar := Control.new()
var page := Control.new()
var location: Label
var message: Label
var _hint: Label
var _buttons := {}
var _hero := Vector2.ZERO
var _target := Vector2.INF
var _chart: Control
var _generation := 0


func _ready() -> void:
	layer = 24
	for root: Control in [toolbar,page]:
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.size = Vector2(640,360)
		add_child(root)
	location = _text(toolbar,"",Vector2(7,331),11,HONEY)
	message = _text(toolbar,"",Vector2(7,311),10,PAPER)
	_hint = _text(toolbar,"",Vector2(222,332),9,MUTED)
	_button(toolbar,"Map   M",456,331,67,menu.emit)
	_button(toolbar,"Wait",527,331,47,func(): wait_for.emit(30))
	_button(toolbar,"Home",578,331,55,home.emit)
	toolbar.hide()


func _text(root: Node, words: String, at: Vector2, height: int, color: Color) -> Label:
	var label := Label.new()
	label.position = at
	label.text = words
	label.add_theme_font_size_override("font_size",height)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",INK)
	label.add_theme_constant_override("outline_size",3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(label)
	return label


func _button(root: Node, words: String, x: int, y: int, w: int, action: Callable, accent := false) -> Button:
	var btn := Button.new()
	btn.position = Vector2(x,y)
	btn.size = Vector2(w,21)
	btn.text = words
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size",10)
	for state in ["normal","pressed","hover","disabled"]:
		var box := StyleBoxFlat.new()
		var bright: bool = state == "hover" or (accent and state != "disabled")
		box.bg_color = HONEY if bright else Color("262a3df5")
		box.border_color = PAPER if bright else Color("53546a")
		box.set_border_width_all(1)
		box.set_content_margin_all(1)
		btn.add_theme_stylebox_override(state,box)
		var key: String = "font_color" if state == "normal" else "font_"+state+"_color"
		btn.add_theme_color_override(key,INK if bright else PAPER)
	btn.pressed.connect(action)
	root.add_child(btn)
	_buttons[words] = btn
	return btn


func _panel(x: int,y: int,w: int,h: int,c: Color) -> void:
	var rect := ColorRect.new()
	rect.position = Vector2(x,y)
	rect.size = Vector2(w,h)
	rect.color = c
	page.add_child(rect)


func clear() -> void:
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	_buttons.clear()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE


func flash(words: String) -> void:
	_generation += 1
	var current := _generation
	message.text = words
	var expiry := create_tween()
	expiry.tween_interval(4.0)
	expiry.tween_callback(func():
		if _generation == current:
			message.text = "")


func title(saved: ConfigFile, ready: bool) -> void:
	clear()
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel(0,0,640,360,Color("14122532"))
	_panel(22,28,241,304,Color("181929ed"))
	_panel(22,28,241,3,HONEY)
	_text(page,"O R D I N A R Y     /     01",Vector2(41,49),10,HONEY)
	_text(page,"Kilnside",Vector2(38,63),38,PAPER)
	_text(page,"Every morning, the same train.\nToday you leave a little earlier.",Vector2(41,128),12,PAPER)
	_text(page,"Walk the streets. Listen for voices.\nCome back another day to see\nwhat changed.",Vector2(41,183),10,MUTED)
	if not ready:
		_text(page,"Opening the street…",Vector2(41,265),11,MINT)
	elif saved:
		var words := "Continue   /   "+GameTime.weekday_name(saved.get_value("day","day"))+" "+GameTime.format(saved.get_value("day","minute"))
		_button(page,words,41,249,201,func(): start.emit(true),true)
		_button(page,"New game",41,278,201,confirm_new.bind(saved))
	else:
		_button(page,"Leave home     ↵",41,260,201,func(): start.emit(false),true)
	_text(page,"Pottery Row     •     Kilnside Halt",Vector2(41,305),9,MINT)


func confirm_new(saved: ConfigFile) -> void:
	clear()
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel(163,110,314,133,INK)
	_text(page,"Replace your saved day?",Vector2(181,129),16,PAPER)
	_text(page,"Your current Kilnside story will be lost.",Vector2(181,159),11,MUTED)
	_button(page,"Keep it",182,195,126,func(): title(saved,true))
	_button(page,"Start again",328,195,126,func(): start.emit(false))


func scene_card(words: String) -> void:
	clear()
	_text(page,words,Vector2(21,309),17,PAPER)
	_button(page,"Skip   ↵",549,313,72,skip.emit)


func finish() -> void:
	clear()
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel(0,0,640,360,Color("18192945"))
	_panel(0,256,640,104,Color("181929f2"))
	_text(page,"O R D I N A R Y      /      K I L N S I D E",Vector2(29,270),10,HONEY)
	_text(page,"The End",Vector2(27,290),27,PAPER)
	_button(page,"Watch again",394,292,104,replay.emit)
	_button(page,"Title screen",507,292,106,func(): get_tree().reload_current_scene())


func update_hud(position3: Vector3, talking: bool) -> void:
	location.text = Plan.NAMES[Plan.district(position3)]
	_hint.text = "Enter to continue   •   1–3 to choose   •   Walk away" if talking else ""
	for child in toolbar.get_children():
		if child is Button:
			child.visible = not talking


func show_map(pos: Vector3) -> void:
	clear()
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel(0,0,640,360,Color("141622fa"))
	_text(page,"Kilnside",Vector2(17,7),20,PAPER)
	_text(page,Clock.describe(),Vector2(137,15),11,HONEY)
	_button(page,"Close   M",545,11,78,menu.emit)
	_hero = Vector2(pos.x,pos.z)
	_target = Vector2.INF
	_chart = Control.new()
	_chart.position = Vector2(17,47)
	_chart.size = Vector2(270,246)
	_chart.mouse_filter = Control.MOUSE_FILTER_STOP
	page.add_child(_chart)
	_chart.draw.connect(_draw_map)
	_chart.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var point: Vector2 = (event.position-Vector2(140,113))/1.85
			var nearest := "home"
			for section: Dictionary in Plan.STOPS:
				for id: String in section.values():
					if point.distance_to(Plan.PLACES[id]) < point.distance_to(Plan.PLACES[nearest]):
						nearest = id
			visit.emit(nearest))
	for i in 4:
		var x := 299+165*(i%2)
		var y := 43+128*floori(i/2.0)
		_text(page,Plan.NAMES[i],Vector2(x,y),10,MINT)
		var j := 0
		for title_text: String in Plan.STOPS[i]:
			var id: String = Plan.STOPS[i][title_text]
			var btn := _button(page,title_text,x+79*(j%2),y+22+25*floori(j/2.0),77,visit.emit.bind(id))
			btn.mouse_entered.connect(_mark.bind(id))
			btn.mouse_exited.connect(_mark.bind(""))
			j += 1
	_text(page,"Choose a place to walk there.  •  Gold is you.",Vector2(17,294),9,HONEY)
	_text(page,"Click to walk or talk.   Enter to read.   … to stay.",Vector2(299,292),10,PAPER)
	_text(page,"Q / E turn   •   Wheel zooms   •   Tab highlights",Vector2(299,308),10,MUTED)
	_text(page,"Wait",Vector2(17,326),11,MINT)
	for i in 3:
		_button(page,["+15 min","+1 hour","+3 hours"][i],54+69*i,323,65,wait_for.emit.bind([15,60,180][i]))
	_button(page,"Home",264,323,67,home.emit)
	_text(page,"Sleep from 18:00   •   Changes settle overnight",Vector2(347,326),10,HONEY)


func _mark(id: String) -> void:
	_target = Plan.PLACES.get(id,Vector2.INF)
	_chart.queue_redraw()


func _map(p: Vector2) -> Vector2:
	return (Vector2(140,113)+p*1.85).round()


func _draw_map() -> void:
	var c := _chart
	c.draw_rect(Rect2(0,0,270,246),Color("2c4a60"))
	c.draw_rect(Rect2(14,9,241,221),Color("6f665e"))
	c.draw_rect(Rect2(17,10,153,85),Color("755049"))
	c.draw_rect(Rect2(16,139,92,91),Color("47665c"))
	c.draw_rect(Rect2(109,139,146,91),Color("53546a"))
	for i in 3:
		c.draw_line(Vector2(15,3+i*3),Vector2(256,3+i*3),INK,1)
	for r in Plan.ROADS:
		var size := Vector2(r[2],r[3])*1.85
		c.draw_rect(Rect2(_map(Vector2(r[0],r[1]))-size/2,size),Color("cabba2"))
	for pair in [[-19,-29,"TERRACES"],[21,-18,"HALT"],[-17,7,"KILN ROAD"],[-37,45,"BASIN"],[11,29,"SQUARE"]]:
		c.draw_string(ThemeDB.fallback_font,_map(Vector2(pair[0],pair[1]))-Vector2(24,0),pair[2],HORIZONTAL_ALIGNMENT_CENTER,55,9,INK if pair[1]==7 else PAPER)
	for group: Dictionary in Plan.STOPS:
		for id in group.values():
			c.draw_circle(_map(Plan.PLACES[id]),2.5,PAPER)
	c.draw_circle(_map(_hero),5,INK)
	c.draw_circle(_map(_hero),3.6,HONEY)
	if _target != Vector2.INF:
		c.draw_arc(_map(_target),7,0,TAU,20,MINT,2)
