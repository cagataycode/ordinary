extends Node3D
## Street plane, landmarks and the things that stay after a story.
const Plan = preload("res://scripts/kilnside/plan.gd")
const LIGHTS := ["window-warm","ember","neon-rose","neon-cyan"]
var kiln := Node3D.new()
var festival := Node3D.new()
var shutter_panel := Node3D.new()
var trolley := Node3D.new()
var signs: Array[Label3D] = []
var changes := {}
var train := Node3D.new()
var _shutter_body: StaticBody3D


func box(parent: Node3D, at: Vector3, size: Vector3, token: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = KitMaterials.get_material(token)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part


func _solid(at: Vector3, size: Vector3, parent: Node3D = self) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = at
	parent.add_child(body)
	return body


func _prop(parent: Node3D, kind: PropKit.Kind, at: Vector3, turn := 0) -> Prop:
	var prop := Prop.new()
	prop.position = at
	prop.kind = kind
	prop.rotation_degrees.y = turn
	prop.collision = false
	parent.add_child(prop)
	return prop


func fitting(parent: Node3D, kind: RoomKit.Kind, at: Vector3) -> Fitting:
	var fit := Fitting.new()
	fit.position = at
	fit.kind = kind
	fit.collision = false
	parent.add_child(fit)
	return fit


func seat(at: Vector3, parent: Node3D = self) -> Marker3D:
	var bench := _prop(parent, PropKit.Kind.BENCH, at)
	var marker := Marker3D.new()
	bench.add_child(marker)
	marker.position.z = -0.18
	marker.add_to_group("seats")
	return marker


func _label(parent: Node3D, at: Vector3, text: String) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.text = text
	label.font_size = 24
	label.pixel_size = 0.012
	label.modulate = Color("fff0cb")
	label.outline_modulate = Color("201e2e")
	label.outline_size = 9
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 63
	parent.add_child(label)
	return label


func _pole(parent: Node3D, at: Vector3, text: String) -> Label3D:
	box(parent, at+Vector3.UP, Vector3(0.06,2,0.06), "metal-dark")
	return _label(parent, at+Vector3.UP*2, text)


func build() -> void:
	var m := MeshKit.new()
	# One continuous surface under the paving, with road markings just above.
	m.box(Vector3(-68,-0.5,-56),Vector3(62,0,63),"t_pavement")
	_solid(Vector3(-3,-0.25,3.5),Vector3(130,0.5,119))
	m.box(Vector3(-110,-1,-83),Vector3(105,-0.46,115),"water")
	for i in 190:
		var x := -69.0 - posmod(i*37, 87)/8.0 if i%2 else -76.0 + posmod(i*13, 147)
		var z := -55.0 + posmod(i*17, 119) if i%2 else 64.0 + posmod(i*7, 64)/5.0
		m.box(Vector3(x,-0.46,z),Vector3(x+1.6,-0.44,z+0.07),"glass" if i%3 else "slate")
	for i in Plan.ROADS.size():
		var r: Array = Plan.ROADS[i]
		var along := Vector3.RIGHT if r[2]>r[3] else Vector3.BACK
		var across := Vector3(along.z,0,along.x)
		var length := maxi(r[2],r[3])
		var w := mini(r[2],r[3])*0.5
		var centre := Vector3(r[0],0.008+i*0.002,r[1])
		var h := Vector3(r[2]*0.5,0,r[3]*0.5)
		m.box(centre-h-Vector3.UP*0.04,centre+h,"t_asphalt")
		for side in [-1,1]:
			var edge: Vector3 = centre+across*w*side
			m.box(edge-along*length*0.5-across*0.09,edge+along*length*0.5+across*0.09+Vector3.UP*0.02,"kerb")
		for j in range(2,length,4):
			var at := centre + along*(j-length*0.5)
			if w >= 2.9:
				m.box(at-along*0.7-across*0.055,at+along*0.7+across*0.055+Vector3.UP*0.012,"road-line")
			if j%16 == 6:
				var lamp := at-across*(w+0.6)
				if lamp.distance_to(Plan.point("home")) < 3 or lamp.distance_to(Vector3(3,0,3)) < 3:
					lamp.x -= 4.7
				_prop(self,PropKit.Kind.LAMP,lamp,90 if along.z else 0)
			elif j%16 == 14:
				_prop(self,PropKit.Kind.BIN,at+across*(w+0.6))
	for edge in [[-68,3,0.4,120],[-3,63,130,0.4],[62,3,0.4,120],[-3,-56,130,0.4]]:
		var loc := Vector3(edge[0],0.35,edge[1])
		var size := Vector3(edge[2],0.7,edge[3])
		m.box(loc-size/2,loc+size/2,"t_brick_dark")
		_solid(loc,size)
	# Railway viaduct, ring road and river skyline
	m.box(Vector3(-76,0,-61),Vector3(60,7,-56),"t_brick_dark")
	m.box(Vector3(62,0,-60),Vector3(70,6,63),"t_concrete")
	for x in range(-65,31,8):
		m.box(Vector3(x,0,-56),Vector3(x+6,3,-55.93),"metal-dark")
		for i in 12:
			var a := PI*i/12.0
			var b := PI*(i+1)/12.0
			var p := Vector3(x+3,3,-55.92)
			var va := Vector3(cos(a),sin(a),0)
			var vb := Vector3(cos(b),sin(b),0)
			m.poly([p,p+va*3,p+vb*3],"metal-dark")
			m.quad(p+va*3,p+va*3.4,p+vb*3.4,p+vb*3,"brick")
	for x in range(-80,82,6):
		var height := 4 + posmod(x*7,13)
		m.box(Vector3(x,-1,83),Vector3(x+5,height,88),"t_brick_dark")
		for y in range(2,height,3):
			m.box(Vector3(x+1,y,82.94),Vector3(x+3,y+1,83),"window-warm")
	var mesh := MeshInstance3D.new()
	mesh.mesh = m.build()
	add_child(mesh)
	add_child(train)
	for i in 3:
		box(train, Vector3(i*12,8.5,-57),Vector3(11.9,3,2.2),"cloth-burgundy")
		for j in 6:
			box(train,Vector3(i*12+j*1.8-4.5,8.8,-55.85),Vector3(1.35,1,0.1),"window-warm")
	for x in [-59,-48]:
		box(self,Vector3(x,-0.05,65),Vector3(9,1,1.9),"cloth-navy")
		box(self,Vector3(x,1,65),Vector3(7,1.4,1.6),"paint-oxblood")
		box(self,Vector3(x,1.8,65),Vector3(7.4,0.25,1.9),"frame")
		for n in 4:
			box(self,Vector3(x-2.6+n*1.6,1.2,64.16),Vector3(0.85,0.65,0.12),"window-warm")
	for point in [Vector3(-57,0,-46),Vector3(-49,0,-27),Vector3(-14,0,-23),Vector3(-36,0,16),
			Vector3(-36,0,39),Vector3(-46,0,55),Vector3(-12,0,30),Vector3(-9,0,19),
			Vector3(22,0,32),Vector3(29,0,21),Vector3(29,0,37),Vector3(38,0,28),Vector3(10,0,57)]:
		_prop(self,PropKit.Kind.TREE,point)
	for point in [Vector3(-46,0,58), Vector3(15,0,28), Vector3(23,0,17),Vector3(39,0,21),Vector3(-31,0,54)]:
		seat(point)
	_prop(self, PropKit.Kind.SHELTER, Vector3(48,0,4))
	_landmarks()
	for row in [[-20,-28,"Pottery Row"],[-20,-9,"Clay St"],[-20,-46,"Arches Lane"],[-14,3,"Cross Lane"],
			[-36,11,"Chapel St"],[30,11,"Civic St"],[38,3,"Station Rd"],[30,3,"Kiln Rd"],[-4,19,"Kiln Square"],
			[-35,57,"Basin Walk"],[-61,4,"Kiln Cut"],[30,-44,"Halt"],[9,58,"River Wend"]]:
		signs.append(_pole(self,Vector3(row[0],0,row[1]),row[2]))
	_label(self,Plan.point("home")+Vector3(0,2,-1.7),"No. 12")
	_label(self,Vector3(43,3.8,-50.7),"KILNSIDE   •   08 20")
	add_child(trolley)
	trolley.position = Vector3(-68.7,-0.42,45)
	fitting(trolley, RoomKit.Kind.TROLLEY,Vector3.ZERO)
	add_child(festival)
	festival.hide()
	for p in [Vector3(-33,0,55), Vector3(-33,0,43), Vector3(-33,0,31), Vector3(-33,0,17),
			Vector3(-23,0,11), Vector3(-10,0,11), Vector3(4,0,17), Vector3(10,0,26)]:
		_string(festival,p,9)
		_glow(festival,p+Vector3.UP*3)


func _landmarks() -> void:
	add_child(kiln)
	kiln.position = Vector3(9,0,22)
	_solid(Vector3(9,1,22),Vector3(3.3,2,3.3))
	box(kiln,Vector3.UP*0.5,Vector3(3.4,1,3.4),"stone")
	for i in 14:
		var tube := CylinderMesh.new()
		tube.bottom_radius = 1.6 - i*0.05
		tube.top_radius = tube.bottom_radius - 0.05
		tube.height = 1
		tube.radial_segments = 12
		tube.material = KitMaterials.get_material("t_brick_dark" if i%4 == 0 else "t_brick")
		var ring := MeshInstance3D.new()
		ring.mesh = tube
		ring.position.y = i+1.5
		kiln.add_child(ring)
	_label(kiln,Vector3(0,1.8,1.65),"1842")
	# Church bell tower and school yard
	box(self,Vector3(-19,5,28),Vector3(4,10,4),"t_brick")
	box(self,Vector3(-19,10,28),Vector3(4.5,0.6,4.5),"slate")
	box(self,Vector3(-19,11,28),Vector3(0.25,2.8,0.25),"stone")
	box(self,Vector3(-19,11.4,28),Vector3(1.6,0.24,0.25),"stone")
	for i in 6:
		box(self,Vector3(-38,0.04,26+i),Vector3(1.3,0.025,0.06),"road-line")
	for i in 9:
		box(self,Vector3(-36,0.6,24+i*0.5),Vector3(0.08,1.2,0.08),"metal-dark")
	box(self,Vector3(-36,1,26),Vector3(0.1,0.1,4.2),"metal-dark")
	var car := Vector3(-39,0,18)
	box(self,car+Vector3.UP*0.6,Vector3(1.8,0.8,3.7),"cloth-burgundy")
	box(self,car+Vector3.UP*1.2,Vector3(1.6,0.65,2.3),"glass")
	for x in [-0.88,0.88]:
		for z in [-1.1,1.1]:
			box(self,car+Vector3(x,0.35,z),Vector3(0.22,0.7,0.7),"metal-dark")


func _process(delta: float) -> void:
	train.position.x = wrapf(train.position.x+delta*10,-175,73)


func cut_away(eye: Vector3, end: Vector3) -> void:
	kiln.visible = AABB(Vector3(7,0,20),Vector3(4,15,4)).intersects_segment(eye,end) == null


func shutter(b: Building) -> void:
	b.add_child(shutter_panel)
	# Separate from the static bake so opening the shop doesn't need a rebake.
	_shutter_body = _solid(Vector3(3.5,1.35,0.24),Vector3(6.4,2.7,0.08),shutter_panel)
	_shutter_body.collision_layer = 4
	for row in 21:
		box(shutter_panel,Vector3(3.5,0.064+row*0.128,0.24),Vector3(6.4,0.124,0.08),"slate" if row%2 else "concrete-dark")
	_label(shutter_panel,Vector3(3.5,1.6,0.32),"LYLE'S   /   EST. 2009")


func _glow(parent: Node3D, at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color("ffac56")
	light.light_energy = 2.1
	light.omni_range = 7
	parent.add_child(light)


func _string(parent: Node3D, centre: Vector3, count: int) -> void:
	for i in count:
		var offset := i-(count-1)*0.5
		var p := centre + Vector3(offset,3+offset*offset*0.027,0)
		box(parent,p,Vector3(1.03,0.035,0.035),"metal-dark").rotation.z = offset*0.054
		box(parent,p-Vector3.UP*0.17,Vector3(0.21,0.31,0.21),LIGHTS[i%4])
	for side in [-1,1]:
		box(parent,centre+Vector3(side*count*0.5,1.8,0),Vector3(0.06,3.6,0.06),"wood")


func _plant(parent: Node3D, p: Vector3) -> void:
	box(parent,p+Vector3.UP*0.2,Vector3(2.2,0.4,0.8),"wood")
	for j in 7:
		var loc := p+Vector3(j*0.29-0.9,0.5,0.1*sin(j))
		box(parent,loc,Vector3(0.3,0.4,0.36),"foliage")
		box(parent,loc+Vector3.UP*0.23,Vector3(0.16,0.15,0.15),["cloth-mustard","cloth-burgundy","cloth-cream"][j%3])


func reflect(s: StoryState) -> void:
	var id := s.story.id
	if id == &"fiona":
		shutter_panel.visible = s.state < StoryState.State.ACCEPTING
		_shutter_body.collision_layer = 4 if shutter_panel.visible else 0
	if not s.is_done() or changes.has(id):
		return
	var piece := Node3D.new()
	piece.name = id
	add_child(piece)
	changes[id] = piece
	piece.position = Plan.point(s.story.contribution.place if s.story.required else s.story.place)
	match id:
		&"edna", &"sofia":
			for x in [-1,1]:
				fitting(piece,RoomKit.Kind.CHAIR,Vector3(x,0,1))
			fitting(piece,RoomKit.Kind.FOLDING_TABLE,Vector3(0,0,1))
			box(piece,Vector3(0,0.9,1.35),Vector3(0.26,0.32,0.24),"frame")
			if id == &"sofia":
				_string(piece,Vector3(0,0,2),9)
		&"dev": _string(piece,Vector3(0,0,-1),13)
		&"kez":
			for i in 6:
				var p := Vector3(i*1.25-3,1+sin(i)*0.35,-4.88)
				box(piece,p,Vector3(1,1.8,0.1),["cloth-mustard","paint-green","cloth-burgundy"][i%3])
				box(piece,p+Vector3.UP,Vector3(0.7,0.78,0.12),"skin-%d" % (i%5+1))
				for side in [-1,1]:
					box(piece,p+Vector3(side*0.19,1,0.08),Vector3(0.09,0.1,0.04),"metal-dark")
		&"leon":
			for sign in signs:
				sign.text = "•  "+sign.text.to_upper()+"  •"
				sign.modulate = Color("ffb663")
		&"winston":
			piece.position = Vector3(5,0,0.6)
			_pole(piece,Vector3.ZERO,"Warm space • Kettle's on")
			seat(Vector3(0,0,1),piece)
		&"fiona": _pole(piece,Vector3(2,0,0),"Pay what you can till noon")
		&"gary":
			_pole(piece,Vector3(0,0,-1),"Saturday market")
			for x in [-3,2]:
				fitting(piece,RoomKit.Kind.FOLDING_TABLE,Vector3(x,0,0))
				for i in 7:
					box(piece,Vector3(x+i*0.3-0.9,2,0.2),Vector3(0.3,0.1,1.6),"frame" if i%2 else "paint-oxblood")
				for dx in [-0.8,0.8]:
					box(piece,Vector3(x+dx,1,0.3),Vector3(0.05,2,0.05),"wood")
		&"nadia":
			seat(Vector3(0,0,2),piece)
			_pole(piece,Vector3(-1,0,2),"Free lifts • Health centre")
		&"iris":
			for i in 6:
				fitting(piece,RoomKit.Kind.CHAIR,Vector3(i-2,0,2)).rotation.y = PI
			box(piece,Vector3(0,0.04,1),Vector3(5,0.025,0.08),"frame")
		&"pete":
			for x in [-3,3]: _plant(piece,Vector3(x,0,-1))
		&"ruth":
			fitting(piece,RoomKit.Kind.SHELVES,Vector3(1,0,2)).rotation.y = -PI/2
			_label(piece,Vector3(1,2.4,1),"Open late Thursdays")
		&"malcolm": _pole(piece,Vector3(1,0,1),"Kilnside Office • CVs and forms")
		&"priya": _pole(piece,Vector3(3,0,0),"Play here")
		&"hamid":
			for x in [1,4]:
				_plant(piece,Vector3(x,0,1))
				_plant(piece,Vector3(x,0,-1))
			box(piece,Vector3(7,1,0),Vector3(3,2,3),"glass")
			for j in 5:
				box(piece,Vector3(5.5+0.75*j,1,1.51),Vector3(0.08,2,0.08),"frame")
		&"callum":
			_string(piece,Vector3(0,0,2),11)
			box(piece,Vector3(-8,0.2,4),Vector3(3.2,0.7,0.5),"wood")
		&"ball":
			for x in [-1,1]:
				box(piece,Vector3(x,0.7,-0.86),Vector3(0.07,1.4,0.07),"frame")
			box(piece,Vector3(0,1.4,-0.86),Vector3(2,0.07,0.07),"frame")
		&"train": _pole(piece,Vector3(-71,0,15),"SOLD")
		&"book": fitting(piece,RoomKit.Kind.SHELVES,Vector3(1,0,1))
		&"trolley":
			trolley.position = piece.position + Vector3.LEFT
			fitting(trolley,RoomKit.Kind.PLANT,Vector3(0,0.6,0))
	_glow(piece,Vector3(0,2.7,0))


func lantern(actor: CharacterModel, i: int) -> void:
	var light := Node3D.new()
	light.name = "Lantern"
	actor.add_child(light)
	box(light,Vector3.ZERO,Vector3(0.26,0.32,0.26),LIGHTS[i%4])
	for side in [-1,1]:
		box(light,Vector3.UP*0.18*side,Vector3(0.29,0.042,0.29),"wood")
		box(light,Vector3(0.095*side,0.26,0),Vector3(0.021,0.18,0.022),"wood")
	box(light,Vector3.UP*0.35,Vector3(0.21,0.02,0.02),"wood")
	var lamp := OmniLight3D.new()
	lamp.light_color = Palette.color(LIGHTS[i%4])
	lamp.light_energy = 0.9
	lamp.omni_range = 2.8
	light.add_child(lamp)
