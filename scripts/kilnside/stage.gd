extends Node3D
## Objects that can be handled directly in the scene. The same choice is
## always available from the conversation for keyboard and small screens.
const Art = preload("res://scripts/kilnside/street_art.gd")
const Plan = preload("res://scripts/kilnside/plan.gd")
var art: Art
var hero: Player
var ui: TalkUI
var items := {}
var _current: Node3D
var _moving: Tween
var _lift: Tween
var _spot: SituationSpot


func setup(town: Node3D, player: Player, talk: TalkUI) -> void:
	hero = player
	ui = talk
	art = town.art
	for spot: SituationSpot in town.spots.values():
		spot.started.connect(_begin.bind(spot))
		spot.action_chosen.connect(_react.bind(spot))
		spot.completed.connect(_finish.bind(spot))
		var item := Node3D.new()
		item.name = spot.story_id
		add_child(item)
		items[spot.story_id] = item
		_make(item,spot.story_id)
		Lighting.moving(item)
	Clock.minute_passed.connect(_sync)
	Clock.day_started.connect(reset)
	reset(Clock.day)


func reset(_day: int) -> void:
	for id in items:
		var s := Stories.book.state_of(id)
		var item: Node3D = items[id]
		item.visible = false
		if s.is_done():
			continue
		item.position = Plan.point(s.situation().place) + Vector3(-0.88,0,-0.43)
		match id:
			"winston": item.position += Vector3(0,0.07,0.7)
			"ruth","book","malcolm": item.position += Vector3(1.25,0,-0.46)
			"callum": item.position += Vector3(-0.38,0,1.18)
			"hamid": item.position += Vector3(-0.42,0,-0.16)
			"sofia": item.position += Vector3(-0.32,0,-0.58)
			"leon": item.position += Vector3(-0.1,0,-0.55)
		item.visible = s.is_open_at(Clock.day,Clock.minute)


func _sync(_minute: int) -> void:
	for id in items:
		var item: Node3D = items[id]
		if item != _current:
			item.visible = Stories.book.state_of(id).is_open_at(Clock.day,Clock.minute)


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_current) or not ui._choices.visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cam := get_viewport().get_camera_3d()
		var p := cam.unproject_position(_current.global_position)
		var q := cam.unproject_position(_current.global_position+Vector3.UP*0.8)
		var nearest := Geometry2D.get_closest_point_to_segment(event.position,p,q)
		if nearest.distance_to(event.position) <= 46:
			ui._choice = ui._choices.get_child_count()-1
			get_viewport().set_input_as_handled()


func _begin(spot: SituationSpot) -> void:
	_spot = spot
	_current = items[spot.story_id]
	_current.show()
	if spot.state().state > 0:
		return
	var origin := spot.resident.global_position
	if spot.story_id in [&"fiona",&"edna",&"ball",&"kez"]:
		var goal := hero.position.lerp(origin,0.23)
		goal.y = 0.045
		_current.position = origin + Vector3.UP*0.96
		_moving = create_tween().set_parallel(true)
		_moving.tween_property(_current,"position",goal,0.82).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_moving.tween_property(_current,"rotation:y",TAU*1.6,0.86).from(0.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		spot.resident.gesture("Interact")


func _react(step: int, option: SituationOption, spot: SituationSpot) -> void:
	var present := option.kind == SituationOption.Kind.BE_THERE
	var actor := spot.resident
	if option.resolves():
		actor.gesture("Yes")
	if present:
		match spot.story_id:
			&"edna",&"fiona",&"kez",&"ball":
				if step == 0:
					if _moving:
						_moving.kill()
					_moving = create_tween()
					_moving.tween_property(_current,"position",actor.position+Vector3.UP*0.89,0.65)
					_moving.tween_callback(_current.hide)
			&"iris":
				actor.gesture("Interact")
				_moving = create_tween().set_loops(4)
				_moving.tween_property(_current,"rotation:z",0.08,0.38)
				_moving.tween_property(_current,"rotation:z",-0.08,0.38)
			&"leon",&"trolley":
				_moving = create_tween()
				_moving.tween_property(_current,"position:x",_current.position.x+1.85,1.55)
			&"callum":
				if step == 0:
					var direction := Vector3.RIGHT if hero.position.x < actor.position.x else Vector3.LEFT
					actor.look_at(actor.position+direction,Vector3.UP,true)
					actor.move(1.1)
					_moving = create_tween().set_parallel()
					_moving.tween_property(actor,"position",actor.position+direction*2.2,2)
					_moving.chain().tween_callback(func(): actor.idle())
					hero.move_to(actor.position+direction*0.7)
	if spot.story_id == &"fiona" and option.resolves() and step < 2:
		if step == 1 and present:
			hero.face(hero.position*2-actor.position)
		if _lift:
			_lift.kill()
		_lift = create_tween()
		_lift.tween_property(art.shutter_panel,"position:y",0.53 if step == 0 else 2.67,1.1)
		if step == 0:
			_lift.tween_interval(1.8)
			_lift.tween_property(art.shutter_panel,"position:y",0.0,0.7)


func _finish(spot: SituationSpot) -> void:
	if _spot != spot:
		return
	if _moving:
		_moving.kill()
	if spot.story_id == &"callum":
		spot.resident.position = spot.position
	_current.hide()
	_current = null
	_spot = null


func _part(root: Node3D, x: float,y: float,z: float,w: float,h: float,d: float,mat: String) -> MeshInstance3D:
	return art.box(root,Vector3(x,y,z),Vector3(w,h,d),mat)


func _ring(root: Node3D,x: float,y: float,z: float,r: float,mat: String) -> void:
	var hoop := TorusMesh.new()
	hoop.rings = 16
	hoop.ring_segments = 5
	hoop.outer_radius = r
	hoop.inner_radius = r*0.78
	hoop.material = KitMaterials.get_material(mat)
	var rim := MeshInstance3D.new()
	rim.mesh = hoop
	rim.rotation.x = PI/2
	rim.position = Vector3(x,y,z)
	root.add_child(rim)


func _make(root: Node3D, id: StringName) -> void:
	match id:
		&"fiona":
			_ring(root,0,0.11,0,0.118,"cloth-mustard")
			for i in 2:
				_part(root,0.13,0.05,0.08*i,0.31,0.048,0.053,"window-warm").rotation.y = -0.5*i
				_part(root,0.24,0.087,0.117*i,0.047,0.094,0.05,"cloth-mustard")
			_part(root,-0.12,0.072,0,0.13,0.16,0.055,"paint-oxblood")
		&"edna",&"ball":
			var ball := SphereMesh.new()
			ball.radius = 0.12 if id == &"edna" else 0.18
			ball.height = ball.radius*2
			ball.radial_segments = 8
			ball.rings = 5
			ball.material = KitMaterials.get_material("ember" if id == &"edna" else "frame")
			var fruit := MeshInstance3D.new()
			fruit.position.y = ball.radius
			fruit.mesh = ball
			root.add_child(fruit)
			if id == &"edna":
				_part(root,0.04,0.245,0,0.1,0.032,0.07,"grass")
			else:
				_part(root,0,0.18,0,0.29,0.26,0.29,"cloth-navy")
		&"leon":
			for x in [-0.56,0.56]:
				_ring(root,x,0.35,0,0.35,"metal-dark")
				for i in 5:
					_part(root,x,0.35,0,0.013,0.57,0.015,"concrete").rotation.z = i*PI/5
				_part(root,x*0.5,0.55,0,0.05,0.72,0.05,"cloth-mustard").rotation.z = signf(x)*0.82
			_part(root,0,0.67,0,0.93,0.05,0.05,"cloth-mustard").rotation.z = 0.34
			_part(root,0.43,0.8,0,0.04,0.87,0.04,"frame").rotation.z = 0.3
			_part(root,0.3,1.2,0,0.04,0.045,0.54,"metal-dark")
			_part(root,-0.24,0.86,0,0.31,0.09,0.17,"bark")
		&"iris":
			_part(root,0,0.66,0,0.037,1.32,0.04,"bark")
			_part(root,0,0.37,0,0.49,0.34,0.2,"rust")
			_part(root,0,0.57,0,0.32,0.68,0.18,"rust")
			_part(root,0,0.74,0,0.42,0.26,0.2,"rust")
			_part(root,0,1.16,0,0.09,0.77,0.08,"hair-brown")
			_part(root,0,1.56,0,0.18,0.12,0.1,"wood")
			for x in [-1,1]:
				_part(root,x*0.11,0.52,0.11,0.028,0.14,0.026,"bark").rotation.z = x*0.24
				_part(root,x*0.029,0.88,0.13,0.013,1.09,0.015,"frame")
			_part(root,0,0.62,0.17,0.89,0.032,0.025,"wood").rotation.z = -0.34
		&"hamid":
			for i in 3:
				_part(root,i*0.2,0.77,0,0.13,1.54,0.13,"rust")
				_part(root,i*0.2,1.56,0,0.16,0.16,0.67,"metal-dark")
			_ring(root,0.17,0.83,0.17,0.26,"paint-oxblood")
		&"ruth": art.fitting(root,RoomKit.Kind.CHAIR,Vector3.ZERO)
		&"sofia":
			art.fitting(root,RoomKit.Kind.FOLDING_TABLE,Vector3.ZERO)
			for i in [-1,1]:
				_part(root,i*0.41,0.88,0,0.31,0.04,0.31,"frame")
				_part(root,i*0.41,0.97,0,0.17,0.17,0.17,"cloth-cream")
				_ring(root,i*0.41+0.1,0.98,0,0.065,"frame")
		&"winston": art.fitting(root,RoomKit.Kind.TROLLEY,Vector3.ZERO)
		&"trolley": art.fitting(root,RoomKit.Kind.TROLLEY,Vector3.ZERO)
		&"pete",&"callum":
			_part(root,0,0.18,0,0.4,0.36,0.38,"wood")
			_ring(root,0,0.36,0,0.18,"concrete")
		&"nadia",&"gary",&"malcolm":
			_part(root,0,0.4,0,0.64,0.8,0.46,"wood")
			_part(root,0,0.87,0,0.5,0.2,0.34,"metal-dark")
			_part(root,-0.09,0.9,0.18,0.24,0.06,0.016,"neon-cyan")
			_part(root,0.21,1.18,0,0.02,0.5,0.02,"frame")
		&"priya",&"book",&"kez":
			for n in range(1 if id == &"kez" else 5):
				_part(root,0,n*0.09+0.04,0,0.44,0.09,0.33,["cloth-burgundy","cloth-denim","cloth-mustard"][n%3]).rotation.y = n*0.075
				_part(root,0,n*0.09+0.045,0,0.43,0.054,0.339,"frame").rotation.y = n*0.075
			_part(root,0,0.12 if id == &"kez" else 0.48,0,0.3,0.03,0.023,"cloth-mustard").rotation.y = 0.5
		&"train",&"dev":
			_part(root,0,0.29,0,0.75,0.54,0.37,"cloth-navy")
			_ring(root,0,0.57,0,0.16,"wood")
			for x in [-0.24,0.24]:
				_part(root,x,0.28,0,0.07,0.55,0.38,"rust")
