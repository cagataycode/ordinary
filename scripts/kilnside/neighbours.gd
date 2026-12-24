extends Node3D
## Eight small street incidents. A passer-by slows, looks, or stops and
## helps as the local warmth changes. No story prompts or player rewards.
const Plan = preload("res://scripts/kilnside/plan.gd")
const SITES := [
	[-44,-13,0,"pram","heavy","short"],
	[-20,-50,0,"wheel","teen","broad"],
	[-22,13,1,"coins","thin","older"],
	[36,-42,1,"case","older_heavy","tall"],
	[12,17,2,"dog","short","teen"],
	[39,33,2,"queue","older","heavy"],
	[-38,28,3,"scooter","child","thin"],
	[-26,59,3,"hat","tall","short"],
]
const LINES := [
	["Mind the kerb.","How's your mum?","I'll take this end."],
	["Last train already?","Chain gone again?","Ray left us his tools."],
	["Haven't got change.","There's one by the drain.","Here, that's the lot."],
	["Going to miss it.","You all right?","We'll get the next one."],
	["Whose dog's that?","He's by the steps!","I've got his lead."],
	["End of the queue.","You need a seat?","Take mine. I'll wait."],
	["Gate's shut.","Lost the little nut?","Hold it steady for me."],
	["Wind's getting up.","There goes your hat.","Caught it!"]
]
var _sites: Array[Dictionary] = []
var _time := 0.0
var _ui: TalkUI


func setup(art: Node3D, ui: TalkUI) -> void:
	_ui = ui
	for i in SITES.size():
		var spec: Array = SITES[i]
		var at := Vector3(spec[0],0,spec[1])
		var owner := _actor(spec[4],at)
		var walker := _actor(spec[5],at)
		var item := Node3D.new()
		item.position = at+Vector3(0.55,0,0.36)
		add_child(item)
		match spec[3]:
			"pram","scooter","wheel":
				for x in [-0.38,0.38]:
					art.box(item,Vector3(x,0.2,0),Vector3(0.33,0.37,0.15),"metal-dark")
				art.box(item,Vector3(0,0.36,0),Vector3(0.89,0.12,0.21),"cloth-mustard")
				art.box(item,Vector3(-0.45,0.62,0),Vector3(0.055,0.8,0.07),"metal-dark")
				if i==0:
					art.box(item,Vector3(0,0.61,0),Vector3(0.78,0.38,0.48),"cloth-burgundy")
			"coins":
				for j in 7:
					art.box(item,Vector3(j*0.16,0.05,0.4*sin(j)),Vector3(0.1,0.05,0.1),"cloth-mustard")
			"case":
				art.box(item,Vector3.UP*0.26,Vector3(0.75,0.5,0.33),"wood")
				art.box(item,Vector3.UP*0.53,Vector3(0.28,0.09,0.07),"metal-dark")
			"dog":
				art.box(item,Vector3.UP*0.34,Vector3(0.66,0.35,0.3),"bark")
				art.box(item,Vector3(0.33,0.59,0),Vector3(0.32,0.32,0.3),"wood")
				for j in [-1,1]:
					art.box(item,Vector3(j*0.24,0.15,0),Vector3(0.14,0.3,0.2),"bark")
			"queue":
				art.seat(at)
				owner.idle("Sitting_Idle")
			"hat":
				art.box(item,Vector3.UP*0.06,Vector3(0.55,0.08,0.48),"cloth-mustard")
				art.box(item,Vector3.UP*0.18,Vector3(0.37,0.18,0.34),"cloth-mustard")
		Lighting.moving(item)
		_sites.append({at=at,owner=owner,walker=walker,item=item,heard=false})


func _actor(body: String, p: Vector3) -> CharacterModel:
	var actor := load("res://scenes/characters/%s.tscn" % body).instantiate() as CharacterModel
	actor.position = p
	add_child(actor)
	return actor


func update(delta: float, hero: Vector3, playing: bool) -> void:
	if playing: _time += delta
	for i in _sites.size():
		var site := _sites[i]
		var spec: Array = SITES[i]
		var near := playing and hero.distance_to(site.at)<23
		var walker: CharacterModel = site.walker
		var owner: CharacterModel = site.owner
		walker.visible = near
		owner.visible = near
		site.item.visible = near
		walker.set_process(near)
		owner.set_process(near)
		var warmth := Stories.book.area_warmth(Plan.AREAS[spec[2]])
		var band := 2 if warmth>=0.6 else (1 if warmth>=0.3 else 0)
		var cycle := fposmod(_time+i*1.7,22)
		var pause := [0.0,2.0,5.0][band] as float
		var offset := clampf(cycle-6,0,pause)
		var passing := near and cycle>=5.6 and cycle<8.5 and hero.distance_to(site.at)<10
		if passing != site.heard:
			site.heard = passing
			_ui.overhear(walker,LINES[i][band] if passing else "")
		if not near:
			continue
		var route := Vector3.BACK if i in [3,5,6] else Vector3.RIGHT
		var speed := 1.4 if warmth < 0 else 1.05
		var progress := (cycle-6-offset)*speed
		var stop := offset>0 and offset<pause
		walker.position = site.at+route*progress+Vector3(1.25,0,1.3)
		walker.visible = absf(progress)<7
		if stop:
			walker.look_at(owner.position,Vector3.UP,true)
			walker.idle("Interact" if band==2 else "Idle")
		else:
			walker.rotation.y = atan2(route.x,route.z)
			walker.move(speed)
		if spec[3] in ["hat","dog","coins"]:
			site.item.position.x = site.at.x + 0.55 + clampf(cycle-4,0,3)*0.43
		if band==2 and cycle>=8 and cycle<14:
			site.item.visible = false
