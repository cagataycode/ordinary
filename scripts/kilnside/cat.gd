extends Node3D
## The ginger cat outside the Mini Market. It keeps its distance until it has
## been fed; after three days of meals it follows the hero about.
const SPOTS := [
	Vector3(-6.9, 0, 1.9), Vector3(-0.9, 0, 1.6), Vector3(6.4, 0, 1.6), Vector3(-9.4, 0, 1.7),
	Vector3(3.0, 0, 10.9), Vector3(-7.4, 0, 11.4), Vector3(14.2, 0, 1.9),
]
const WALK := 1.0
const TROT := 3.2
const FULL := 3

var meals := 0
var _fed_day := -1
var _hero: Player
var _path := PackedVector3Array()
var _step := 0
var _rest := 4.0
var _trot := false
var _time := 0.0
var _sit := 1.0
var _body := Node3D.new()
var _head := Node3D.new()
var _legs: Array[Node3D] = []
var _tail: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()


func setup(hero: Player) -> void:
	_hero = hero
	_rng.randomize()
	position = SPOTS[0]
	_build()
	Lighting.moving(self)


func update(delta: float, playing: bool) -> void:
	var near := global_position.distance_to(_hero.global_position)
	visible = playing and near < 30
	if not playing:
		return
	_time += delta
	var going := _step < _path.size()
	if going:
		var to := _path[_step] - global_position
		to.y = 0
		var pace := TROT if _trot else WALK
		if to.length() < 0.08:
			_step += 1
		else:
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 1.0 - exp(-9.0 * delta))
			global_position += to.normalized() * minf(to.length(), pace * delta)
		if _follows() and near < 1.2 and not _trot:
			_path.clear()
	else:
		_rest -= delta
		if meals == 0 and near < 2.2 and _hero.is_moving() and _hero.hurrying:
			shy()
		elif _follows() and near > 2.4:
			_go(_hero.global_position + (global_position - _hero.global_position).normalized() * 1.1, near > 5.0)
		elif _rest <= 0.0:
			_rest = _rng.randf_range(9, 22)
			if not _follows():
				_go(SPOTS[_rng.randi() % SPOTS.size()], false)
		elif near < 4.0:
			var to := _hero.global_position - global_position
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 1.0 - exp(-2.0 * delta))
	if visible:
		_pose(delta, _step < _path.size())


func _follows() -> bool:
	return meals >= FULL and _hero.global_position.distance_to(SPOTS[0]) < 60


func _go(to: Vector3, fast: bool) -> void:
	_path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, to, true)
	_step = 0
	_trot = fast


## Ducks away to the furthest of its places nearby.
func shy() -> void:
	var best: Vector3 = SPOTS[0]
	var score := -INF
	for s: Vector3 in SPOTS:
		var d := s.distance_to(_hero.global_position) - absf(s.distance_to(global_position) - 5.0)
		if d > score:
			score = d
			best = s
	_go(best, true)
	_rest = 12.0


func stay(seconds: float) -> void:
	_path.clear()
	_rest = maxf(_rest, seconds)


## One meal a day counts. Returns what the hero sees.
func feed(day: int) -> String:
	stay(9.0)
	if day == _fed_day:
		return "It eats that too, to be polite."
	_fed_day = day
	meals = mini(meals + 1, FULL)
	return ["It eats, one eye on me.", "It eats, and doesn't mind me watching.", "It bumps my hand first. Then it eats."][meals - 1]


func snapshot() -> Dictionary:
	return {meals = meals, day = _fed_day}


func restore(saved: Dictionary) -> void:
	meals = clampi(saved.get("meals", 0), 0, FULL)
	_fed_day = saved.get("day", -1)


# --- its body -------------------------------------------------------------------------

func _pose(delta: float, going: bool) -> void:
	_sit = move_toward(_sit, 0.0 if going else 1.0, delta * 3.0)
	var beat := floorf(_time * 12.0) / 12.0 * (15.0 if _trot else 8.5)  # Stepped like everyone else.
	# Sitting: the back end drops and the chest comes up over the front paws.
	_body.position = Vector3(0, lerpf(0.21, 0.165, _sit), lerpf(0, -0.03, _sit))
	_body.rotation.x = lerpf(0, -0.78, _sit)
	_head.position = Vector3(0, lerpf(0.29, 0.385, _sit), lerpf(0.2, 0.115, _sit))
	_head.rotation.y = sin(_time * 0.7) * 0.35 * _sit
	for i in 4:
		var front := i < 2
		var swing := sin(beat + (0.0 if i in [0, 3] else PI)) * 0.55 * (1.0 - _sit)
		_legs[i].position.y = lerpf(0.2, 0.22 if front else 0.09, _sit)
		_legs[i].position.z = lerpf(0.13 if front else -0.14, 0.1 if front else -0.03, _sit)
		_legs[i].rotation.x = swing + (0.0 if front else lerpf(0, -1.35, _sit))
	var lift := lerpf(0.9 if meals > 0 else 0.35, -0.12, _sit)
	for i in _tail.size():
		_tail[i].rotation.x = (lift if i == 0 else lerpf(0.22, 0.05, _sit))
		_tail[i].rotation.y = sin(_time * 2.2 - i * 0.8) * 0.28


func _build() -> void:
	const COAT := "rust"
	const PALE := "render-cream"
	add_child(_body)
	_shell(_body, [[-0.2, 0.0, 0.03], [-0.17, 0.0, 0.075], [-0.07, -0.004, 0.083], [0.05, 0.0, 0.074], [0.14, 0.008, 0.07], [0.19, 0.02, 0.035]], COAT)
	for z in [-0.12, -0.05, 0.02]:
		_part(_body, Vector3(0, 0.077, z), Vector3(0.085, 0.012, 0.024), "hair-auburn")
	add_child(_head)
	_shell(_head, [[-0.055, 0, 0.032], [-0.03, 0, 0.056], [0.015, 0, 0.06], [0.045, -0.008, 0.043], [0.068, -0.016, 0.02]], COAT)
	_shell(_head, [[0.036, -0.02, 0.03], [0.062, -0.021, 0.026], [0.076, -0.02, 0.012]], PALE)
	_part(_head, Vector3(0, -0.009, 0.077), Vector3(0.016, 0.01, 0.008), "neon-rose")
	for side in [-1, 1]:
		var ear := MeshKit.new()
		var foot := Vector3(0.034 * side, 0.036, -0.004)
		var tip := foot + Vector3(0.014 * side, 0.062, -0.004)
		var ring := [foot + Vector3(-0.024, 0, 0.012), foot + Vector3(0.024, 0, 0.012), foot + Vector3(0, 0, -0.022)]
		for i in 3:
			ear.poly([ring[i], ring[(i + 1) % 3], tip], COAT)
		_add(_head, ear)
		_part(_head, Vector3(0.026 * side, 0.012, 0.054), Vector3(0.016, 0.02, 0.012), "slate")
		_part(_head, Vector3(0.026 * side, 0.016, 0.06), Vector3(0.006, 0.008, 0.004), "road-line")
	for i in 4:
		var leg := Node3D.new()
		add_child(leg)
		leg.position.x = 0.042 * (1 if i % 2 else -1)
		_part(leg, Vector3(0, -0.08, 0), Vector3(0.036, 0.18, 0.042), COAT)
		_part(leg, Vector3(0, -0.185, 0.008), Vector3(0.04, 0.032, 0.058), PALE)
		_legs.append(leg)
	var hold := _body
	for i in 5:
		var link := Node3D.new()
		hold.add_child(link)
		link.position = Vector3(0, 0.02, -0.18) if i == 0 else Vector3(0, 0, -0.066)
		_part(link, Vector3(0, 0, -0.033), Vector3(0.032, 0.032, 0.074), PALE if i == 4 else ("hair-auburn" if i % 2 else COAT))
		_tail.append(link)
		hold = link


# A rounded body from rings along Z: [z, y, radius] each.
func _shell(parent: Node3D, rings: Array, tone: String) -> void:
	var m := MeshKit.new()
	const N := 7
	var at := func(r: Array, i: int) -> Vector3:
		var a := TAU * i / N
		return Vector3(cos(a) * r[2], r[1] + sin(a) * r[2] * 1.05, r[0])
	for k in rings.size() - 1:
		for i in N:
			m.quad(at.call(rings[k], i), at.call(rings[k], i + 1), at.call(rings[k + 1], i + 1), at.call(rings[k + 1], i), tone)
	for end in [0, rings.size() - 1]:
		var cap := []
		for i in N:
			cap.append(at.call(rings[end], i if end else N - i))
		m.poly(cap, tone)
	_add(parent, m)


func _part(parent: Node3D, at: Vector3, size: Vector3, tone: String) -> void:
	var m := MeshKit.new()
	m.box(at - size / 2, at + size / 2, tone)
	_add(parent, m)


func _add(parent: Node3D, m: MeshKit) -> void:
	var part := MeshInstance3D.new()
	part.mesh = m.build()
	parent.add_child(part)
