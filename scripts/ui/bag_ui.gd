extends Control
## The bag on screen: money and six slots in the top right corner, the card
## for what's in a slot, a shop's list, and a page to read. It shows things
## and reports what was picked; Amenities decides what happens.
const Goods = preload("res://scripts/kilnside/goods.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const INK := Color("141b2e")
const PAPER := Color("fff1cf")
const HONEY := Color("ffc165")
const MINT := Color("89dfc6")
const MUTED := Color("c2cade")
const SLOT := 22

signal buy(item: StringName)
signal use(slot: int)
signal give(slot: int)
signal drop(slot: int)
## A line of a list was picked (a bus stop, someone to ring).
signal picked(index: int)
signal closed

enum Page { NONE, SHOP, CARD, LIST, READ }
var page := Page.NONE
var bag: Bag
var guide: CanvasLayer
var _money: Label
var _slots: Array[Button] = []
var _panel := Control.new()
var _shop := {}
var _slot := -1
var _receiver := ""
var _rows: Array[Button] = []
var _said: Label
var _tags: Array[Label] = []


func setup(contents: Bag, from: CanvasLayer) -> void:
	bag = contents
	guide = from
	size = PixelScreen.UI_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var strip := Panel.new()
	strip.position = Vector2(640 - 10 - Bag.SLOTS * (SLOT + 1) - 70, 9)
	strip.size = Vector2(68, SLOT)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", _box(Color("141b2ea8"), Color("466078")))
	add_child(strip)
	guide._text(self, "B", strip.position + Vector2(5, 5), 10, MUTED)
	_money = guide._text(self, "", Vector2(400, 12), 13, HONEY)
	_money.size.x = 84
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in Bag.SLOTS:
		var b := Button.new()
		b.position = Vector2(640 - 10 - (Bag.SLOTS - i) * (SLOT + 1), 9)
		b.size = Vector2(SLOT, SLOT)
		b.focus_mode = Control.FOCUS_NONE
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func() -> void: open_card(i))
		add_child(b)
		_slots.append(b)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	bag.changed.connect(refresh)
	refresh()


func refresh() -> void:
	_money.text = Bag.money(bag.pence)
	for i in Bag.SLOTS:
		var b := _slots[i]
		var full := i < bag.items.size()
		b.icon = Icons.of(bag.items[i]) if full else null
		b.tooltip_text = Goods.title(bag.items[i]) if full else ""
		var chosen := page == Page.CARD and i == _slot
		for state in ["normal", "hover", "pressed", "disabled"]:
			var lit: bool = chosen or (full and state == "hover")
			b.add_theme_stylebox_override(state, _box(Color("26344cf2") if full else Color("141b2ea8"), HONEY if lit else Color("466078")))
	if page == Page.SHOP:
		_draw_shop()
	elif page == Page.CARD:
		if _slot >= bag.items.size():
			close()
		else:
			_draw_card()


## The item whose card is open, or &"".
func chosen() -> StringName:
	return bag.items[_slot] if page == Page.CARD and _slot < bag.items.size() else &""


func is_open() -> bool:
	return page != Page.NONE


func close() -> void:
	if page == Page.NONE:
		return
	page = Page.NONE
	_slot = -1
	_clear()
	refresh()
	closed.emit()


func open_shop(shop: Dictionary) -> void:
	page = Page.SHOP
	_shop = shop
	_draw_shop()


## Something the keeper says back, or why a thing can't be bought.
func answer(words: String) -> void:
	if is_instance_valid(_said):
		_said.text = words


## Opens a slot's card. `receiver` is who could be given it, set beforehand
## with receiver().
func open_card(slot: int) -> void:
	if slot < 0 or slot >= bag.items.size() or page in [Page.LIST, Page.READ]:
		return
	page = Page.CARD
	_slot = slot
	refresh()


## The name of whoever is close enough to be given something, or "".
func receiver(who: String) -> void:
	if who == _receiver:
		return
	_receiver = who
	if page == Page.CARD:
		_draw_card()


func open_list(title: String, hello: String, lines: Array[String], cost: String) -> void:
	page = Page.LIST
	_clear()
	var h := 62 + lines.size() * 25
	_sheet(12, 52, 250, h, title, hello)
	for i in lines.size():
		_rows.append(guide._button(_panel, "%d   %s" % [i + 1, lines[i]], 22, 93 + i * 25, 230, picked.emit.bind(i)))
		_rows[-1].alignment = HORIZONTAL_ALIGNMENT_LEFT
	guide._text(_panel, cost + "     •     Esc   Leave", Vector2(22, 52 + h + 3), 10, PAPER)


func open_page(title: String, under: String, lines: Array[String]) -> void:
	page = Page.READ
	_clear()
	var back := ColorRect.new()
	back.position = Vector2(170, 48)
	back.size = Vector2(300, 246)
	back.color = Color("e9dec2")
	_panel.add_child(back)
	guide._text(_panel, title, Vector2(186, 55), 20, INK, false)
	guide._text(_panel, under, Vector2(187, 82), 10, Color("923e29"), false)
	var y := 104
	for line in lines:
		var l: Label = guide._text(_panel, line, Vector2(187, y), 11, INK, false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.size.x = 268
		y += l.get_line_count() * 16 + 9
	_rows.append(guide._button(_panel, "Fold it up", 372, 264, 84, close, true))


## Number keys pick a line, a slot or a thing to buy; Esc closes. True if the
## key was used.
func key(code: Key) -> bool:
	if code == KEY_B:
		if page == Page.NONE:
			open_card(0)
			if page == Page.NONE:
				guide.flash("Nothing in the bag.")
		else:
			close()
		return true
	if page == Page.NONE:
		return false
	var n := code - KEY_1
	if code == KEY_ESCAPE:
		close()
	elif n >= 0 and n < 9:
		match page:
			Page.SHOP:
				if n < _shop.goods.size():
					buy.emit(_shop.goods[n])
			Page.LIST:
				if n < _rows.size():
					picked.emit(n)
			Page.CARD: open_card(n)
	elif code == KEY_G and page == Page.CARD:
		if _receiver != "":
			give.emit(_slot)
	elif code in [KEY_ENTER, KEY_KP_ENTER]:
		if page == Page.CARD and Goods.verb(bag.items[_slot]) != "":
			use.emit(_slot)
		elif page == Page.READ:
			close()
	elif code == KEY_BACKSPACE and page == Page.CARD:
		drop.emit(_slot)
	elif code in [KEY_LEFT, KEY_RIGHT] and page == Page.CARD:
		open_card(posmod(_slot + (1 if code == KEY_RIGHT else -1), bag.items.size()))
	return true


func _clear() -> void:
	for child in _panel.get_children():
		_panel.remove_child(child)
		child.queue_free()
	_rows.clear()


func _sheet(x: int, y: int, w: int, h: int, title: String, hello: String) -> void:
	var back := Panel.new()
	back.position = Vector2(x, y)
	back.size = Vector2(w, h)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	back.add_theme_stylebox_override("panel", _box(Color("141b2ef5"), HONEY))
	_panel.add_child(back)
	guide._text(_panel, title, Vector2(x + 10, y + 5), 14, PAPER)
	_said = guide._text(_panel, hello, Vector2(x + 10, y + 23), 10, MINT)


func _draw_shop() -> void:
	_clear()
	var goods: Array = _shop.goods
	var h := 50 + goods.size() * 25
	var who: String = _shop.keeper
	_sheet(12, 52, 250, h, _shop.title, ("%s:  " % who if who != "" else "") + _shop.hello)
	for i in goods.size():
		var item: StringName = goods[i]
		var price: int = Goods.ITEMS[item].price
		var y := 52 + 43 + i * 25
		var pic := TextureRect.new()
		pic.texture = Icons.of(item)
		pic.position = Vector2(24, y + 5)
		_panel.add_child(pic)
		guide._text(_panel, "%d   %s" % [i + 1, Goods.title(item)], Vector2(42, y + 3), 11, PAPER)
		var can := bag.can_pay(price) and bag.has_room()
		var b: Button = guide._button(_panel, Bag.money(price), 196, y, 56, buy.emit.bind(item))
		b.name = item
		if not can:
			b.modulate = Color(1, 1, 1, 0.45)
		_rows.append(b)
	guide._text(_panel, "1–%d   Buy     •     Esc   Leave" % goods.size(), Vector2(22, 52 + h + 3), 10, PAPER)


func _draw_card() -> void:
	_clear()
	var item := bag.items[_slot]
	const X := 410
	_sheet(X, 38, 220, 70, Goods.title(item), Goods.ITEMS[item].about)
	_said.add_theme_color_override("font_color", MUTED)
	var x := X + 8
	var verb: String = Goods.verb(item)
	if verb != "":
		_rows.append(guide._button(_panel, verb, x, 79, 48, func() -> void: use.emit(_slot), true))
		x += 51
	if _receiver != "":
		var words := "Give to " + _receiver
		var w := ceili(ThemeDB.fallback_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x) + 12
		_rows.append(guide._button(_panel, words, x, 79, mini(w, X + 158 - x), func() -> void: give.emit(_slot), verb == ""))
	_rows.append(guide._button(_panel, "Bin it", X + 164, 79, 48, func() -> void: drop.emit(_slot)))
	guide._text(_panel, "1–6   Look     •     Esc   Close", Vector2(X + 10, 110), 10, PAPER)


static func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1)
	s.set_content_margin_all(2)
	return s


## Small names over things: [world point, words, strong] each. They keep out
## of the bubbles in `taken`.
func tags(all: Array, taken: Array[Rect2] = []) -> void:
	while _tags.size() < all.size():
		var fresh := Label.new()
		fresh.add_theme_font_size_override("font_size", 10)
		fresh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(fresh)
		move_child(fresh, 0)
		_tags.append(fresh)
	var cam := get_viewport().get_camera_3d()
	for i in _tags.size():
		var l := _tags[i]
		l.visible = i < all.size() and cam != null
		if not l.visible:
			continue
		var words: String = all[i][1]
		if l.text != words or l.get_meta(&"strong", null) != all[i][2]:
			l.text = words
			l.set_meta(&"strong", all[i][2])
			l.add_theme_color_override("font_color", HONEY if all[i][2] else PAPER)
			var box := _box(Color("141b2ed8"), HONEY if all[i][2] else Color("466078"))
			box.content_margin_left = 5
			box.content_margin_right = 5
			l.add_theme_stylebox_override("normal", box)
			l.reset_size()
		var at := PixelScreen.from_world(cam, all[i][0]) - Vector2(l.size.x / 2.0, l.size.y)
		var lo := Vector2(4, TalkUI.TOP)
		var hi := PixelScreen.UI_SIZE - l.size - Vector2(4, 40)
		var spot := Rect2(at.clamp(lo, hi), l.size)
		for t in taken:
			if spot.grow(1).intersects(t):
				var over := t.position.y - l.size.y - 3
				spot.position.y = over if over >= lo.y else t.end.y + 3
		l.position = spot.position.round()
