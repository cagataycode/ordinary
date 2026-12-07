class_name SituationSpot
extends Node3D
## Where a story's situations happen in the world (docs/plan.md, "Situations
## in the world"). It shows the resident while their routine has them here,
## starts the situation when the hero comes close while its window is open,
## plays it through TalkUI, and treats walking away as leaving.
##
## The opening starts on its own: there's no prompt. Once it has started,
## walking off past `leave_radius` is the Leave option.
##
## Walked up to when nothing is open (outside the window, or already played
## today), the resident turns to the hero, nods, and turns back to what they
## were doing: a click on someone always gets an answer, with no words.

@export var story_id: StringName
@export var resident: CharacterModel
## Where "be there" sits the hero, when the act is sitting.
@export var seat: Node3D
## The opening starts when the hero comes this close to the resident.
@export var start_radius := 3.0
## Walking this far from the resident once it has started is leaving.
@export var leave_radius := 7.0
## Waiting stops when a situation opens this close to the hero.
@export var notice_radius := 15.0

## Clips for the acts a situation asks of the hero (SituationOption.hero_act).
const ACT_CLIPS := {
	&"wait": &"Idle_FoldArms",
	&"lend_hand": &"Interact",
	&"follow": &"",
}
## The resident's answer when walked up to with nothing open.
const NOD_CLIP := &"Yes"
## Seconds each line of a walked-away-from reply stays up.
const PARTING_SECONDS := 2.2

var running := false

var _abandoned := false  # The train came: the situation ends as a walk-away.

var _ui: TalkUI
var _hero: Player
var nods := 0  # Times the resident has nodded, for tests.


func _enter_tree() -> void:
	add_to_group(&"situation_spots")


## Ends a running situation as if the hero walked away (the 8:20 train).
func abandon() -> void:
	if running:
		_abandoned = true


func _find() -> void:
	if not _ui:
		_ui = get_tree().get_first_node_in_group(&"talk_ui") as TalkUI
	if not _hero:
		_hero = get_tree().get_first_node_in_group(&"hero") as Player
		if _hero:
			_hero.reached_person.connect(_on_reached)


func state() -> StoryState:
	return Stories.book.state_of(story_id)


func _process(_delta: float) -> void:
	_find()
	var s := state()
	if not s or not resident or not _hero or not _ui:
		return
	if not running:
		var here := s.story.where_at(Clock.day, Clock.minute)
		resident.visible = here != null and here.place == s.story.place
	if running or not resident.visible or not s.is_open_at(Clock.day, Clock.minute):
		return
	var d := _hero.global_position.distance_to(resident.global_position)
	if Clock.waiting and d < notice_radius:
		Clock.waiting = false
	if d < start_radius:
		_run()


func _on_reached(person: Node3D) -> void:
	if person != resident or running or resident.is_gesturing():
		return
	var s := state()
	if s and s.is_open_at(Clock.day, Clock.minute):
		return
	nods += 1
	var turned := resident.rotation.y
	_face(resident, _hero.global_position)
	resident.gesture(NOD_CLIP, func() -> void:
		if not running:
			resident.rotation.y = turned)


func _hero_left() -> bool:
	return _abandoned or _hero.global_position.distance_to(resident.global_position) > leave_radius


func _run() -> void:
	running = true
	Stories.situations_started += 1
	var c := Conversation.new(state(), Stories.traits, Clock.day, Stories.situations_started % 2 == 0)
	Clock.hold(&"talk")
	Clock.waiting = false
	_ui.other = resident
	_hero.stop()
	_hero.face(resident.global_position)
	_face(resident, _hero.global_position)

	if not await _play(c.opening(), true):
		await _walked_away(c)
		return

	var v := c.voice()
	if not v.is_empty():
		_ui.voice(_hero, StoryDef.Lean.keys()[v.lean], v.text)
	var options := c.options()
	var labels := PackedStringArray()
	for o in options:
		labels.append(o.shown_label())
	_ui.show_choices(_hero, labels)
	var picked := -1
	while picked < 0:
		await get_tree().process_frame
		if _hero_left():
			_ui.clear()
			await _walked_away(c)
			return
		picked = _ui.take_choice()
	_ui.clear()

	var option := options[picked]
	if option.kind != SituationOption.Kind.BE_THERE:
		await _play(PackedStringArray(["hero: " + option.label]), false)
	var reply := c.choose(option)
	_act(option.hero_act)
	await _play(reply, false)
	_finish(c.situation.length_minutes)


# Plays lines one bubble at a time. Returns false if the hero walked away
# (only checked when `can_leave`).
func _play(lines: PackedStringArray, can_leave: bool) -> bool:
	for line in lines:
		var l := Conversation.parse_line(line)
		if l.direction:
			_ui.direct(l.text)
			if not await _wait(can_leave):
				return false
			_ui.direct("")
			continue
		var speaker := _speaker(l.speaker)
		resident.idle("Idle_Talking" if speaker == resident else resident.idle_clip)
		for page in Conversation.pages(l.text):
			_ui.say(speaker, page)
			if not await _wait(can_leave):
				return false
		_ui.say(null, "")
		resident.idle()
	return true


func _wait(can_leave: bool) -> bool:
	while true:
		await get_tree().process_frame
		if can_leave and _hero_left():
			_ui.clear()
			return false
		if _ui.take_advance():
			return true
	return true


# Walking away is leaving: the resident's reply plays out behind the hero,
# on its own timing.
func _walked_away(c: Conversation) -> void:
	for line in c.leave():
		var l := Conversation.parse_line(line)
		if l.direction:
			_ui.direct(l.text)
		else:
			_ui.say(_speaker(l.speaker), l.text)
		await get_tree().create_timer(PARTING_SECONDS).timeout
		_ui.clear()
	_finish(0)


func _finish(minutes: int) -> void:
	_ui.clear()
	resident.idle()
	running = false
	_abandoned = false
	Clock.release(&"talk")
	Clock.advance(minutes)


func _act(act: StringName) -> void:
	if act == &"sit" and seat:
		_hero.sit_at(seat)
	elif ACT_CLIPS.has(act):
		_hero.play_act(ACT_CLIPS[act])


func _speaker(id: StringName) -> Node3D:
	if id == &"hero":
		return _hero
	return resident


static func _face(who: Node3D, point: Vector3) -> void:
	var to := point - who.global_position
	to.y = 0.0
	if to.length() > 0.01:
		who.rotation.y = atan2(to.x, to.z)
