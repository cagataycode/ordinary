class_name CharacterModel
extends Node3D
## A character body imported with a humanoid BoneMap (see
## tools/art/library_import.gd). Plays clips by role, matches the walk to ground
## speed so the feet don't slide, and carries a Posture on top of every clip.

## How the character carries themselves: -1 open, 0 as animated, 1 slumped.
@export_range(-1.0, 1.0) var posture := 0.0:
	set(value):
		posture = value
		if _posture:
			_posture.slump = value
## The body's own carriage: 1 for older adults (see Posture.stoop).
@export_range(0.0, 1.0) var stoop := 0.0:
	set(value):
		stoop = value
		if _posture:
			_posture.stoop = value
## Degrees the arms are carried out from the body: about 12 for heavy builds.
@export_range(-15.0, 30.0) var arms_out := 0.0:
	set(value):
		arms_out = value
		if _posture:
			_posture.arms_out = value
## How far the front of the torso is ahead of the shoulders, in metres: folded
## arms and hands on a lap go round it.
@export var front := 0.11
## How far the feet come in under the hips while standing, 0 to 1: the library's
## standing clips plant them far apart. Walking and sitting are left alone.
@export_range(0.0, 1.0) var feet_in := 0.68
## Scenes whose AnimationPlayers hold the clips, merged in order (on a name
## clash the first keeps it). Every body mapped to the humanoid profile can
## share them. Empty: the body's own clips.
@export var clip_sources: Array[PackedScene] = []
## Plays animation in steps at this rate, like drawn sprite frames. 0 is smooth.
@export var anim_fps := 12.0
## Ground speed at which each moving clip's feet don't slide, in hip heights
## per second, so it holds for any body. Measured from the planted foot on
## every body: Walk 1.03, Jog_Fwd 6.2 (a long run). The jog keeps a jogger's
## step rate and shortens the stride to fit the speed (Posture.stride).
@export var walk_stride := 1.03
@export var jog_stride := 6.2
## Above this ground speed (m/s) the character jogs instead of walking.
@export var jog_above := 1.6
@export var idle_clip := "Idle"
## Seconds to blend from one clip to the next.
@export var blend := 0.2
## For a named resident, their story's id. They carry their own color from it
## instead of taking the street's, and darken with strain
## (docs/design.md#the-people). ColorSpread updates them each morning.
@export var story_id: StringName

## Clips that stand in place, so the feet come in under the hips.
const STANDING := ["Interact", "Yes", "Consume", "PickUp_Table"]
## Clips whose hands rest on the body (Posture.rest_on).
const HANDS := {&"Idle_FoldArms": &"arms", &"Idle_TalkingPhone": &"ear", &"Sitting_Idle": &"lap"}
## Parts of a library clip that loop: name, clip, from and to in seconds. The
## library's kneeling repair stands up again at its end.
const SECTIONS := [[&"Fixing", &"Fixing_Kneeling", 1.0, 4.0]]

## Merged clip libraries by source list, shared by every character that uses them.
static var _libraries := {}

var _player: AnimationPlayer
var _posture: Posture
var _head_turn: HeadTurn
var _step_time := 0.0
var _gesture_left := 0.0  # Seconds of a one-off clip still to play.
var _gesture_done := Callable()
## Hip height above the feet, in metres, scale included.
var _hip_height := 1.0
var _stride := 1.0  # Share of the jog's stride that fits the speed.


func _enter_tree() -> void:
	if not story_id.is_empty():
		add_to_group(&"residents")


func _ready() -> void:
	Lighting.person(self)
	_player = find_children("*", "AnimationPlayer", true, false).front()
	var skeleton := find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	if not clip_sources.is_empty():
		if _player.has_animation_library(&""):
			_player.remove_animation_library(&"")
		_player.add_animation_library(&"", _shared_clips(clip_sources))
	var hips := skeleton.find_bone("Hips")
	if hips >= 0:
		_hip_height = (skeleton.global_transform * skeleton.get_bone_global_rest(hips).origin).y - global_position.y
	_posture = Posture.new()
	_posture.name = "Posture"
	_posture.slump = posture
	_posture.stoop = stoop
	_posture.arms_out = arms_out
	_posture.feet_in = feet_in
	_posture.front = front
	skeleton.add_child(_posture)
	_head_turn = HeadTurn.new()
	_head_turn.name = "HeadTurn"
	skeleton.add_child(_head_turn)
	if anim_fps > 0.0:
		_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	idle()


## Shows where their story stands: their own color from its state (grey while
## Withdrawn, full at Contributing), darker per point of strain, and their
## posture, from slumped to open, closing again with strain. The outline pass
## reads the color back through toon.gdshader's person_code.
func show_story(state: int, strain: int) -> void:
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.set_instance_shader_parameter(&"person_code", state * 3 + strain)
	posture = clampf(1.0 - state * 2.0 / 3.0 + strain * 0.5, -1.0, 1.0)


## Turns the head toward a point in the world; null looks straight ahead.
func look_toward(point: Variant) -> void:
	if _head_turn:
		_head_turn.target = point


## Degrees the head is turned now, + to the character's left.
func head_degrees() -> float:
	return _head_turn.degrees if _head_turn else 0.0


## Plays a clip once (a nod: "Yes"), then stands idle again. Calls `done`,
## if given, when it ends.
func gesture(clip: StringName, done := Callable()) -> void:
	if not _player.has_animation(clip):
		push_warning("CharacterModel: no clip '%s'" % clip)
		return
	_play(clip, 1.0)
	_player.seek(0.0, true)
	_gesture_left = _player.get_animation(clip).length
	_gesture_done = done


func has_clip(clip: StringName) -> bool:
	return _player != null and _player.has_animation(clip)


## The clip playing now.
func clip() -> StringName:
	return _player.current_animation if _player else &""


func is_gesturing() -> bool:
	return _gesture_left > 0.0


## Stands still with the given clip (Idle, Idle_Talking, Sitting_Idle...).
func idle(clip := idle_clip) -> void:
	_play(clip, 1.0)


## Walks or jogs at the given ground speed (m/s); stands below a crawl.
func move(speed: float) -> void:
	if speed < 0.05:
		idle()
		return
	if speed > jog_above:
		var rate := clampf(0.95 + 0.06 * speed, 1.0, 1.3)
		_play("Jog_Fwd", rate)
		_stride = clampf(speed / (jog_stride * _hip_height * rate), 0.0, 1.0)
	else:
		_play("Walk", speed / (walk_stride * _hip_height))


func _play(clip: String, rate: float) -> void:
	if _player.current_animation != clip:
		# Getting up off a knee takes longer than any other change.
		_player.play(clip, 0.5 if &"Fixing" in [StringName(clip), StringName(_player.current_animation)] else blend)
	_player.speed_scale = rate


func _process(delta: float) -> void:
	if _gesture_left > 0.0:
		_gesture_left -= delta
		if _gesture_left <= 0.0:
			idle()
			var done := _gesture_done
			_gesture_done = Callable()
			if done.is_valid():
				done.call()
	if anim_fps <= 0.0:
		return
	_step_time += delta
	var step := 1.0 / anim_fps
	if _step_time >= step:
		var steps := floorf(_step_time / step)
		_step_time -= steps * step
		_settle(steps * step / blend)
		_player.advance(steps * step)


# Eases the posture layer toward what the clip playing now needs.
func _settle(share: float) -> void:
	var clip := _player.current_animation
	var standing := clip.begins_with("Idle") or clip in STANDING
	_posture.feet_in = move_toward(_posture.feet_in, feet_in if standing else 0.0, feet_in * share)
	_posture.stride = move_toward(_posture.stride, _stride if clip == "Jog_Fwd" else 1.0, share)
	var hands: StringName = HANDS.get(StringName(clip), &"")
	if not hands.is_empty():
		_posture.rest_on = hands
	_posture.hold = move_toward(_posture.hold, 0.0 if hands.is_empty() else 1.0, share)


static func _shared_clips(sources: Array[PackedScene]) -> AnimationLibrary:
	var key := ""
	for source in sources:
		key += source.resource_path + ";"
	if not _libraries.has(key):
		var merged := AnimationLibrary.new()
		for source in sources:
			var scene := source.instantiate()
			var player := scene.find_children("*", "AnimationPlayer", true, false).front() as AnimationPlayer
			var library := player.get_animation_library(&"")
			for clip in library.get_animation_list():
				if not merged.has_animation(clip):
					merged.add_animation(clip, library.get_animation(clip))
			scene.free()
		for part: Array in SECTIONS:
			if merged.has_animation(part[1]):
				merged.add_animation(part[0], _section(merged.get_animation(part[1]), part[2], part[3]))
		_libraries[key] = merged
	return _libraries[key]


# Part of a clip, played there and back so it loops without a jump.
static func _section(clip: Animation, from: float, to: float) -> Animation:
	var part := Animation.new()
	part.length = to - from
	part.loop_mode = Animation.LOOP_PINGPONG
	var frames := ceili(part.length * 15.0)
	for t in clip.get_track_count():
		var kind := clip.track_get_type(t)
		if kind not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var track := part.add_track(kind)
		part.track_set_path(track, clip.track_get_path(t))
		for i in frames + 1:
			var at := part.length * i / frames
			match kind:
				Animation.TYPE_POSITION_3D:
					part.position_track_insert_key(track, at, clip.position_track_interpolate(t, from + at))
				Animation.TYPE_ROTATION_3D:
					part.rotation_track_insert_key(track, at, clip.rotation_track_interpolate(t, from + at))
				Animation.TYPE_SCALE_3D:
					part.scale_track_insert_key(track, at, clip.scale_track_interpolate(t, from + at))
	return part
