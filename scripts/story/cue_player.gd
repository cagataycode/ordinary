class_name CuePlayer
extends Node3D
## Plays a story's cue (docs/design.md#story-template) for any story: the
## behavior that gives the resident away, what they're overheard saying (a
## passing bubble over them), and an object's sound that carries across the
## street (played at SituationSpot.cue_source, with its caption over it).
## People get bubbles, objects get captions.
##
## SituationSpot makes one for its story; nothing is set up per resident.
## The cue runs while the spot is waiting for the hero (SituationSpot.is_waiting:
## the resident is at their place and today's situation is open) and stops as
## soon as the opening starts or the window closes. It asks nothing: hearing
## or seeing it from across the street costs no strain (docs/design.md#strain).
##
## Stop and listen brings the cue closer: once the hero has stood still for
## `listen_after` seconds, the sound is louder and the line, the sound and
## its caption carry to `listen_radius`.

## Behaviors written in story data, and the clip that plays each one. A
## behavior that isn't here is taken as a clip name.
const BEHAVIOR_CLIPS := {
	&"talking_alone": &"Idle_Talking",
	&"on_the_phone": &"Idle_TalkingPhone",
	&"leaning_on_rail": &"Idle_Rail",
	&"arms_folded": &"Idle_FoldArms",
	&"sitting": &"Sitting_Idle",
	&"fixing": &"Fixing_Kneeling",
}

## The line, the sound and its caption reach this far from the resident.
@export var hear_radius := 18.0
## How far they reach while the hero stops and listens.
@export var listen_radius := 30.0
## Seconds of standing still before the hero is listening.
@export var listen_after := 0.8
## How much louder the sound is while the hero listens.
@export var listen_boost_db := 6.0

var spot: SituationSpot

var _audio: AudioStreamPlayer3D
var _playing := false
var _heard := false
var _repeat := 0.0
var _still := 0.0
var _hero: Player
var _captions: Captions
var _ui: TalkUI


func _ready() -> void:
	_audio = AudioStreamPlayer3D.new()
	_audio.name = "Sound"
	_audio.max_distance = listen_radius
	_audio.unit_size = 6.0
	add_child(_audio)


## True while the cue is on: the behavior is playing and the sound can be heard.
func is_playing() -> bool:
	return _playing


## True while the hero is close enough to hear it (the line and caption are up).
func is_heard() -> bool:
	return _heard


## True while the hero has stood still long enough to listen.
func is_listening() -> bool:
	return _still >= listen_after


## The clip a behavior plays.
static func clip_for(behavior: StringName) -> StringName:
	return BEHAVIOR_CLIPS.get(behavior, behavior)


func _cue() -> StoryCue:
	var s := spot.state() if spot else null
	return s.story.cue if s and s.story else null


func _process(delta: float) -> void:
	if not _hero:
		_hero = get_tree().get_first_node_in_group(&"hero") as Player
	if not _captions:
		_captions = get_tree().get_first_node_in_group(&"captions") as Captions
	if not _ui:
		_ui = get_tree().get_first_node_in_group(&"talk_ui") as TalkUI
	var cue := _cue()
	var on := cue != null and spot.is_waiting()
	if on != _playing:
		_set_playing(on, cue)
	_still = _still + delta if _hero and not _hero.is_moving() else 0.0
	var heard := false
	if _playing and _hero:
		global_position = spot.resident.global_position
		_audio.global_position = _source().global_position
		var d := _hero.global_position.distance_to(global_position)
		heard = d <= (listen_radius if is_listening() else hear_radius)
		_audio.volume_db = -15.0 + (listen_boost_db if is_listening() else 0.0)
		_repeat -= delta
		if heard and cue.sound and _repeat <= 0.0 and Clock.is_running() and DisplayServer.get_name() != "headless":
			_audio.stream = cue.sound
			_audio.play()
			_repeat = 8.0
	if heard != _heard:
		_heard = heard
		_show(cue if heard else null)


# Puts the line over the resident and the caption over the object, or takes
# them down when `cue` is null.
func _show(cue: StoryCue) -> void:
	if _ui and spot.resident:
		_ui.overhear(spot.resident, cue.line if cue else "")
	if _captions:
		if cue and not cue.caption.is_empty() and spot.cue_source:
			_captions.show_caption(spot.cue_source, cue.caption)
		elif spot.cue_source:
			_captions.hide_caption(spot.cue_source)
		if cue and not cue.caption.is_empty() and not spot.cue_source:
			push_warning("CuePlayer: '%s' has a caption but its spot has no cue_source" % spot.story_id)


# Where the sound plays from: the object, or the resident if there's none.
func _source() -> Node3D:
	return spot.cue_source if spot.cue_source else spot.resident


func _set_playing(on: bool, cue: StoryCue) -> void:
	_playing = on
	var resident := spot.resident
	if on:
		var clip := clip_for(cue.behavior)
		if resident.has_clip(clip):
			resident.idle(clip)
		elif not cue.behavior.is_empty():
			push_warning("CuePlayer: no clip for behavior '%s'" % cue.behavior)
		_repeat = 0.0
	else:
		# Hand the resident back: the opening (or their routine) takes over.
		if not spot.running:
			resident.idle()
		_audio.stop()


func _exit_tree() -> void:
	if _heard and spot:
		_show(null)
