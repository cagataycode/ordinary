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
## The object the cue's sound comes from (the radio, the shutter): the sound
## plays there and its caption shows over it. People never get captions.
@export var cue_source: Node3D
## The room the situations happen in, if they're indoors: the opening starts
## only once the hero is inside, and walking out of it is leaving.
@export var room: Room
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
# The hero doesn't say these aloud. Show what staying in silence would do.
const SILENT := {
	"winston":["Sit down with the washing","Stay for the song","Sit beside him"],
	"edna":["Gather the tins","Look away while she dials","Hold the gate"],
	"dev":["Sit on the step","Wait across the street","Feed him the cable"],
	"kez":["Leave the pencil and sandwich","Listen to her practise","Stand in the light"],
	"leon":["Watch the next run","Wait while he draws","Hold the board steady"],
	"fiona":["Give her the keys","Turn your back","Help box the bread"],
	"nadia":["Stay on the step","Hand it back","Help him out of the rain"],
	"gary":["Let him finish","Wait outside","Take the next spot"],
	"iris":["Wait through the silence","Count the beats","Hold the music"],
	"pete":["Stay on his side","Wait while he finishes","Hold the sack open"],
	"ruth":["Take the last chair","Pass her the pins","Lift the other end"],
	"malcolm":["Look away","Let him rehearse","Sort the sheets"],
	"priya":["Wait for the truck","Let her put the books away","Hold the gate"],
	"hamid":["Listen to the pipes","Hold the envelope","Steady the frame"],
	"callum":["Walk a few steps behind","Wait by the crossing","Hold the sack"],
	"sofia":["Stay for a coffee","Give her a moment","Pull the chairs apart"],
	"book":["Keep her place"], "trolley":["Pull together"],
	"train":["Sit until the doors close"], "ball":["Pass it back"],
}
signal action_chosen(step: int, option: SituationOption)
signal started

## The resident's answer when walked up to with nothing open.
const NOD_CLIP := &"Yes"
## Seconds each line of a walked-away-from reply stays up.
const PARTING_SECONDS := 2.2

signal completed
var running := false
var available := true
var contribution_seen := false


## After a situation, the hero has to step back out of `start_radius` before
## another can start (in timeless mode the next one is open at once).
var _stepped_back := true

var _abandoned := false  # The train came: the situation ends as a walk-away.

var _ui: TalkUI
var _hero: Player
var nods := 0  # Times the resident has nodded, for tests.


func reset_for_day() -> void:
	_stepped_back = true


func _enter_tree() -> void:
	add_to_group(&"situation_spots")


func _ready() -> void:
	var cue := CuePlayer.new()
	cue.name = "Cue"
	cue.spot = self
	add_child(cue)


## True while the resident is out at their place and today's situation is
## open but hasn't started: the time their cue gives them away.
func is_waiting() -> bool:
	var s := state()
	return available and s != null and resident != null and resident.visible and not running and _is_open(s)


# Open now: its window, or, in timeless mode, any time it can play.
func _is_open(s: StoryState) -> bool:
	return s.can_play(Clock.day) if Stories.timeless else s.is_open_at(Clock.day, Clock.minute)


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
		resident.visible = Stories.timeless or here != null or s.is_open_at(Clock.day, Clock.minute)
		if s.is_done():
			resident.visible = s.story.required and (Stories.timeless or here != null or Clock.is_within(s.story.contribution.window))
	var d := _hero.global_position.distance_to(resident.global_position)
	if d > start_radius + 1.0:
		_stepped_back = true
	if not available or running or not resident.visible or not Clock.is_running():
		return
	if _hero.planned_stop != Vector3.INF and _hero.planned_stop.distance_to(resident.global_position) > start_radius:
		return
	if s.is_done():
		if _stepped_back and not contribution_seen and d < start_radius and _hero_in_room() and (Stories.timeless or Clock.is_within(s.story.contribution.window)):
			_contribution(s)
		return
	if not _is_open(s):
		return
	if Clock.waiting and d < notice_radius:
		Clock.waiting = false
	if d < start_radius and _stepped_back and _hero_in_room():
		_run()


func _on_reached(person: Node3D) -> void:
	if person != resident or running or resident.is_gesturing():
		return
	var s := state()
	if s and _is_open(s) and _stepped_back:
		return
	nods += 1
	var turned := resident.rotation.y
	_face(resident, _hero.global_position)
	resident.gesture(NOD_CLIP, func() -> void:
		if not running:
			resident.rotation.y = turned)


func _hero_left() -> bool:
	return _abandoned or not _hero_in_room() \
			or _hero.global_position.distance_to(resident.global_position) > leave_radius


func _hero_in_room() -> bool:
	return room == null or room.contains(_hero.global_position)


func _contribution(s: StoryState) -> void:
	running = true
	Clock.hold(&"talk")
	Clock.waiting = false
	_hero.stop()
	_hero.face(resident.global_position)
	_face(resident, _hero.global_position)
	_ui.other = resident
	await _play(s.story.contribution.lines_for(s.cool), true)
	contribution_seen = true
	_finish(0)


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

	started.emit()
	if not await _play(c.opening(), true):
		await _walked_away(c)
		return

	var v := c.voice()
	if not v.is_empty():
		_ui.voice(_hero, StoryDef.Lean.keys()[v.lean], v.text)
	var options := c.options()
	var labels := PackedStringArray()
	for o in options:
		var actions: Array = SILENT.get(story_id,[])
		if o.kind == SituationOption.Kind.BE_THERE and c.step() < actions.size():
			labels.append("…   "+actions[c.step()])
		else:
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
	var reply := c.choose(option).duplicate()
	if story_id == &"leon" and c.step() == 1 and option.kind == SituationOption.Kind.BE_THERE \
			and Stories.book.state_of("kez").state > StoryState.State.WITHDRAWN:
		reply[0] = "(Kez shows him how to draw the letters with a piece of charcoal.)"
	if story_id == &"gary" and c.step() == 2 and option.kind == SituationOption.Kind.BE_THERE \
			and Stories.book.state_of("fiona").is_done():
		reply[-1] = "(He asks Hana and Fiona for one table each.)"
	_ui.can_leave = false
	_act(option.hero_act)
	action_chosen.emit(c.step(),option)
	await _play(reply, false)
	_finish(c.situation.length_minutes)


# Plays lines one bubble at a time. Returns false if the hero walked away
# (only checked when `can_leave`).
func _play(lines: PackedStringArray, can_leave: bool) -> bool:
	_ui.can_leave = can_leave
	for line in lines:
		var l := Conversation.parse_line(line)
		if l.direction:
			_ui.direct(resident, l.text)
			if not await _wait(can_leave):
				return false
			_ui.direct(null, "")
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
	_ui.can_leave = false
	for line in c.leave():
		var l := Conversation.parse_line(line)
		if l.direction:
			_ui.direct(resident, l.text)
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
	_stepped_back = false
	Clock.release(&"talk")
	Clock.advance(minutes)
	if Stories.timeless:
		Stories.settle_now(state())
	completed.emit()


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
