extends Node3D
## Static street dressing is batched by material. Large objects have simple
## footprints so the route planner and keyboard walking agree.
const Art = preload("res://scripts/kilnside/street_art.gd")
const Plan = preload("res://scripts/kilnside/plan.gd")
var m := MeshKit.new()
var art: Art
var rng := RandomNumberGenerator.new()
var lamps: Array[OmniLight3D] = []


func build(street: Art) -> void:
	art = street
	rng.seed = 1982
	_paving()
	_houses()
	_shop_windows()
	_basin()
	_square()
	_cars()
	var mesh := MeshInstance3D.new()
	mesh.mesh = m.build()
	add_child(mesh)
	m = null


func _block(p: Vector3,size: Vector3,tone: String) -> void:
	m.box(p-size*0.5,p+size*0.5,tone)


func _light(p: Vector3, color: String, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(color)
	lamp.position = p
	lamp.light_energy = energy
	lamp.set_meta("power",energy)
	lamp.omni_range = reach
	lamps.append(lamp)
	add_child(lamp)


func light_level(twilight: float) -> void:
	for lamp in lamps:
		lamp.light_energy = lamp.get_meta("power")*lerpf(0.35,1.0,twilight)


func _paving() -> void:
	# Leave routes through the junctions free of double yellow lines.
	for x in [-47,-19,-7,14,30,38]:
		for i in 8:
			_block(Vector3(x,0.041,4.55+i*0.7),Vector3(2.4,0.012,0.33),"road-line")
	for z in [4.23,9.78]:
		for x in range(-65,58):
			if abs(x+17)<3 or abs(x-34)<4 or abs(x+33)<3:
				continue
			for i in 2:
				_block(Vector3(x+0.5,0.03,z+i*0.102),Vector3(0.99,0.008,0.055),"cloth-mustard")
			if x%9 == 0:
				_block(Vector3(x,0.035,z),Vector3(0.6,0.018,0.4),"metal-dark")
				for j in 6:
					_block(Vector3(x-0.25+j*0.1,0.05,z),Vector3(0.032,0.014,0.33),"slate")
	# Leaf clusters along kerbs and scraps pressed into the wet ground.
	for i in 136:
		var x := rng.randf_range(-60,48)
		var z: float = [3.7,10.5,-32.3,-13.1,25.8,46.8,56.8][i%7]
		for j in rng.randi_range(4,13):
			var p := Vector3(x+rng.randfn(0,0.68),0.048,z+rng.randfn(0,0.38))
			var a := Vector3(0.059,0,rng.randf_range(-0.09,0.09))
			var b := Vector3(-a.z,0,a.x)*0.45
			m.quad(p-a,p+b,p+a,p-b,["rust","cloth-olive","cloth-mustard","soil"][j%4])
	for p in [Vector3(-10,0,19),Vector3(25,0,28),Vector3(-14,0,46),Vector3(-51,0,26),Vector3(20,0,-23),Vector3(50,0,8)]:
		_block(p,Vector3(8,0.045,11),"grass")
		for i in 80:
			var at: Vector3 = p+Vector3(rng.randf_range(-4,4),0.04,rng.randf_range(-5,5))
			_block(at,Vector3(0.17,0.04,0.06),"cloth-olive" if i%3 else "foliage")
		for side in [-1,1]:
			var edge: Vector3 = p+Vector3(side*3.86,0,0)
			_block(edge,Vector3(0.35,0.19,11),"stone")
			for i in range(-4,5):
				_block(edge+Vector3(0,0.18,i),Vector3(0.35,0.19,0.89),"foliage")


func _pot(p: Vector3,seed_value: int) -> void:
	_block(p+Vector3.UP*0.18,Vector3(0.39,0.36,0.39),"rust")
	_block(p+Vector3.UP*0.34,Vector3(0.46,0.09,0.46),"brick-dark")
	for i in 5:
		var leaf := p+Vector3(cos(i*2.7)*0.18,0.45+i*0.037,sin(i*2.7)*0.19)
		_block(leaf,Vector3(0.24,0.19,0.23),"grass" if i%2 else "foliage")
		_block(leaf+Vector3.UP*0.105,Vector3(0.093,0.09,0.08),["cloth-mustard","cloth-cream","paint-oxblood"][posmod(i+seed_value,3)])


func _houses() -> void:
	for z in [-35,-16]:
		for x in [-62,-51,-40,-30,-12,-2,8]:
			if x == -51 and z == -16:
				continue
			for offset in [0,5]:
				var p := Vector3(x+offset,0,z)
				_pot(p+Vector3(2,0,0.48),x)
				_block(p+Vector3(1.14,0.04,0.71),Vector3(1.19,0.06,0.37),"soil")
				_block(p+Vector3(1.92,1.82,0.13),Vector3(0.14,0.26,0.15),"window-warm")
				_block(p+Vector3(1.92,2.0,0.13),Vector3(0.23,0.1,0.23),"metal-dark")
				if posmod(x+offset,3) == 1:
					_light(p+Vector3(1.9,1.9,0.53),"ff9d4c",1.14,4.0)
				var rail := p+Vector3(3.66,0.5,1.15)
				_block(rail,Vector3(2.46,0.057,0.056),"metal-dark")
				for i in 9:
					_block(rail+Vector3(i*0.3-1.2,-0.17,0),Vector3(0.043,0.68,0.043),"metal-dark")
				_block(rail+Vector3(0,-0.36,-0.57),Vector3(2.42,0.28,1.0),"t_brick_dark")
				for i in 6:
					_block(rail+Vector3(i*0.38-0.98,-0.12,-0.53),Vector3(0.41,rng.randf_range(0.2,0.46),0.53),"foliage" if i%3 else "grass")
	# Wash lines across the yards, supported at the ends.
	for z in [-43,-24]:
		for x in [-43,-28,-10]:
			_block(Vector3(x,3.8,z),Vector3(9,0.032,0.032),"metal-dark")
			for side in [-4.5,4.5]:
				_block(Vector3(x+side,1.94,z),Vector3(0.07,3.88,0.07),"wood")
			for i in 8:
				var p := Vector3(x-3+i*0.84,3.44,z)
				_block(p,Vector3(0.61,0.76,0.05),["frame","cloth-denim","cloth-burgundy","cloth-cream"][posmod(x+i,4)])
				_block(p+Vector3(0.15,0.36,0),Vector3(0.05,0.12,0.09),"wood")


func _shop_windows() -> void:
	# Two tubes around the laundry sign and a projecting washing-machine sign.
	for y in [2.91,3.48]:
		_block(Vector3(3.5,y,0.29),Vector3(6.7,0.042,0.048),"neon-rose")
	_light(Vector3(4.4,2.9,1.0),"ff446e",2.4,5.6)
	_light(Vector3(1.13,2.2,0.86),"45caff",2.2,4.8)
	for x in [0.23,6.81]:
		_block(Vector3(x,1.58,0.18),Vector3(0.065,2.5,0.04),"neon-cyan")
	var center := Vector3(6.16,2.24,0.33)
	_block(center,Vector3(0.91,0.97,0.09),"cloth-navy")
	_block(center+Vector3.UP*0.37,Vector3(0.77,0.055,0.119),"neon-cyan")
	for i in 24:
		var angle := TAU*i/24
		_block(center+Vector3(cos(angle)*0.275,sin(angle)*0.275-0.04,0.07),Vector3(0.069,0.068,0.04),"neon-cyan")
	for i in 9:
		_block(center+Vector3(i*0.055-0.22,sin(i*0.86)*0.04-0.09,0.07),Vector3(0.054,0.041,0.04),"neon-rose")
	for x in [7.6,10.5,13.4]:
		_block(Vector3(x,2.72,0.41),Vector3(0.41,0.13,0.43),"metal-dark")
		_block(Vector3(x,2.63,0.48),Vector3(0.24,0.076,0.25),"window-warm")
		_light(Vector3(x,2.36,0.76),"ff9e44",1.9,5.6)
	_pot(Vector3(6.7,0,0.68),1)
	_pot(Vector3(13.31,0,0.73),0)
	for x in [-35,-9,16,20,43]:
		for i in 3:
			var p := Vector3(x+0.78*i,0.29,0.74)
			_block(p,Vector3(0.72,0.54,0.71),"wood")
			for j in 3:
				_block(p+Vector3(0,j*0.17-0.18,0.363),Vector3(0.71,0.024,0.03),"bark")
			for j in 9:
				_block(p+Vector3((j%3)*0.19-0.19,0.29,0.2*floori(j/3.0)-0.2),Vector3(0.19,0.18,0.19),["cloth-mustard","paint-oxblood","grass"][i])
		_light(Vector3(x,2,1.6),"ffa963",2.0,5.5)
	for spec in [[-37,0],[-45,0],[24,0],[36,-51],[-49,-16],[-26,53]]:
		var loc := Vector3(spec[0],0,spec[1])
		_block(loc+Vector3(0,1.93,0.29),Vector3(2.2,0.085,0.08),"neon-rose")
		_light(loc+Vector3(0,2.3,1.14),"ff625c",1.65,4.8)


func _basin() -> void:
	for i in 131:
		var p := Vector3(-67+i,0.015,61.42)
		_block(p,Vector3(0.97,0.03,2.73),"wood" if i%7 else "bark")
		for edge in [-1,1]:
			_block(p+Vector3(0,0.04,edge*1.03),Vector3(0.084,0.024,0.074),"metal-dark")
		if i%6 == 1:
			_block(p+Vector3(0,0.53,1.33),Vector3(0.24,1.09,0.24),"bark")
			_block(p+Vector3(0,1.1,1.33),Vector3(0.31,0.12,0.31),"kerb")
			_block(p+Vector3(0,0.94,1.33),Vector3(0.26,0.07,0.26),"lamp-sodium")
			if i%12 == 1:
				_light(p+Vector3(0,1.4,1.13),"ffae64",1.8,6)
	for i in 55:
		var p := Vector3(-66+rng.randf_range(0,75),-0.43,63.4+rng.randf_range(0,6))
		_block(p,Vector3(0.6,0.025,0.065),"screen-cold" if i%4 else "window-warm")
	for i in 5:
		var p := Vector3(-29+i*2.34,0,57.5)
		_block(p+Vector3.UP*0.79,Vector3(1.09,0.091,0.82),"wood")
		_block(p+Vector3.UP*0.4,Vector3(0.15,0.78,0.15),"metal-dark")
		_block(p+Vector3.UP*0.96,Vector3(0.12,0.23,0.12),"ember")
		for side in [-1,1]:
			_block(p+Vector3(0,0.41,0.79*side),Vector3(0.48,0.08,0.43),"paint-green")
			for x in [-0.16,0.16]:
				_block(p+Vector3(x,0.21,0.79*side),Vector3(0.046,0.42,0.046),"metal-dark")
	_light(Vector3(-24,2.12,54.1),"ffb555",2.8,6.8)


func _square() -> void:
	# Inlaid arcs, laid as individual wedge-shaped pieces around the kiln.
	var p := Vector3(9,0.03,22)
	for r in [2.8,3.2,6.7,7.2,10.0,10.55]:
		var count := roundi(r*7)
		for j in count:
			var ang := j*TAU/count
			var a := Vector3(sin(ang),0,cos(ang))
			var b := Vector3(sin(ang+TAU/count-0.009),0,cos(ang+TAU/count-0.009))
			m.quad(p+a*r,p+a*(r+0.33),p+b*(r+0.33),p+b*r,"rust" if j%5 else "render-cream")
	for x in [-5,3,18,26]:
		for z in [15,32]:
			art._plant(self,Vector3(x,0,z))
			_light(Vector3(x,2.5,z),"f3ab53",2.4,6.0)
	_light(Vector3(0,2.9,23),"ffc96a",2.95,6.4)
	_light(Vector3(9,1.8,24.3),"ff621f",2.7,5.0)
	_light(Vector3(40,2.5,21),"55bfff",2.7,6.0)


func _cars() -> void:
	for spec in [[-44,5.45,"cloth-burgundy"],[20,8.48,"cloth-denim"],[-25,-29,"paint-green"],[-49,-10.7,"cloth-navy"],[29,-30,"cloth-mustard"],[28,-37,"cloth-charcoal"],[-35,44,"cloth-denim"]]:
		var p := Vector3(spec[0],0,spec[1])
		var north := p.x == 29 or p.x == 28 or p.x == -35
		var paint: String = spec[2]
		m.xf = func(v: Vector3): return p + (Vector3(v.z,v.y,-v.x) if north else v)
		_block(Vector3(0,0.63,0),Vector3(3.88,0.67,1.64),paint)
		_block(Vector3(-0.22,1.13,0),Vector3(2.54,0.67,1.46),"glass")
		_block(Vector3(-0.22,1.49,0),Vector3(2.54,0.09,1.5),paint)
		for side in [-1,1]:
			_block(Vector3(1.95,0.7,0.55*side),Vector3(0.06,0.16,0.31),"window-warm")
			_block(Vector3(-1.95,0.72,0.55*side),Vector3(0.06,0.23,0.32),"paint-oxblood")
			_block(Vector3(1.95*side,0.46,0),Vector3(0.085,0.119,1.66),"metal-dark")
			for dx in [-1.46,-0.28,1.02]:
				_block(Vector3(dx,1.17,0.735*side),Vector3(0.092,0.61,0.046),paint)
			for dx in [-1.26,1.24]:
				_block(Vector3(dx,0.34,0.8*side),Vector3(0.59,0.64,0.21),"hair-black")
				_block(Vector3(dx,0.34,0.909*side),Vector3(0.35,0.36,0.05),"concrete")
		if north:
			_block(Vector3(0,1.62,0),Vector3(0.41,0.19,0.75),"lamp-sodium")
		art._solid(p+Vector3.UP*0.72,Vector3(1.7,1.44,4) if north else Vector3(4,1.44,1.7))
	m.xf = func(v: Vector3): return v
