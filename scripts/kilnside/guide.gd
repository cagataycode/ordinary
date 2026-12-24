extends CanvasLayer
const Plan = preload("res://scripts/kilnside/plan.gd")
const Notebook = preload("res://scripts/kilnside/notebook.gd")
const Goods = preload("res://scripts/kilnside/goods.gd")
const INK := Color("141b2e")
const PAPER := Color("fff1cf")
const HONEY := Color("ffc165")
const MINT := Color("89dfc6")
const MUTED := Color("c2cade")
const BLUE := Color("2a4660")
const RUST := Color("94412d")
const LINES := Color("c8b99c")
const ROWS := 5

signal start(resume: bool)
signal visit(address: String)
signal menu
signal notes
signal wait_for(minutes: int)
signal later(at: int)
signal train
signal home
signal skip
signal replay
signal quit

var toolbar := Control.new()
var page := Control.new()
var location: Label
var message: Label
var _hint: Label
var _buttons := {}
var _generation := 0
var reading := false
var buildings: Array[Building] = []
## Resident id -> the thing they liked.
var notes_about := {}


func _ready() -> void:
	layer = 24
	PixelScreen.fit(self)
	for root: Control in [toolbar,page]:
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.size = PixelScreen.UI_SIZE
		add_child(root)
	location = _text(toolbar,"",Vector2(12,330),11,PAPER)
	message = _text(toolbar,"",Vector2(12,307),11,HONEY)
	_hint = _text(toolbar,"",Vector2(0,333),10,PAPER)
	_hint.size.x = 640
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(toolbar,"J   Notes",355,326,73,notes.emit,true)
	_button(toolbar,"M   Map",432,326,68,menu.emit)
	_button(toolbar,"Wait",504,326,55,func(): wait_for.emit(30))
	_button(toolbar,"Home",563,326,65,home.emit)
	toolbar.hide()


func _text(root: Node, words: String, at: Vector2, height: int, color: Color, outline := true) -> Label:
	var label := Label.new()
	label.position = at
	label.text = words
	label.add_theme_font_size_override("font_size",height)
	label.add_theme_color_override("font_color",color)
	if outline:
		label.add_theme_color_override("font_outline_color",INK)
		label.add_theme_constant_override("outline_size",3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(label)
	return label


func _button(root: Node, words: String, x: int, y: int, w: int, action: Callable, accent := false, height := 23) -> Button:
	var btn := Button.new()
	btn.position = Vector2(x,y)
	btn.size = Vector2(w,height)
	btn.text = words
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size",10 if height < 22 else (13 if height >= 30 else 11))
	for state in ["normal","pressed","hover","disabled"]:
		var box := StyleBoxFlat.new()
		var bright: bool = state in ["pressed","hover"] or accent
		box.bg_color = (PAPER if accent and state == "hover" else HONEY) if bright else Color("182338f2")
		box.border_color = Color("c87640") if bright else Color("466078")
		box.border_width_bottom = 2 if height > 20 else 1
		box.set_content_margin_all(1)
		btn.add_theme_stylebox_override(state,box)
		var key: String = "font_color" if state == "normal" else "font_"+state+"_color"
		btn.add_theme_color_override(key,INK if bright else PAPER)
	btn.pressed.connect(action)
	root.add_child(btn)
	_buttons[words] = btn
	return btn


func _panel(x: int,y: int,w: int,h: int,c: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = Vector2(x,y)
	rect.size = Vector2(w,h)
	rect.color = c
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(rect)
	return rect


func clear() -> void:
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	_buttons.clear()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reading = false


func flash(words: String) -> void:
	_generation += 1
	var current := _generation
	message.text = words
	var expiry := create_tween()
	expiry.tween_interval(6.0)
	expiry.tween_callback(func():
		if _generation == current:
			message.text = "")


func _masthead(c: Control) -> void:
	for x in range(0,435,3):
		var alpha := 1.0-smoothstep(82,424,x)
		c.draw_rect(Rect2(x,0,3,360),Color(0.048,0.07,0.136,alpha*0.98))
	for i in 8:
		var glyph: Array = SignPainter.FONT["KILNSIDE"[i]]
		for j in 7:
			for k in 5:
				if glyph[j][k] == "#":
					var x := 33+i*35+k*6
					var y := 95+j*7
					c.draw_rect(Rect2(x+2,y+4,7,8),Color("8d4637"))
					c.draw_rect(Rect2(x,y,7,8),PAPER.lerp(HONEY,float(j)/6.0))
	c.draw_rect(Rect2(34,78,59,1),HONEY)
	c.draw_rect(Rect2(237,78,70,1),HONEY)
	for x in [33,304]:
		c.draw_rect(Rect2(x,76,4,5),HONEY)


func title(saved: ConfigFile, ready: bool) -> void:
	clear()
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	var logo := _panel(0,0,640,360,Color.TRANSPARENT)
	logo.draw.connect(_masthead.bind(logo))
	_text(page,"O R D I N A R Y    /    0 1",Vector2(103,69),11,MINT)
	_text(page,"Every morning I take the 8:20.\nToday I left the house too early.",Vector2(35,169),13,PAPER)
	if not ready:
		_text(page,"Opening up…",Vector2(36,245),12,MINT)
	elif saved:
		var words := "Continue     " + GameTime.weekday_name(saved.get_value("day","day"))+"  "+GameTime.format(saved.get_value("day","minute"))
		_button(page,words,35,232,224,func(): start.emit(true),true,31)
		_button(page,"New story",35,270,103,confirm_new.bind(saved))
	else:
		_button(page,"Walk down Kiln Road    ↵",35,236,208,func(): start.emit(false),true,32)
	_text(page,"P O T T E R Y   R O W      /      K I L N S I D E   H A L T",Vector2(36,322),9,MUTED)
	_button(page,"F   Full screen",457,326,97,Display.toggle_full_screen)
	_button(page,"Quit",563,326,65,quit.emit)


func confirm_new(saved: ConfigFile) -> void:
	clear()
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel(0,0,640,360,Color("141b2eb5"))
	_panel(163,110,314,133,INK)
	_text(page,"Replace your saved day?",Vector2(181,129),16,PAPER)
	_text(page,"Your current Kilnside story will be lost.",Vector2(181,159),11,MUTED)
	_button(page,"Keep it",182,195,126,func(): title(saved,true))
	_button(page,"Start again",328,195,126,func(): start.emit(false))


func scene_card(words: String) -> void:
	clear()
	_panel(0,0,640,16,INK)
	_panel(0,317,640,43,INK)
	_text(page,words,Vector2(21,326),14,PAPER)
	_button(page,"Skip   ↵",547,327,76,skip.emit)


func finish() -> void:
	clear()
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel(0,266,640,94,INK)
	_panel(27,267,57,3,HONEY)
	_text(page,"O R D I N A R Y      /      K I L N S I D E",Vector2(27,281),10,MINT)
	_text(page,"The long way home." if Clock.is_weekend() else "I missed the 8:20.",Vector2(26,299),21,PAPER)
	_button(page,"Watch again",394,302,104,replay.emit,true)
	_button(page,"Title screen",507,302,106,func(): get_tree().reload_current_scene())


func update_hud(position3: Vector3, talking: bool) -> void:
	location.text = Plan.NAMES[Plan.district(position3)]
	location.visible = not talking
	message.visible = not talking
	_hint.text = ""
	if talking:
		var talk: TalkUI = get_parent().get_node("TalkUI")
		_hint.text = "1–%d   Choose     •     ↑ ↓   Select     •     Click object to help" % talk._choices.get_child_count() if talk._choices.visible else "Click the line or press Enter"
		if talk.can_leave:
			_hint.text += "     •     Esc   Walk away"
	for child in toolbar.get_children():
		if child is Button or child.get_script():
			child.visible = not talking


func _header(title_text: String) -> void:
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel(0,0,640,360,INK)
	_text(page,title_text,Vector2(16,6),17,PAPER)
	_text(page,Clock.describe(),Vector2(171,10),12,HONEY)
	_button(page,"Save and quit",326,7,92,quit.emit)
	if reading:
		_button(page,"M   Street map",424,7,108,func(): show_map(get_parent().player.position))
	else:
		_button(page,"J   Street notes",424,7,108,notes.emit)
	_button(page,"Close   Esc",538,7,89,menu.emit)


func _footer() -> void:
	_text(page,"Wait",Vector2(15,329),11,MINT)
	for i in 3:
		_button(page,["+15 min","+1 hour","+3 hours"][i],50+67*i,326,63,wait_for.emit.bind([15,60,180][i]))
	_button(page,"Home",255,326,63,home.emit)
	if not Clock.is_weekend() and Clock.minute < GameTime.TRAIN_OUT:
		_button(page,"Take the 8:20   →   17:30",452,326,175,train.emit,true)
	else:
		_text(page,"Sleep from 18:00. Changes settle overnight.",Vector2(362,329),11,HONEY)


func show_map(pos: Vector3) -> void:
	clear()
	_header("Kilnside")
	var chart := preload("res://scripts/kilnside/street_map.gd").new()
	chart.buildings = buildings
	chart.here = Vector2(pos.x,pos.z)
	chart.size = Vector2(640,360)
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(chart)
	for i in Plan.STOPS.size():
		for label: String in Plan.STOPS[i]:
			var id: String = Plan.STOPS[i][label]
			var loc: Vector2 = chart.LABELS[id]
			var w := ceili(ThemeDB.fallback_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x)+10
			var btn := _button(page,label,roundi(loc.x-w*0.5),loc.y-9,w,visit.emit.bind(id),false,18)
			btn.mouse_entered.connect(chart.mark.bind(id))
			btn.mouse_exited.connect(chart.mark.bind(""))
	_button(page,"No. 12",194,85,49,visit.emit.bind("home"),false,18)
	_text(page,"Choose a street to walk there.  Gold marks your position.",Vector2(13,296),10,PAPER)
	_text(page,"WASD   Move    Q / E   Turn    Tab   Names    Enter   Use    B   Bag",Vector2(331,296),10,MINT)
	_footer()


func show_notes(index := 0) -> void:
	clear()
	reading = true
	_header("Street notes")
	_panel(12,39,616,273,Color("e9dec2"))
	_panel(317,39,9,273,Color("cdbf9f"))
	_panel(322,39,3,273,Color("dacbaa"))
	_panel(326,39,302,273,Color("f7ebd0"))
	var visits := Notebook.today()
	var memories := Notebook.remembered()
	_text(page,"On the street",Vector2(25,46),14,RUST,false)
	_text(page,"People I’ve met",Vector2(337,46),14,RUST,false)
	for row in ROWS:
		var n := index*ROWS+row
		var y := 71+row*40
		_panel(25,y-1,281,1,LINES)
		_panel(337,y-1,277,1,LINES)
		if n < visits.size():
			var entry := visits[n]
			var person: StoryState = entry.story
			var now: bool = entry.at == Clock.minute
			var clue := person.story.cue.caption
			if person.last_visit() >= 0:
				clue = person.story.resident + "   /   " + person.situation().title
			_line(clue,25,y+1,209,INK)
			var time := "Until "+GameTime.format(entry.until) if now else GameTime.format(entry.at)
			_line(Notebook.address(entry.place)+"   •   "+time,25,y+18,207,BLUE)
			if now:
				_buttons[entry.place] = _button(page,"Walk",240,y+8,65,visit.emit.bind(entry.place),true)
			else:
				_button(page,"Wait",240,y+8,65,later.emit.bind(entry.at))
		if n < memories.size():
			var s := memories[n]
			var where := "Another day" if not s.can_play(Clock.day) else Notebook.address(s.situation().place)
			if s.is_done():
				where = Notebook.address(s.story.contribution.place if s.story.required else s.story.place)
			if notes_about.has(s.story.id):
				where += "    /    likes "+Goods.title(notes_about[s.story.id]).to_lower()
			_line(s.story.resident+"    /    "+where,337,y+1,278,RUST)
			_line(s.memory if s.memory != "" else s.story.cue.caption,337,y+18,278,INK)
	if visits.is_empty():
		_text(page,"The streets have gone quiet.\nTime to walk home.",Vector2(26,78),11,BLUE,false)
	if memories.is_empty():
		_text(page,"I’ll write down what I hear.",Vector2(338,78),11,BLUE,false)
	if index > 0:
		_button(page,"‹  Back",24,279,63,show_notes.bind(index-1))
	if (index+1)*ROWS < maxi(visits.size(),memories.size()):
		_button(page,"More  ›",548,279,65,show_notes.bind(index+1))
	_text(page,"Return on different days. Visit all four parts of town.",Vector2(176,282),11,BLUE,false)
	_footer()


func _line(words: String,x: int,y: int,width: int,color: Color) -> void:
	var line := _text(page,words,Vector2(x,y),11,color,false)
	line.size.x = width
	line.clip_text = true
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.tooltip_text = words
	line.mouse_filter = Control.MOUSE_FILTER_PASS
