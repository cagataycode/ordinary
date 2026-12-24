extends "res://scripts/main.gd"
## Runs the playable chapter. The isolated street scene stays available for
## art captures and tests without loading a player's save.
const Plan = preload("res://scripts/kilnside/plan.gd")
const District = preload("res://scripts/kilnside/district.gd")
const Save = preload("res://scripts/kilnside/save.gd")
const Notebook = preload("res://scripts/kilnside/notebook.gd")
const Guide = preload("res://scripts/kilnside/guide.gd")

enum Mode { LOADING, TITLE, INTRO, FREE, MAP, FESTIVAL, END }
var mode := Mode.LOADING
var town := District.new()
var weather := preload("res://scripts/kilnside/weather.gd").new()
var lighting := Lighting.new()
var staging := preload("res://scripts/kilnside/stage.gd").new()
var guide := Guide.new()
var neighbours := preload("res://scripts/kilnside/neighbours.gd").new()
var audio := preload("res://scripts/kilnside/soundscape.gd").new()
var amenities := preload("res://scripts/kilnside/amenities.gd").new()
var save := Save.new()
var _saved: ConfigFile
var _skip := false
var _actors: Array[GeometryInstance3D] = []
var _light_hour := -1
var _cast: Array[CharacterModel] = []
var _procession: Curve3D
var _joined := 0


func _enter_tree() -> void:
	Stories.timeless = false
	Stories.book = StoryBook.from_folder(Stories.FOLDER)
	Stories.traits = HeroTraits.new()
	Stories.situations_started = 0
	Clock.hold(&"chapter")
	Clock.set_time(0,GameTime.WEEKDAY_WAKE)
	$HeroRoutine.manual_start = true
	$HeroRoutine.suspended = true
	for path in ["Area/Street","Area/EastStreet","Area/Junction","Area/BendStreet","Home","Laundrette","Lyles","Halt"]:
		$Level.get_node(path).free()
	# Keep close to the navmesh at the tight corners between terraces.
	$Player/NavigationAgent3D.path_desired_distance = 0.18
	$Player.position = Vector3(3.9,0.05,3.2)
	$CameraRig.yaw_degrees = 19
	$CameraRig.pitch_degrees = -27
	$CameraRig.zoom_index = 0
	$CameraRig.framing = Vector3(-2.2,0.95,0.4)


func _ready() -> void:
	level.navigation_mesh = level.navigation_mesh.duplicate()
	level.navigation_mesh.geometry_collision_mask = WORLD_LAYER
	player.collision_mask |= 4
	# Allow the capsule to clear the stone threshold on a diagonal path.
	var body: CollisionShape3D = player.get_node("CollisionShape3D")
	body.shape = body.shape.duplicate()
	body.shape.radius = 0.28
	town.build(level)
	add_child(lighting)
	add_child(weather)
	weather.setup(camera_rig.camera)
	add_child(staging)
	staging.setup(town,player,$TalkUI)
	add_child(audio)
	audio.setup(player)
	add_child(neighbours)
	neighbours.setup(town.art,$TalkUI)
	add_child(guide)
	guide.buildings = town.buildings
	# Before the navmesh is baked, so people walk round the counters.
	town.add_child(amenities)
	amenities.setup(self)
	guide.notes_about = amenities.liked
	guide.start.connect(_start)
	guide.menu.connect(_map)
	guide.visit.connect(visit)
	guide.notes.connect(_notes)
	guide.later.connect(_later)
	guide.wait_for.connect(wait_for)
	guide.train.connect(func(): wait_for(GameTime.TRAIN_OUT-Clock.minute,true))
	guide.home.connect(go_home)
	guide.skip.connect(func(): _skip = true)
	guide.replay.connect(_festival)
	guide.quit.connect(_quit)
	Clock.day_started.connect(_morning)
	routine.returned_from_work.connect(amenities.pay_day)
	routine.returned_from_work.connect(checkpoint)
	for spot: SituationSpot in town.spots.values():
		spot.completed.connect(_after_encounter)
	for mesh in player.character.find_children("*","GeometryInstance3D",true,false):
		_actors.append(mesh)
	_color_hero(0)
	_transition(Mode.LOADING)
	guide.title(null,false)
	super._ready()
	await level.bake_finished
	var map := level.get_world_3d().navigation_map
	while NavigationServer3D.map_get_closest_point(map,Plan.point("home")).distance_to(Plan.point("home")) > 1:
		await get_tree().physics_frame
	_saved = save.read()
	_transition(Mode.TITLE)
	guide.title(_saved,true)


func _transition(next: Mode) -> void:
	mode = next
	guide.clear()
	var free := mode == Mode.FREE
	staging.visible = free
	if free:
		Clock.release(&"chapter")
	else:
		Clock.hold(&"chapter")
	Clock.waiting = false
	_press_on_hero = -1
	camera_rig.set_process_unhandled_input(free)
	routine.suspended = not free
	$Hud.visible = free
	$TalkUI.visible = free
	$Captions.visible = free
	guide.toolbar.visible = free
	for spot: SituationSpot in town.spots.values():
		spot.available = free
	if not free:
		player.stop()
		click_marker.hide()


func _start(resume: bool) -> void:
	if mode != Mode.TITLE:
		return
	camera_rig.framing = Vector3.UP*0.65
	camera_rig.set_zoom(1)
	if resume and _saved:
		_place_hero(save.restore(_saved,town.spots))
		amenities.restore(save.town(_saved))
		guide.notes_about = amenities.liked
		town.refresh(Clock.day)
		staging.reset(Clock.day)
		$ColorSpread.repaint()
		if Stories.book.ready_for_festival():
			_festival()
		else:
			_transition(Mode.FREE)
			if Clock.minute < GameTime.OUT_OF_DOOR:
				routine.wake(Clock.day)
		return
	_transition(Mode.INTRO)
	# One continuous shot from the night shift's last wash to the bakery.
	_skip = false
	Clock.set_time(0,GameTime.OUT_OF_DOOR)
	_place_hero(Vector3(0,0,3))
	player.face(Plan.point("lyles"))
	guide.scene_card("Six thirty.  The 8:20 can wait.")
	await _pause(2.4)
	_transition(Mode.FREE)
	checkpoint()
	player.move_to(Plan.point("lyles"))
	guide.flash("Keys on the pavement, outside Lyle’s.    WASD to steer  •  Space to stop")


func _notes() -> void:
	if not _can_plan():
		return
	if mode == Mode.MAP and guide.reading:
		_transition(Mode.FREE)
	else:
		_transition(Mode.MAP)
		guide.show_notes()


func _later(at: int) -> void:
	# Waiting in town can never jump through the commute or a new day.
	wait_for(at - Clock.minute,true)
	if _can_plan():
		_notes()


func _place_hero(point: Vector3) -> void:
	player.stop()
	player.position = point+Vector3.UP*0.05
	camera_rig.snap_to_target()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _press_on_hero >= 0:
		_release()
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo:
		return
	if mode == Mode.FREE and not routine.is_busy() and not $TalkUI.is_showing() and _bag_key(key.keycode):
		get_viewport().set_input_as_handled()
		return
	if key.keycode in [KEY_ENTER,KEY_KP_ENTER] and mode == Mode.TITLE:
		_start(_saved != null)
	elif key.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE] and mode in [Mode.INTRO,Mode.FESTIVAL]:
		_skip = true
	elif key.keycode == KEY_J and _can_plan():
		_notes()
	elif key.keycode == KEY_M and mode == Mode.MAP and guide.reading:
		guide.show_map(player.position)
	elif key.keycode == KEY_ESCAPE and mode == Mode.FREE and $TalkUI.is_showing():
		for spot: SituationSpot in town.spots.values():
			spot.abandon()
	elif key.keycode in [KEY_M,KEY_ESCAPE] and mode in [Mode.MAP, Mode.FREE] and not $TalkUI.is_showing():
		_map()
	else:
		return
	get_viewport().set_input_as_handled()


# The bag first, then whatever the hero is standing next to.
func _bag_key(code: Key) -> bool:
	if amenities.view.key(code):
		return true
	if code in [KEY_ENTER, KEY_KP_ENTER] and Clock.is_running():
		var thing: Usable = amenities.near()
		if thing:
			amenities.use(thing)
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if mode != Mode.FREE or routine.is_busy():
		return
	if amenities.view.is_open():
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			amenities.view.close()
		return
	super._unhandled_input(event)


# A resident first, then someone passing, then something to use.
func _click(at: Vector2, double: bool) -> void:
	amenities.forget()
	if _screen_distance(player, at) >= PICK_RADIUS and not _pick_person(at):
		var who: Node3D = amenities.pick_body(at)
		var thing: Usable = null if who else amenities.pick(at)
		if who or thing:
			Clock.waiting = false
			click_marker.hide()
			if who:
				player.walk_to(who, 1.0, double)
			else:
				amenities.approach(thing, double)
			return
	super._click(at, double)


func _physics_process(_delta: float) -> void:
	if mode != Mode.FREE or routine.is_busy() or not Clock.is_running():
		player.steer(Vector3.ZERO,false)
		return
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var z := int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	var right := camera_rig.camera.global_basis.x
	var direction := right * x + right.cross(Vector3.UP) * z
	if direction.length_squared() > 0:
		_release()
		click_marker.hide()
	player.steer(direction.normalized(),Input.is_key_pressed(KEY_SHIFT))


func _process(delta: float) -> void:
	camera_rig.companion = $TalkUI.other if mode == Mode.FREE and $TalkUI.is_showing() else null
	town.cut_away(player.global_position,camera_rig.camera,camera_rig.companion)
	audio.update(delta,player,mode in [Mode.FESTIVAL,Mode.END])
	neighbours.update(delta,player.position,mode == Mode.FREE)
	amenities.update(delta,mode == Mode.FREE)
	if _procession:
		_march(delta)
	_light()
	lighting.update(player.global_position,delta)
	weather.follow(player.position,town.rooms.values().any(func(r: Room): return r.hero_inside),town.art.festival.visible)
	if mode != Mode.FREE:
		return
	guide.toolbar.visible = not routine.is_busy()
	var talking := $TalkUI.is_showing() as bool
	guide.update_hud(player.position,talking)
	$Hud.visible = not talking and not routine.is_busy()
	if routine.is_busy() or talking:
		click_marker.hide()
		_press_on_hero = -1
		return
	super._process(delta)


func _light() -> void:
	var title := mode in [Mode.LOADING,Mode.TITLE]
	var hour := 22 if title else GameTime.hour(Clock.minute)
	var key := hour+Clock.day*24+(-100 if title else 0)+(200 if town.art.festival.visible else 0)
	if key == _light_hour:
		return
	_light_hour = key
	var daylight := clampf(minf(hour-5,21-hour)/3.7,0,1)
	var gold := maxf(0.0,1.0-minf(absf(hour-7.0),absf(hour-18.0))/2.7)
	var sun: DirectionalLight3D = $Moon
	sun.rotation = Vector3(-0.49-daylight*0.49,1.04 if hour < 12 else -0.97,0.0)
	sun.light_energy = lerpf(0.8,1.84,daylight)+gold*0.52
	sun.light_color = Color("7d9de5").lerp(Color("ffecba"),daylight).lerp(Color("ff9957"),gold)
	var env: Environment = $WorldEnvironment.environment
	env.ambient_light_color = Color("515c9a").lerp(Color("b2c7dc"),daylight)
	env.ambient_light_energy = lerpf(0.3,0.46,daylight)
	town.dressing.light_level(1-daylight)
	weather.light(hour,1-daylight,title,town.art.festival.visible)


func _can_plan() -> bool:
	return mode == Mode.MAP or (mode == Mode.FREE and not routine.is_busy() and Clock.is_running())


func _map() -> void:
	if not _can_plan():
		return
	if mode == Mode.MAP:
		_transition(Mode.FREE)
	else:
		_transition(Mode.MAP)
		guide.show_map(player.position)


func move_player_to(point: Vector3, hurry := false) -> void:
	if town.art.shutter_panel.visible and town.rooms["bakery"].contains(point):
		point = Plan.point("lyles")
	super.move_player_to(point, hurry)


func visit(address: String) -> void:
	if not _can_plan():
		return
	if mode == Mode.MAP:
		_transition(Mode.FREE)
	if address == "lyles" and not town.art.shutter_panel.visible:
		address = "bakery"
	var destination := Plan.point(address)
	guide.flash("Walking to " + Notebook.address(address) + "     •     Space to stop")
	# If someone is there outside an encounter, stop beside them.
	for spot: SituationSpot in town.spots.values():
		if spot.resident.visible and spot.resident.position.is_equal_approx(destination) and not spot.is_waiting():
			player.walk_to(spot.resident,1.2,true)
			player.planned_stop = destination
			return
	move_player_to(destination,true)
	player.planned_stop = destination


func wait_for(minutes: int, exact := false) -> void:
	if not _can_plan():
		return
	if mode == Mode.MAP:
		_transition(Mode.FREE)
	player.stop()
	click_marker.hide()
	var until := mini(Clock.minute+minutes,GameTime.LATEST)
	if not Clock.is_weekend() and Clock.minute < GameTime.TRAIN_OUT:
		until = mini(until,GameTime.TRAIN_OUT)
	for spot: SituationSpot in town.spots.values():
		var s := spot.state()
		if exact:
			break
		if not s.can_play(Clock.day) or player.position.distance_to(spot.position)>10:
			continue
		for window in s.situation().windows:
			if GameTime.on_day(window.days,Clock.day) and window.start_minute()>Clock.minute:
				until = mini(until,window.start_minute())
	Clock.advance(until-Clock.minute)
	if mode == Mode.FREE and not routine.is_busy():
		checkpoint()


func go_home() -> void:
	if not _can_plan():
		return
	if mode == Mode.MAP:
		_transition(Mode.FREE)
	if not GameTime.can_sleep(Clock.minute):
		guide.flash("Too early for bed. Come home after 18:00.")
	click_marker.hide()
	routine.go_home()


func _after_encounter() -> void:
	if mode == Mode.FREE and not routine.is_busy():
		if checkpoint():
			var leads := Notebook.today()
			if leads.is_empty():
				guide.flash("Home for the night.    J   Read today’s notes")
			else:
				var entry := leads[0]
				var when := "Now" if entry.at == Clock.minute else GameTime.format(entry.at)
				guide.flash(when + "   /   " + Notebook.address(entry.place) + "    •    J   Street notes")


func checkpoint() -> bool:
	if save.write(player.position,town.spots,amenities.snapshot()) != OK:
		guide.flash("Couldn't write the save file.")
		return false
	return true


func _quit() -> void:
	# The title and the ending have nothing new to save.
	if mode != Mode.MAP or checkpoint():
		get_tree().quit()


func _morning(_day: int) -> void:
	_place_hero(Plan.point("home"))
	checkpoint()
	if Stories.book.ready_for_festival():
		_festival()


func _pause(seconds: float) -> void:
	while not _skip and seconds > 0:
		await get_tree().process_frame
		seconds -= get_process_delta_time()


func _walk(point: Vector3) -> void:
	if _skip:
		return
	player.move_to(point,true)
	var timeout := 25.0
	while player.is_moving() and not _skip and timeout > 0:
		await get_tree().process_frame
		timeout -= get_process_delta_time()
	if player.position.distance_to(point) > 1:
		_place_hero(point)


func _color_hero(amount: float) -> void:
	for mesh in _actors:
		mesh.set_instance_shader_parameter(&"hero_colour",amount)


func _festival() -> void:
	_transition(Mode.FESTIVAL)
	_skip = false
	var art := town.art
	art.festival.hide()
	camera_rig.set_zoom(1)
	_color_hero(0)
	for spot: SituationSpot in town.spots.values():
		spot.set_process(false)
		spot.resident.hide()
	_cast.clear()
	for s in Stories.book.all():
		if s.story.required and s.is_done():
			_cast.append(town.spots[s.story.id].resident)
	# Four Accepting neighbours in each district can also bring this day.
	if _cast.is_empty():
		for s in Stories.book.all():
			if s.story.required and s.state == StoryState.State.ACCEPTING:
				_cast.append(town.spots[s.story.id].resident)
	Clock.set_time(Clock.day,7*60)
	_place_hero(Vector3(-17,0,5))
	guide.scene_card("Before nine" if Clock.is_weekend() else "The 8:20")
	await _walk(Vector3(0,0,10))
	Clock.set_time(Clock.day,GameTime.TRAIN_OUT)
	# Cut to the empty platform as the train leaves, then back to the turn.
	if not Clock.is_weekend() and not _skip:
		var halt: Node3D = town.places["platform"]
		camera_rig.target = halt
		camera_rig.snap_to_target()
		art.train.position.x = 14
		await _pause(2.6)
		camera_rig.target = player
		camera_rig.snap_to_target()
	await _walk(Vector3(6,0,18))
	await _pause(1.0)
	Clock.set_time(Clock.day,20*60+45)
	art.festival.show()
	var route := Curve3D.new()
	for p in [Vector3(-33,0,58),Vector3(-33,0,12),Vector3(-7,0,12),Vector3(5,0,25),Vector3(9,0,26)]:
		route.add_point(p)
	var length := route.get_baked_length()
	for i in _cast.size():
		var along := length*(i+0.5)/_cast.size()
		var p := route.sample_baked(along)
		var side := (route.sample_baked(along+0.2)-p).normalized().cross(Vector3.UP)
		var actor := _cast[i]
		actor.position = p+side*(1.9 if i%2 else -1.9)
		actor.look_at(p,Vector3.UP,true)
		actor.show()
		actor.idle()
		if not actor.has_node("Lantern"):
			art.lantern(actor,i)
		actor.get_node("Lantern").position = Vector3(0.39,0.93,0.21)
	_place_hero(route.get_point_position(0))
	guide.scene_card("Embankment Walk    /    Kiln Square")
	var speed := player.move_speed
	player.move_speed = 2.0
	_procession = route
	_joined = 0
	for i in range(1,route.point_count):
		await _walk(route.get_point_position(i))
	_procession = null
	player.move_speed = speed
	_place_hero(route.get_point_position(route.point_count-1))
	_color_hero(1)
	player.face(Vector3(10,0,28))
	camera_rig.set_zoom(0)
	guide.clear()
	for i in _cast.size():
		var count := mini(_cast.size(),7)
		var a := PI*(i%7)/maxf(1,mini(count,_cast.size()-7*floori(i/7.0))-1)
		var radius := 2.95 if i < 7 else 4.1
		var actor := _cast[i]
		var at := player.position+Vector3(radius*cos(a),0,-1.62*sin(a)-0.58-(1.14 if i>=7 else 0.0))
		if _skip:
			actor.position = at
		else:
			if actor.position.distance_to(at)>0.1:
				actor.look_at(at,Vector3.UP,true)
			actor.move(1.4)
			var t := actor.create_tween()
			t.tween_property(actor,"position",at,1.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			t.tween_callback(func():
				actor.idle()
				actor.look_at(player.position,Vector3.UP,true))
	await _pause(2.0)
	for actor in _cast:
		actor.idle()
		actor.look_at(player.position,Vector3.UP,true)
		var lantern: Node3D = actor.get_node("Lantern")
		if not _skip:
			var rise := lantern.create_tween()
			rise.tween_interval(randf_range(0.0,0.45))
			rise.tween_property(lantern,"position:y",2.3,1.15).set_trans(Tween.TRANS_SINE)
	await _pause(2.2)
	_transition(Mode.END)
	guide.finish()


func _march(delta: float) -> void:
	var length := _procession.get_baked_length()
	var front := _procession.get_closest_offset(player.position)
	var count := _cast.size()
	for i in count:
		var start := length*(i+0.5)/count
		if front < start:
			break
		var actor := _cast[i]
		if i >= _joined:
			_joined = i+1
			_color_hero(float(_joined)/count)
			audio.arrival(i)
		var back := (_joined-i-1)
		var at := maxf(start,front-1.6-1.45*floorf(back/2.0))
		var p := _procession.sample_baked(at)
		var next := _procession.sample_baked(at+0.1)
		var offset := (next-p).normalized().cross(Vector3.UP)
		var goal := p+offset*(0.78 if i%2 else -0.78)
		var move := goal-actor.position
		if move.length() > 0.06:
			actor.rotation.y = lerp_angle(actor.rotation.y,atan2(move.x,move.z),1-exp(-delta*6))
			actor.position = actor.position.move_toward(goal,delta*3.1)
			actor.move(minf(2.8,move.length()/delta))
		else:
			actor.idle()


func _exit_tree() -> void:
	Clock.release(&"chapter")
	Clock.release(&"work")
	Clock.release(&"sleep")
	Clock.release(&"talk")
	Clock.waiting = false
