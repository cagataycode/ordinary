extends Node3D
## What the hero does with the things in their bag
## (docs/design.md#the-bag-and-money). BagUI shows it and reports what was picked.
const Goods = preload("res://scripts/kilnside/goods.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Notebook = preload("res://scripts/kilnside/notebook.gd")
const Plan = preload("res://scripts/kilnside/plan.gd")
const View = preload("res://scripts/ui/bag_ui.gd")

## What the Echo prints once someone has given something back.
const NEWS := {
	&"edna": "Long table on Clay Street, Sundays. Bring a chair.", &"dev": "The lamps on Pottery Row are lit again.",
	&"kez": "Paintings under the arches. Nobody has owned up.", &"leon": "Every street sign in town is hand-lettered.",
	&"winston": "Laundrette named a warm space. Kettle's on.", &"fiona": "Lyle's is open. Pay what you can till noon.",
	&"gary": "The Saturday market is back.", &"nadia": "Free lifts to the health centre. Ask at the hatch.",
	&"iris": "Music in Kiln Square on Fridays.", &"pete": "Someone has planted up the square.",
	&"ruth": "Library open late on Thursdays.", &"malcolm": "Forms and CVs, free, at the Kilnside Office.",
	&"priya": "The school yard is open after five.", &"hamid": "A greenhouse at St Saggar's.",
	&"callum": "Lights on the lock. Mind the ropes.", &"sofia": "Basin Café opens Sundays.",
}

var bag := Bag.new()
var view := View.new()
var _game: Node
var _hero: Player
var _talk: TalkUI
var _bubbles := {}
var _rng := RandomNumberGenerator.new()


func setup(game: Node) -> void:
	_game = game
	_hero = game.player
	_talk = game.get_node("TalkUI")
	_rng.randomize()
	view.setup(bag, game.guide)
	game.guide.toolbar.add_child(view)
	view.use.connect(_use_item)
	view.drop.connect(func(slot: int) -> void: bag.take(slot))
	view.closed.connect(func() -> void: Clock.release(&"shop"))


# --- every frame ----------------------------------------------------------------------

func update(playing: bool) -> void:
	if not playing:
		view.close()


## A line over someone's head that goes by itself.
func say(who: Node3D, words: String, seconds := 2.8) -> void:
	if words.is_empty():
		return
	_talk.overhear(who, words)
	var token := Time.get_ticks_usec()
	_bubbles[who] = token
	await get_tree().create_timer(seconds).timeout
	if _bubbles.get(who) == token:
		_bubbles.erase(who)
		_talk.overhear(who, "")


func _hold() -> void:
	_hero.stop()
	Clock.hold(&"shop")


# --- the newspaper --------------------------------------------------------------------

## Someone the hero hasn't met, by the sound they make and when.
func rumours() -> Array[String]:
	var lines: Array[String] = []
	for s in Stories.book.all():
		if s.last_visit() >= 0 or s.is_done():
			continue
		var visit := Notebook.next_visit(s)
		if visit:
			var day := "" if visit.day == Clock.day else GameTime.weekday_name(visit.day) + ", "
			var when := "now" if visit.at == Clock.minute and visit.day == Clock.day else "%sfrom %s" % [day, GameTime.format(visit.at)]
			lines.append("%s. %s, %s." % [s.story.cue.caption, Notebook.address(visit.place), when])
	return lines


func _read_paper() -> void:
	var lines: Array[String] = []
	for s in Stories.book.all():
		if s.is_done() and NEWS.has(s.story.id) and lines.size() < 2:
			lines.append(NEWS[s.story.id])
	var heard := rumours()
	for i in mini(4 - lines.size(), heard.size()):
		lines.append(heard[posmod(Clock.day * 3 + i, heard.size())])
	if lines.is_empty():
		lines.append("Nothing to report. The editor calls this progress.")
	_hold()
	view.open_page("Kilnside Echo", "%s   •   heard in town" % GameTime.weekday_name(Clock.day), lines)


# --- the bag --------------------------------------------------------------------------

## Plays a clip on the hero once, then lets them stand.
func act(clip: StringName, seconds := 1.4) -> void:
	_hero.play_act(clip)
	await get_tree().create_timer(seconds).timeout
	if _hero._act == clip:
		_hero.stand()


func _use_item(slot: int) -> void:
	var item := bag.items[slot]
	var verb: String = Goods.verb(item)
	if verb.is_empty():
		return
	view.close()
	if item == &"paper":
		_read_paper()
		return
	if verb != "Read":
		bag.take(slot)
		_game.audio.effect("crunch")
	act(&"Consume" if verb != "Read" else &"Idle_FoldArms", 2.4)
	say(_hero, Goods.ITEMS[item].line)


# --- the day --------------------------------------------------------------------------

func pay_day() -> void:
	bag.earn(Bag.WAGE)
	_game.guide.flash("Paid   %s, after rent and bills" % Bag.money(Bag.WAGE))


func snapshot() -> Dictionary:
	return {bag = bag.snapshot()}


func restore(saved: Dictionary) -> void:
	bag.restore(saved.get("bag", {}), Goods.ITEMS)
