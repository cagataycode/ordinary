class_name PropKit
## Street furniture as mesh parts, built into a MeshKit at a position and turn.
## Local axes: origin on the ground, +Z faces the road (a lamp's arm, a bench's
## seat, a shelter's open side). Each function returns the lights it wants as
## [{"kind": String, "position": Vector3 (local)}].

enum Kind { LAMP, BENCH, BIN, BOLLARD, SHELTER, TREE, A_BOARD, PHONE_BOX }


## Builds `kind` at `origin`, turned `yaw` degrees about Y. Returns lights in
## the MeshKit's space. `on` false leaves a lamp dark (broken).
static func place(m: MeshKit, kind: Kind, origin: Vector3, yaw := 0.0, variant := 0, on := true) -> Array:
	var basis := Basis(Vector3.UP, deg_to_rad(yaw))
	var old := m.xf
	m.xf = func(p: Vector3) -> Vector3: return old.call(origin + basis * p)
	var lights: Array = []
	match kind:
		Kind.LAMP: lights = lamp(m, on)
		Kind.BENCH: bench(m)
		Kind.BIN: bin(m)
		Kind.BOLLARD: bollard(m)
		Kind.SHELTER: lights = shelter(m)
		Kind.TREE: tree(m, variant)
		Kind.A_BOARD: a_board(m)
		Kind.PHONE_BOX: lights = phone_box(m)
	m.xf = old
	for l: Dictionary in lights:
		l.position = old.call(origin + basis * l.position)
	return lights


static func lamp(m: MeshKit, on := true) -> Array:
	m.box(Vector3(-0.09, 0, -0.09), Vector3(0.09, 0.5, 0.09), "metal-dark")
	m.box(Vector3(-0.06, 0.5, -0.06), Vector3(0.06, 5.2, 0.06), "metal-dark")
	m.box(Vector3(-0.04, 5.05, 0.0), Vector3(0.04, 5.15, 0.9), "metal-dark")  # arm over the road
	m.box(Vector3(-0.18, 4.9, 0.75), Vector3(0.18, 5.1, 1.25), "metal-dark", [], {"bottom": "lamp-sodium" if on else "glass"})
	return [{"kind": "lamp", "position": Vector3(0, 4.6, 1.0)}] if on else []


## Seat faces +Z; the back is toward -Z. 1.6m wide, centered.
static func bench(m: MeshKit) -> void:
	for k in 3:
		m.box(Vector3(-0.8, 0.42, -k * 0.14 - 0.1), Vector3(0.8, 0.46, -k * 0.14), "wood")
	for k in 2:
		m.box(Vector3(-0.8, 0.6 + k * 0.16, -0.42), Vector3(0.8, 0.7 + k * 0.16, -0.36), "wood")
	for lx in [-0.7, 0.62]:
		m.box(Vector3(lx, 0, -0.42), Vector3(lx + 0.08, 0.42, 0), "metal-dark")
		m.box(Vector3(lx, 0.42, -0.44), Vector3(lx + 0.08, 0.95, -0.36), "metal-dark")


static func bin(m: MeshKit) -> void:
	m.box(Vector3(-0.25, 0, -0.25), Vector3(0.25, 0.85, 0.25), "paint-green")
	m.box(Vector3(-0.28, 0.85, -0.28), Vector3(0.28, 0.95, 0.28), "metal-dark")
	m.box(Vector3(-0.15, 0.6, 0.24), Vector3(0.15, 0.8, 0.26), "metal-dark")  # slot


static func bollard(m: MeshKit) -> void:
	m.box(Vector3(-0.08, 0, -0.08), Vector3(0.08, 0.9, 0.08), "metal-dark")
	m.box(Vector3(-0.085, 0.72, -0.085), Vector3(0.085, 0.78, 0.085), "frame")


## 3.6m wide from the origin along +X, 1.1m deep toward -Z, open to +Z.
static func shelter(m: MeshKit) -> Array:
	const W := 3.6
	const D := 1.1
	for px in [0.0, W - 0.08]:
		m.box(Vector3(px, 0, -0.08), Vector3(px + 0.08, 2.4, 0), "metal-dark")
		m.box(Vector3(px, 0, -D), Vector3(px + 0.08, 2.4, -D + 0.08), "metal-dark")
	m.box(Vector3(-0.1, 2.4, -D - 0.1), Vector3(W + 0.1, 2.55, 0.15), "metal-dark", [], {"bottom": "screen-cold"})
	m.box(Vector3(0.08, 0.15, -D + 0.02), Vector3(W - 0.08, 2.3, -D + 0.05), "glass")
	m.box(Vector3(0.08, 0, -D), Vector3(W - 0.08, 0.15, -D + 0.08), "metal-dark")
	m.box(Vector3(0, 0.15, -D + 0.08), Vector3(0.03, 2.3, -0.08), "glass")
	m.box(Vector3(0.03, 0.6, -0.95), Vector3(0.05, 1.9, -0.15), "metal-dark", [], {"right": "e_ad_shelter"})
	m.box(Vector3(0.8, 0.5, -D + 0.08), Vector3(W - 0.8, 0.56, -D + 0.4), "metal-dark")  # perch seat
	var sx := W + 0.6
	m.box(Vector3(sx - 0.04, 0, -0.14), Vector3(sx + 0.04, 2.9, -0.06), "metal-dark")
	m.box(Vector3(sx - 0.25, 2.4, -0.06), Vector3(sx + 0.25, 2.9, -0.05), "frame", [], {"front": "t_bus_sign"})
	m.box(Vector3(sx - 0.25, 2.4, -0.15), Vector3(sx + 0.25, 2.9, -0.14), "frame", [], {"back": "t_bus_sign"})
	m.box(Vector3(sx - 0.2, 1.3, -0.06), Vector3(sx + 0.2, 1.8, -0.04), "frame")  # timetable
	return [{"kind": "shelter", "position": Vector3(W / 2, 2.2, -0.5)}]


static func tree(m: MeshKit, variant: int) -> void:
	m.box(Vector3(-0.6, -0.02, -0.6), Vector3(0.6, 0.01, 0.6), "soil")
	m.box(Vector3(-0.62, 0, 0.58), Vector3(0.62, 0.04, 0.62), "metal-dark")
	m.box(Vector3(-0.1, 0, -0.1), Vector3(0.1, 2.6, 0.1), "bark")
	m.box(Vector3(-0.04, 2.0, -0.05), Vector3(0.04, 2.08, 0.5), "bark")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([variant, "tree"])
	for i in 26:
		var c := Vector3(rng.randfn(0, 0.55), rng.randf_range(2.3, 3.9), rng.randfn(0, 0.55))
		var s := rng.randf_range(0.22, 0.42)
		var tone := "grass" if c.y > 3.4 and rng.randf() < 0.6 else "foliage"
		m.box(c - Vector3(s, s * 0.8, s), c + Vector3(s, s * 0.8, s), tone)


## A red telephone box, 0.9 m square, its door toward +Z.
static func phone_box(m: MeshKit) -> Array:
	const R := 0.45
	const RED := "paint-oxblood"
	m.box(Vector3(-R, 0, -R), Vector3(R, 0.1, R), "stone")
	for x in [-R, R - 0.08]:
		for z in [-R, R - 0.08]:
			m.box(Vector3(x, 0.1, z), Vector3(x + 0.08, 2.15, z + 0.08), RED)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		var old := m.xf
		m.xf = func(p: Vector3) -> Vector3: return old.call(turn * p)
		m.box(Vector3(-R + 0.08, 0.1, R - 0.07), Vector3(R - 0.08, 0.5, R - 0.01), RED)
		m.box(Vector3(-R + 0.08, 0.5, R - 0.05), Vector3(R - 0.08, 2.05, R - 0.03), "glass" if side != 2 else RED)
		for y in [0.8, 1.1, 1.4, 1.7, 2.0]:
			m.box(Vector3(-R + 0.08, y, R - 0.06), Vector3(R - 0.08, y + 0.04, R - 0.01), RED)
		for x in [-0.14, 0.1]:
			m.box(Vector3(x, 0.5, R - 0.06), Vector3(x + 0.04, 2.05, R - 0.01), RED)
		m.box(Vector3(-R, 2.15, R - 0.1), Vector3(R, 2.4, R + 0.02), RED)
		m.box(Vector3(-0.34, 2.2, R + 0.02), Vector3(0.34, 2.34, R + 0.03), "window-warm")
		m.xf = old
	m.box(Vector3(-R, 2.4, -R), Vector3(R, 2.5, R), RED)
	m.box(Vector3(-R + 0.1, 2.5, -R + 0.1), Vector3(R - 0.1, 2.58, R - 0.1), RED)
	m.box(Vector3(-0.16, 0.95, -R + 0.08), Vector3(0.16, 1.5, -R + 0.2), "metal-dark")  # the telephone
	m.box(Vector3(-0.24, 1.0, -R + 0.1), Vector3(-0.18, 1.4, -R + 0.2), "slate")
	return [{"kind": "phone", "position": Vector3(0, 1.9, 0.1)}]


static func a_board(m: MeshKit) -> void:
	m.quad(Vector3(0, 0, 0.5), Vector3(0.6, 0, 0.5), Vector3(0.6, 0.9, 0.25), Vector3(0, 0.9, 0.25), "paint-oxblood")
	m.quad(Vector3(0.6, 0, 0), Vector3(0, 0, 0), Vector3(0, 0.9, 0.25), Vector3(0.6, 0.9, 0.25), "paint-oxblood")
	m.quad(Vector3(0.08, 0.3, 0.46), Vector3(0.52, 0.3, 0.46), Vector3(0.52, 0.82, 0.29), Vector3(0.08, 0.82, 0.29), "frame")


## Light settings by kind: [color token, energy, range m].
const LIGHTS := {
	"lamp": ["lamp-sodium", 2.0, 6.0],
	"shop": ["window-warm", 0.9, 3.5],
	"shelter": ["screen-cold", 0.7, 3.0],
	"phone": ["window-warm", 0.7, 2.6],
}


static func make_light(kind: String) -> OmniLight3D:
	var spec: Array = LIGHTS[kind]
	return Lighting.lamp(Palette.color(spec[0]), spec[1], spec[2])
