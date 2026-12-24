extends Node3D
## The 14, eastbound along Kiln Road every twenty minutes. It goes round the
## parked car, waits at the stop, and stops for anyone in its way.
const EVERY := 20
const CRUISE := 8.0
const WAIT := 4.0
## Where the front door meets the stop, along Kiln Road.
const STOP_X := -15.3

var watch: Array = []
var _route := Curve3D.new()
var _along := 0.0
var _speed := 0.0
var _stop := 0.0  # The stop's place along the route.
var _wait := 0.0
var _served := false
var _held := false  # Someone is getting on.
var _last := -1


func setup(people: Array) -> void:
	watch = people
	var bend := Vector3(3, 0, 0)
	for p in [Vector3(-62, 0, 5.75), Vector3(-56, 0, 5.75), Vector3(-49, 0, 8.1), Vector3(-39, 0, 8.1), Vector3(-32, 0, 5.75), Vector3(60, 0, 5.75)]:
		_route.add_point(p, -bend, bend)
	_stop = _route.get_closest_offset(Vector3(STOP_X, 0, 5.75))
	_build()
	Lighting.moving(self)
	hide()


func update(delta: float, running: bool) -> void:
	if not running and not _held:
		return
	var turn := floori(Clock.minute / float(EVERY))
	if not visible:
		if _last >= 0 and turn != _last:
			_start(0.0)
		_last = turn
		return
	_last = turn
	if _wait > 0.0:
		if not _held:
			_wait -= delta
		return
	var want := CRUISE
	if not _served:
		var left := _stop - _along
		want = minf(CRUISE, sqrt(maxf(0.0, left) * 5.0) + 0.25)
		if left < 0.12:
			_served = true
			_speed = 0.0
			_wait = WAIT
			return
	if _blocked():
		want = 0.0
	_speed = move_toward(_speed, want, delta * (9.0 if want < _speed else 3.0))
	_along += _speed * delta
	if _along >= _route.get_baked_length():
		hide()
		return
	_place()


func _start(along: float) -> void:
	_along = along
	_speed = CRUISE
	_served = false
	_wait = 0.0
	_place()
	show()


func _place() -> void:
	var at := _route.sample_baked(_along)
	var ahead := _route.sample_baked(minf(_along + 0.6, _route.get_baked_length())) - at
	position = at
	if ahead.length() > 0.01:
		rotation.y = atan2(-ahead.z, ahead.x)


func _blocked() -> bool:
	for who: Node3D in watch:
		if not is_instance_valid(who) or not who.visible:
			continue
		var p := to_local(who.global_position)
		if p.x > 3.5 and p.x < 8.5 and absf(p.z) < 1.6:
			return true
	return false


## Brings the bus to the stop, soon if it isn't due, and holds it there.
func board() -> void:
	_held = true
	if not visible or _along > _stop + 0.2:
		_start(maxf(0.0, _stop - 24.0))
	while not _served:
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout


func leave() -> void:
	_wait = 0.0
	# Keep it moving while the clock is held for the ride.
	await get_tree().create_timer(2.5).timeout
	_held = false


func _build() -> void:
	var m := MeshKit.new()
	const L := 4.4
	const W := 1.2
	m.box(Vector3(-L, 0.35, -W), Vector3(L, 1.25, W), "paint-oxblood")
	m.box(Vector3(-L, 1.25, -W), Vector3(L, 1.33, W), "render-cream")
	m.box(Vector3(-L + 0.03, 1.33, -W + 0.03), Vector3(L - 0.03, 2.35, W - 0.03), "slate")
	m.box(Vector3(-L, 2.35, -W), Vector3(L, 2.85, W), "paint-oxblood")
	m.box(Vector3(-L + 0.2, 2.85, -W + 0.15), Vector3(L - 0.2, 2.95, W - 0.15), "concrete-dark")
	for side in [-1, 1]:
		var z: float = W * side
		for i in 6:
			var x := -L + 0.18 + i * 1.18
			m.box(Vector3(x, 1.4, minf(z, z - 0.04 * side)), Vector3(x + 1.04, 2.3, maxf(z, z - 0.04 * side)), "window-warm")
		for i in 7:
			var x := -L + i * 1.18
			m.box(Vector3(x, 1.33, minf(z, z - 0.05 * side)), Vector3(x + 0.16, 2.35, maxf(z, z - 0.05 * side)), "paint-oxblood")
		for x in [-2.7, 2.6]:
			m.box(Vector3(x - 0.5, 0.04, z - 0.26 if side > 0 else z - 0.02), Vector3(x + 0.5, 0.94, z + 0.02 if side > 0 else z + 0.26), "hair-black")
			m.box(Vector3(x - 0.24, 0.26, z + 0.02 if side > 0 else z - 0.04), Vector3(x + 0.24, 0.74, z + 0.04 if side > 0 else z - 0.02), "render-grey")
	# The door, on the pavement side, near the front.
	m.box(Vector3(3.3, 0.4, -W - 0.03), Vector3(4.2, 2.35, -W), "metal-dark")
	for x in [3.36, 3.79]:
		m.box(Vector3(x, 0.5, -W - 0.04), Vector3(x + 0.36, 2.25, -W - 0.03), "window-warm")
	# Front and back: screen, lamps, number.
	m.box(Vector3(L, 1.3, -W + 0.12), Vector3(L + 0.03, 2.3, W - 0.12), "glass")
	m.box(Vector3(L, 2.42, -0.9), Vector3(L + 0.03, 2.78, 0.9), "slate", [], {"right": RoomKit.text_face("14 KILN ROAD", 1.8, 0.36, "slate", "lamp-sodium")})
	m.box(Vector3(-L - 0.03, 1.45, -0.8), Vector3(-L, 2.2, 0.8), "glass")
	for z in [-0.95, 0.65]:
		m.box(Vector3(L, 0.62, z), Vector3(L + 0.05, 0.86, z + 0.3), "lamp-sodium")
		m.box(Vector3(-L - 0.04, 0.7, z), Vector3(-L, 0.92, z + 0.3), "neon-rose")
	m.box(Vector3(L, 0.35, -W), Vector3(L + 0.08, 0.55, W), "metal-dark")
	var body := MeshInstance3D.new()
	var look := RoomKit.sign_overrides(m)
	# Big windows: lit from inside, but not as bright as a lamp.
	var pane := KitMaterials.flat("window-warm").duplicate() as ShaderMaterial
	pane.set_shader_parameter("emission_energy", 0.45)
	pane.set_shader_parameter("albedo", Color(0.35, 0.3, 0.22))
	look["window-warm"] = pane
	body.mesh = m.build(look)
	add_child(body)
	for z in [-0.8, 0.8]:
		var lamp := Lighting.lamp(Color("ffd890"), 1.3, 5.0)
		lamp.position = Vector3(L + 1.0, 0.8, z)
		add_child(lamp)
