class_name PropKit
## Street furniture as mesh parts, built into a MeshKit at a position and turn.
## Local axes: origin on the ground, +Z faces the road (a lamp's arm, a bench's
## seat, a shelter's open side). Each function returns the lights it wants as
## [{"kind": String, "position": Vector3 (local)}].

enum Kind { LAMP, BENCH, BIN, BOLLARD, SHELTER, TREE, A_BOARD }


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


static func a_board(m: MeshKit) -> void:
	m.quad(Vector3(0, 0, 0.5), Vector3(0.6, 0, 0.5), Vector3(0.6, 0.9, 0.25), Vector3(0, 0.9, 0.25), "paint-oxblood")
	m.quad(Vector3(0.6, 0, 0), Vector3(0, 0, 0), Vector3(0, 0.9, 0.25), Vector3(0.6, 0.9, 0.25), "paint-oxblood")
	m.quad(Vector3(0.08, 0.3, 0.46), Vector3(0.52, 0.3, 0.46), Vector3(0.52, 0.82, 0.29), Vector3(0.08, 0.82, 0.29), "frame")


## Light settings by kind: [color token, energy, range m, shadows].
const LIGHTS := {
	"lamp": ["lamp-sodium", 2.0, 6.0, true],
	"shop": ["window-warm", 0.9, 3.5, false],
	"shelter": ["screen-cold", 0.7, 3.0, false],
}


static func make_light(kind: String) -> OmniLight3D:
	var spec: Array = LIGHTS[kind]
	var light := OmniLight3D.new()
	light.light_color = Palette.color(spec[0])
	light.light_energy = spec[1]
	light.omni_range = spec[2]
	light.shadow_enabled = spec[3]
	return light
