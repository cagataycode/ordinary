extends Node
## Scene test, run by tools/check.sh: the laundrette is a room the hero can
## walk into (docs/interiors.md). At 19:00 Winston waits inside. Standing on
## the pavement within 3 m of him, through the wall, doesn't start his
## situation; walking in through the door cuts the building away and starts
## it, along with the building in front of it on screen; every fitting stands
## inside the room, facing into it, and number four has its number; the
## room's named anchors are where the story looks for them. Quits with
## 0 if every step holds, 1 if not.
##   godot --headless --path . res://tests/scenes/laundrette_room.tscn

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
	var room := spot.room
	if room == null or room.building() == null or not room.building().interior:
		_finish(false, "Winston's spot has no room in an interior building")
		return
	for anchor in ["Machine4", "Bench/Seat", "Radio", "AttendantChair"]:
		if room.get_node_or_null(anchor) == null:
			_finish(false, "the room has no '%s'" % anchor)
			return
	for f in room.get_children():
		if f is Fitting:
			var fp: Vector2 = f.footprint()
			var middle: Vector3 = f.global_transform * Vector3(0, 0, fp.y / 2.0)
			middle.y = room.global_position.y + 0.1  # on the floor plan: tubes hang at the ceiling
			if not room.contains(middle):
				_finish(false, "%s stands outside the room (turned the wrong way?)" % f.name)
				return
	if (room.get_node("Machine4") as Fitting).label != "4":
		_finish(false, "machine four isn't numbered 4")
		return
	if spot.cue_source != room.get_node("Radio"):
		_finish(false, "the cue's sound doesn't come from the room's radio")
		return

	# On the pavement, close to him but outside.
	var outside := Vector3(winston.global_position.x, 0.05, 1.0)
	player.global_position = outside
	player.stop()
	await _frames(20)
	if room.contains(player.global_position) or room.building().cut_away:
		_finish(false, "the pavement counts as inside")
		return
	if spot.running:
		_finish(false, "the situation started through the wall, %.1f m away" % outside.distance_to(winston.global_position))
		return

	# Walk in through the door.
	player.move_to(winston.global_position + Vector3(1.5, 0, -0.5))
	var t := 0.0
	while t < 6.0 and not spot.running:
		await get_tree().process_frame
		t += get_process_delta_time()
	if not room.hero_inside or not room.building().cut_away:
		_finish(false, "walking in didn't cut the building away (hero at %s)" % player.global_position)
		return
	var in_front := scene.find_child("ClosedShop", true, false) as Building
	if in_front == null or not in_front.cut_away:
		_finish(false, "the building in front of the room isn't cut away")
		return
	_finish(spot.running, "walked in and the situation started after %.1f s" % t)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _finish(ok: bool, message: String) -> void:
	print("%s laundrette_room: %s" % ["PASS" if ok else "FAIL", message])
	get_tree().quit(0 if ok else 1)
