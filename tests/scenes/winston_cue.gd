extends Node
## Scene test, run by tools/check.sh: Winston's cue, played by the generic
## CuePlayer from his story data. At 19:00 his situation waits, so he talks
## to himself. From 25 m the hero walking by doesn't hear him; standing still
## there (listening) brings the cue up; at 12 m it's up anyway: his line in a
## passing bubble over him, the radio's caption over the radio, never a
## caption for him. Walking up to him starts the opening, which ends the cue
## and takes both down. Quits with 0 if every step holds, 1 if not.
##   godot --headless --path . res://tests/scenes/winston_cue.tscn

const MAIN := "res://scenes/main.tscn"


func _ready() -> void:
	Stories.timeless = false  # This test checks the hours.
	var scene: Node = (load(MAIN) as PackedScene).instantiate()
	HeroRoutine.disable_all(scene)
	add_child(scene)
	await _frames(30)
	Clock.set_time(Clock.day, 19 * 60)
	await _frames(10)
	var player: Player = scene.get_node("Player")
	var winston := scene.find_child("Winston", true, false) as CharacterModel
	var spot := scene.find_child("WinstonSpot", true, false) as SituationSpot
	var cue := spot.get_node("Cue") as CuePlayer
	var captions := scene.get_node("Captions") as Captions
	var ui := scene.get_node("TalkUI") as TalkUI
	if winston == null or not winston.is_visible_in_tree():
		_finish(false, "Winston isn't out at 19:00")
		return

	player.global_position = winston.global_position + Vector3(25, 0, 0)
	await _frames(2)
	if not cue.is_playing() or winston.clip() != CuePlayer.clip_for(&"talking_alone"):
		_finish(false, "the cue isn't playing at 19:00 (clip %s)" % winston.clip())
		return
	if cue.is_heard() or not captions.shown().is_empty():
		_finish(false, "heard from 25 m without listening")
		return

	await get_tree().create_timer(cue.listen_after + 0.3).timeout
	await _frames(2)
	if not cue.is_listening() or captions.shown().is_empty() or ui.overheard().is_empty():
		_finish(false, "standing still at 25 m didn't bring the cue up")
		return

	player.global_position = winston.global_position + Vector3(12, 0, 0)
	player.move_to(player.global_position + Vector3(0.5, 0, 0))
	await _frames(2)
	if cue.is_listening() or not cue.is_heard():
		_finish(false, "not heard at 12 m while walking")
		return
	var shown := captions.shown()
	if shown.size() != 1 or not "radio" in shown[0] or "voice" in shown[0]:
		_finish(false, "the captions at 12 m were %s" % [shown])
		return
	var overheard := ui.overheard()
	if overheard.size() != 1 or overheard[0] != spot.state().story.cue.line:
		_finish(false, "the passing bubble at 12 m was %s" % [overheard])
		return
	var cam := scene.get_viewport().get_camera_3d()
	var radio := cam.unproject_position(spot.cue_source.global_position + Vector3.UP * Captions.ABOVE)
	var screen := scene.get_viewport().get_visible_rect().size
	var at := captions.position_of(spot.cue_source)
	if Rect2(Vector2.ZERO, screen).has_point(radio) and at.distance_to(radio) > 12.0:
		_finish(false, "the caption is at %s, not over the radio at %s" % [at, radio])
		return

	player.stop()
	player.global_position = winston.global_position + Vector3(2, 0, 0)
	await _frames(5)
	if Clock.is_running():
		_finish(false, "the opening didn't start at 2 m")
		return
	await _frames(2)
	_finish(not cue.is_playing() and captions.shown().is_empty() and ui.overheard().is_empty(),
			"after the opening started: cue %s, captions %s, passing bubbles %s" % [
				"on" if cue.is_playing() else "off", captions.shown(), ui.overheard()])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _finish(ok: bool, message: String) -> void:
	print("%s winston_cue: %s" % ["PASS" if ok else "FAIL", message])
	get_tree().quit(0 if ok else 1)
