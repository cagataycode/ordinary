class_name RoomKit
## Indoor fittings as mesh parts, the indoor counterpart of PropKit
## (docs/interiors.md). Local axes: origin on the floor at the middle of the
## fitting's back edge, +Z faces into the room (a washer's door, a bench's
## seat, a counter's customer side). Sizes are real-world sizes; at 48 texels
## a meter, keep parts 2 texels (about 4 cm) or more so they survive the
## pixel scale. Each function returns the lights it wants, as PropKit does.
##
## Painted text (machine numbers, signs) goes on a face whose material is a
## sign key (text_face()); the Fitting paints it with SignPainter when it builds.

enum Kind {
	WASHER, DRYERS, BENCH, COUNTER, CHAIR, RADIO, TUBE_LIGHT, NOTICE_BOARD, BASKET, FOLDING_TABLE,
	VENDING, CHANGE_MACHINE, SHELVES, TROLLEY, CHAIR_ROW, CLOCK, SIGN, BIN, PLANT,
	SHOP_SHELVES, FRIDGE, TILL,
}

## Footprint of each kind (width along X, depth along Z), for laying rooms out.
const SIZE := {
	Kind.WASHER: Vector2(0.7, 0.72),
	Kind.DRYERS: Vector2(0.8, 0.75),
	Kind.BENCH: Vector2(1.6, 0.4),
	Kind.COUNTER: Vector2(1.6, 0.6),
	Kind.CHAIR: Vector2(0.46, 0.46),
	Kind.RADIO: Vector2(0.32, 0.14),
	Kind.TUBE_LIGHT: Vector2(1.2, 0.12),
	Kind.NOTICE_BOARD: Vector2(0.9, 0.04),
	Kind.BASKET: Vector2(0.5, 0.36),
	Kind.FOLDING_TABLE: Vector2(1.6, 0.8),
	Kind.VENDING: Vector2(0.7, 0.62),
	Kind.CHANGE_MACHINE: Vector2(0.4, 0.18),
	Kind.SHELVES: Vector2(1.4, 0.42),
	Kind.TROLLEY: Vector2(0.55, 0.75),
	Kind.CHAIR_ROW: Vector2(1.6, 0.48),
	Kind.CLOCK: Vector2(0.32, 0.06),
	Kind.SIGN: Vector2(1.0, 0.03),
	Kind.BIN: Vector2(0.32, 0.32),
	Kind.PLANT: Vector2(0.4, 0.4),
	Kind.SHOP_SHELVES: Vector2(1.5, 0.46),
	Kind.FRIDGE: Vector2(1.3, 0.7),
	Kind.TILL: Vector2(1.6, 0.6),
}

## Lights: [palette token, energy, range], as PropKit.LIGHTS.
const LIGHTS := {
	"tube": ["screen-cold", 0.55, 4.5],
	"dial": ["window-warm", 0.25, 1.2],
	"vending": ["window-warm", 0.35, 1.6],
	"fridge": ["screen-cold", 0.5, 2.6],
}

## Small print: 7 texels tall, about 15 cm.
const PRINT_H := 7.0 / 48.0


## Builds `kind` at `origin`, turned `yaw` degrees about Y. `variant` picks a
## look where a kind has more than one; `label` is its text (a machine's
## number, a sign's words).
static func place(m: MeshKit, kind: Kind, origin: Vector3, yaw := 0.0, variant := 0, label := "") -> Array:
	var basis := Basis(Vector3.UP, deg_to_rad(yaw))
	var old := m.xf
	m.xf = func(p: Vector3) -> Vector3: return old.call(origin + basis * p)
	var lights: Array = []
	match kind:
		Kind.WASHER: washer(m, variant, label)
		Kind.DRYERS: dryers(m, variant, label)
		Kind.BENCH: bench(m)
		Kind.COUNTER: counter(m)
		Kind.CHAIR: chair(m)
		Kind.RADIO: lights = radio(m)
		Kind.TUBE_LIGHT: lights = tube_light(m)
		Kind.NOTICE_BOARD: notice_board(m, variant)
		Kind.BASKET: basket(m, variant)
		Kind.FOLDING_TABLE: folding_table(m, variant)
		Kind.VENDING: lights = vending(m, label)
		Kind.CHANGE_MACHINE: change_machine(m)
		Kind.SHELVES: shelves(m, variant)
		Kind.TROLLEY: trolley(m, variant)
		Kind.CHAIR_ROW: chair_row(m, variant)
		Kind.CLOCK: clock(m)
		Kind.SIGN: sign_board(m, variant, label)
		Kind.BIN: bin(m)
		Kind.PLANT: plant(m, variant)
		Kind.SHOP_SHELVES: shop_shelves(m, variant)
		Kind.FRIDGE: lights = fridge(m)
		Kind.TILL: till(m)
	m.xf = old
	for l: Dictionary in lights:
		l.position = old.call(origin + basis * l.position)
	return lights


static func make_light(kind: String) -> OmniLight3D:
	var spec: Array = LIGHTS[kind]
	return Lighting.lamp(Palette.color(spec[0]), spec[1], spec[2])


# --- painted text -----------------------------------------------------------------

## A material key for painted text on a face `w` x `h` meters: board and
## letter tokens, small print. Use it as a face in MeshKit.box(..., faces).
static func text_face(text: String, w: float, h: float, board := "frame", letters := "slate") -> String:
	return "sign:%s|%s|%s|%s|%s" % [text, snappedf(w, 0.01), snappedf(h, 0.01), board, letters]


## Materials for every sign key used in `m`, for MeshKit.build(overrides).
static func sign_overrides(m: MeshKit) -> Dictionary:
	var out := {}
	for key: String in m.material_names():
		if not key.begins_with("sign:"):
			continue
		var p := key.substr(5).split("|")
		var art := SignPainter.paint(p[0], float(p[1]), float(p[2]), Palette.color(p[3]), Palette.color(p[4]), false, 1)
		out[key] = KitMaterials.textured(art.albedo)
	return out


## The width small print needs for `text`, with a margin.
static func print_width(text: String) -> float:
	return (text.length() * 6 + 3) / 48.0


# --- machines ----------------------------------------------------------------------

## A commercial front-loading washer: a stainless top panel with its number
## and coin slot, a big door. Variant 1 has its door hanging open (number four).
static func washer(m: MeshKit, variant := 0, number := "") -> void:
	const W := 0.35
	m.box(Vector3(-W, 0, 0), Vector3(W, 0.14, 0.7), "metal-dark")  # plinth
	m.box(Vector3(-W, 0.14, 0), Vector3(W, 0.98, 0.7), "frame")  # body
	m.box(Vector3(-W, 0.98, 0), Vector3(W, 1.18, 0.62), "render-grey")  # control panel
	m.box(Vector3(-W, 1.18, 0), Vector3(W, 1.2, 0.62), "metal-dark")
	if not number.is_empty():  # the number, large, on the panel's left
		m.box(Vector3(-0.3, 1.01, 0.62), Vector3(-0.1, 1.16, 0.63), "frame", [], {"front": text_face(number, 0.2, 0.15, "frame", "slate")})
	m.box(Vector3(0.0, 1.05, 0.62), Vector3(0.12, 1.13, 0.64), "metal-dark")  # coin slot
	m.box(Vector3(0.17, 1.06, 0.62), Vector3(0.27, 1.11, 0.63), "screen-cold")  # display
	m.box(Vector3(-0.3, 0.86, 0.7), Vector3(-0.08, 0.94, 0.72), "render-grey")  # soap drawer
	var door := Vector3(0, 0.55, 0.7)
	if variant == 1:  # hanging open, turned out on its hinge
		m.box(door + Vector3(-0.2, -0.2, 0.0), door + Vector3(0.2, 0.2, 0.01), "slate")  # the drum
		m.box(door + Vector3(-0.26, -0.24, 0.01), door + Vector3(-0.22, 0.24, 0.44), "metal-dark")
		m.box(door + Vector3(-0.25, -0.16, 0.08), door + Vector3(-0.21, 0.16, 0.36), "glass")
	else:
		m.box(door + Vector3(-0.24, -0.24, 0.0), door + Vector3(0.24, 0.24, 0.04), "metal-dark")  # door ring
		m.box(door + Vector3(-0.17, -0.17, 0.04), door + Vector3(0.17, 0.17, 0.05), "glass")
		m.box(door + Vector3(0.18, -0.05, 0.04), door + Vector3(0.22, 0.05, 0.07), "render-grey")  # handle


## One bay of a built-in dryer wall: two big drums, one above the other, each
## with its number, and a panel above to the ceiling. Bays side by side read
## as one wall. `number` is the lower drum's; the upper is the next. Variant 1
## has washing tumbling in the lower drum.
static func dryers(m: MeshKit, variant := 0, number := "") -> void:
	const W := 0.4
	m.box(Vector3(-W, 0, 0), Vector3(W, 0.12, 0.72), "metal-dark")  # kick
	m.box(Vector3(-W, 0.12, 0), Vector3(W, 2.1, 0.72), "render-grey")  # stainless front
	m.box(Vector3(-W, 2.1, 0), Vector3(W, 3.0, 0.6), "render-cream")  # panel to the ceiling
	m.box(Vector3(-W, 2.1, 0.6), Vector3(W, 2.16, 0.74), "metal-dark")  # trim
	var n := number.to_int() if number.is_valid_int() else 0
	for i in 2:
		var y := 0.58 + i * 0.94
		m.box(Vector3(-0.29, y - 0.29, 0.72), Vector3(0.29, y + 0.29, 0.76), "metal-dark")
		var inside := "cloth-burgundy" if variant == 1 and i == 0 else "glass"
		m.box(Vector3(-0.22, y - 0.22, 0.76), Vector3(0.22, y + 0.22, 0.77), inside)
		if n > 0:
			var t := str(n + i)
			m.box(Vector3(-0.36, y + 0.32, 0.72), Vector3(-0.36 + print_width(t), y + 0.32 + PRINT_H, 0.73), "frame",
					[], {"front": text_face(t, print_width(t), PRINT_H, "frame", "slate")})
		m.box(Vector3(0.18, y + 0.34, 0.72), Vector3(0.3, y + 0.4, 0.74), "metal-dark")  # coin slot


## A powder and softener vending machine with a lit window of boxes.
static func vending(m: MeshKit, label := "") -> Array:
	m.box(Vector3(-0.35, 0, 0), Vector3(0.35, 1.8, 0.6), "paint-oxblood")
	m.box(Vector3(-0.29, 0.75, 0.6), Vector3(0.15, 1.62, 0.61), "slate")  # window
	for row in 3:
		for col in 3:
			var x := -0.26 + col * 0.14
			var y := 0.82 + row * 0.27
			var c: String = ["cloth-mustard", "cloth-denim", "cloth-cream"][(row + col) % 3]
			m.box(Vector3(x, y, 0.58), Vector3(x + 0.1, y + 0.16, 0.6), c)
	m.box(Vector3(0.19, 1.1, 0.6), Vector3(0.31, 1.5, 0.62), "metal-dark")  # buttons and slot
	m.box(Vector3(-0.25, 0.25, 0.6), Vector3(0.25, 0.45, 0.66), "slate")  # tray
	var text := label if not label.is_empty() else "SOAP"
	m.box(Vector3(-0.3, 1.64, 0.6), Vector3(0.3, 1.76, 0.61), "frame", [], {"front": text_face(text, 0.6, 0.12, "cloth-mustard", "slate")})
	return [{"kind": "vending", "position": Vector3(-0.07, 1.2, 0.9)}]


## A wall-mounted change machine. Put its origin on the wall at its bottom edge.
static func change_machine(m: MeshKit) -> void:
	m.box(Vector3(-0.2, 0, 0), Vector3(0.2, 0.6, 0.16), "metal-dark")
	m.box(Vector3(-0.17, 0.42, 0.16), Vector3(0.17, 0.56, 0.17), "frame", [], {"front": text_face("CHANGE", 0.34, 0.14, "cloth-mustard", "slate")})
	m.box(Vector3(-0.1, 0.24, 0.16), Vector3(0.1, 0.32, 0.18), "slate")  # note slot
	m.box(Vector3(-0.12, 0.04, 0.16), Vector3(0.12, 0.14, 0.22), "render-grey")  # coin cup


# --- the shop ------------------------------------------------------------------------

## Shop shelves, each row faced up with one thing at a time. The variant picks
## what's stocked.
static func shop_shelves(m: MeshKit, variant := 0) -> void:
	m.box(Vector3(-0.75, 0, 0), Vector3(0.75, 1.75, 0.04), "render-grey")
	for x in [-0.75, 0.71]:
		m.box(Vector3(x, 0, 0), Vector3(x + 0.04, 1.75, 0.46), "metal-dark")
	m.box(Vector3(-0.71, 0, 0.04), Vector3(0.71, 0.12, 0.44), "metal-dark")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([variant, "stock"])
	var stock := ["paint-green", "cloth-mustard", "paint-oxblood", "cloth-denim", "cloth-cream", "ember", "cloth-burgundy", "grass"]
	for k in 4:
		var y := 0.12 + k * 0.42
		m.box(Vector3(-0.71, y, 0.04), Vector3(0.71, y + 0.03, 0.44), "render-grey")
		m.box(Vector3(-0.71, y - 0.03, 0.44), Vector3(0.71, y + 0.04, 0.46), "cloth-mustard" if k % 2 else "frame")
		var x := -0.68
		while x < 0.56:
			var wide := rng.randf_range(0.09, 0.15)
			var high := rng.randf_range(0.16, 0.3)
			var tone: String = stock[rng.randi() % stock.size()]
			for i in rng.randi_range(2, 4):
				if x + wide > 0.7:
					break
				if rng.randf() < 0.9:
					m.box(Vector3(x, y + 0.03, 0.1), Vector3(x + wide - 0.02, y + 0.03 + high, 0.4), tone)
					m.box(Vector3(x, y + 0.03 + high * 0.35, 0.4), Vector3(x + wide - 0.02, y + 0.03 + high * 0.65, 0.41), "frame")
				x += wide
			x += 0.03


## An open-fronted chiller: milk, cans and sandwiches under a cold tube.
static func fridge(m: MeshKit) -> Array:
	m.box(Vector3(-0.65, 0, 0), Vector3(0.65, 0.42, 0.7), "frame")
	m.box(Vector3(-0.65, 0.42, 0), Vector3(0.65, 1.95, 0.06), "screen-cold")
	for x in [-0.65, 0.59]:
		m.box(Vector3(x, 0.42, 0), Vector3(x + 0.06, 1.95, 0.6), "frame")
	m.box(Vector3(-0.65, 1.8, 0), Vector3(0.65, 1.98, 0.66), "frame", [], {"front": "cloth-denim"})
	for k in 3:
		var y := 0.42 + k * 0.45
		m.box(Vector3(-0.59, y, 0.06), Vector3(0.59, y + 0.03, 0.6 - k * 0.07), "render-grey")
		for i in 9:
			var x := -0.55 + i * 0.123
			if (i * 5 + k) % 11 == 0:
				continue
			match k:
				0:
					m.box(Vector3(x, y + 0.03, 0.2), Vector3(x + 0.09, y + 0.27, 0.54), "frame")
					m.box(Vector3(x + 0.02, y + 0.27, 0.34), Vector3(x + 0.07, y + 0.31, 0.4), "cloth-denim")
				1:
					m.box(Vector3(x, y + 0.03, 0.2), Vector3(x + 0.1, y + 0.13, 0.5), "cloth-cream")
					m.box(Vector3(x, y + 0.07, 0.2), Vector3(x + 0.1, y + 0.1, 0.51), "grass" if i % 3 else "paint-oxblood")
				2:
					m.box(Vector3(x, y + 0.03, 0.18), Vector3(x + 0.08, y + 0.19, 0.44), "paint-oxblood" if i < 5 else "paint-green")
	return [{"kind": "fridge", "position": Vector3(0, 1.3, 0.95)}]


## The counter with a till on it, sweets along the front.
static func till(m: MeshKit) -> void:
	counter(m)
	m.box(Vector3(-0.3, 0.97, 0.06), Vector3(0.1, 1.1, 0.42), "metal-dark")
	m.box(Vector3(-0.26, 1.1, 0.06), Vector3(0.06, 1.3, 0.16), "render-grey")
	m.box(Vector3(-0.22, 1.16, 0.05), Vector3(0.02, 1.26, 0.06), "screen-cold")
	for i in 6:
		m.box(Vector3(-0.78 + i * 0.075, 0.97, 0.42), Vector3(-0.72 + i * 0.075, 1.07, 0.56),
				["neon-rose", "cloth-mustard", "grass", "cloth-denim", "ember", "cloth-burgundy"][i])


# --- furniture ---------------------------------------------------------------------

## A slatted bench with no back, for sitting facing the machines.
static func bench(m: MeshKit) -> void:
	for k in 3:
		m.box(Vector3(-0.8, 0.42, k * 0.13), Vector3(0.8, 0.46, k * 0.13 + 0.1), "wood")
	for lx in [-0.7, 0.62]:
		m.box(Vector3(lx, 0, 0.02), Vector3(lx + 0.08, 0.42, 0.36), "metal-dark")


## Moulded plastic seats on a steel beam, three of them, as along a
## laundrette's window. Variant picks the plastic.
static func chair_row(m: MeshKit, variant := 0) -> void:
	var plastic: String = ["paint-oxblood", "cloth-mustard", "cloth-denim"][variant % 3]
	m.box(Vector3(-0.78, 0.3, 0.16), Vector3(0.78, 0.36, 0.24), "metal-dark")  # beam
	for x in [-0.7, 0.66]:
		m.box(Vector3(x, 0, 0.14), Vector3(x + 0.04, 0.3, 0.26), "metal-dark")
		m.box(Vector3(x - 0.06, 0, 0.1), Vector3(x + 0.1, 0.02, 0.3), "metal-dark")
	for i in 3:
		var cx := -0.52 + i * 0.52
		m.box(Vector3(cx - 0.23, 0.4, 0.04), Vector3(cx + 0.23, 0.45, 0.46), plastic)  # seat
		m.box(Vector3(cx - 0.23, 0.45, 0.02), Vector3(cx + 0.23, 0.86, 0.07), plastic)  # back
		m.box(Vector3(cx - 0.04, 0.36, 0.18), Vector3(cx + 0.04, 0.4, 0.26), "metal-dark")


## A shop counter: the customer side faces +Z. A bell and a ticket book on top.
static func counter(m: MeshKit) -> void:
	m.box(Vector3(-0.8, 0, 0.02), Vector3(0.8, 0.06, 0.56), "slate")  # kick
	m.box(Vector3(-0.8, 0.06, 0.0), Vector3(0.8, 0.92, 0.56), "paint-green")
	m.box(Vector3(-0.84, 0.92, -0.02), Vector3(0.84, 0.97, 0.6), "wood")  # top
	for x in [-0.5, 0.0, 0.5]:  # panel beads
		m.box(Vector3(x - 0.02, 0.12, 0.56), Vector3(x + 0.02, 0.86, 0.58), "render-cream")
	m.box(Vector3(0.45, 0.97, 0.3), Vector3(0.55, 1.03, 0.4), "rust")  # bell
	m.box(Vector3(-0.6, 0.97, 0.25), Vector3(-0.38, 0.99, 0.45), "cloth-cream")  # ticket book


## A plain wooden chair; the seat faces +Z.
static func chair(m: MeshKit) -> void:
	for x in [-0.2, 0.16]:
		for z in [0.02, 0.38]:
			m.box(Vector3(x, 0, z), Vector3(x + 0.04, 0.44, z + 0.04), "wood")
	m.box(Vector3(-0.22, 0.44, 0.0), Vector3(0.22, 0.48, 0.44), "wood")
	m.box(Vector3(-0.2, 0.48, 0.02), Vector3(-0.16, 0.95, 0.06), "wood")
	m.box(Vector3(0.16, 0.48, 0.02), Vector3(0.2, 0.95, 0.06), "wood")
	m.box(Vector3(-0.2, 0.78, 0.02), Vector3(0.2, 0.9, 0.06), "wood")


## A folding table on steel legs, with a stack of folded washing (variant 1).
static func folding_table(m: MeshKit, variant := 0) -> void:
	m.box(Vector3(-0.8, 0.86, 0.0), Vector3(0.8, 0.9, 0.8), "render-cream")
	m.box(Vector3(-0.8, 0.82, 0.0), Vector3(0.8, 0.86, 0.04), "metal-dark")
	for x in [-0.76, 0.72]:
		for z in [0.04, 0.72]:
			m.box(Vector3(x, 0, z), Vector3(x + 0.04, 0.82, z + 0.04), "metal-dark")
	m.box(Vector3(-0.7, 0.3, 0.06), Vector3(0.7, 0.33, 0.74), "metal-dark")  # shelf under
	if variant == 1:
		for i in 3:
			m.box(Vector3(-0.5 + i * 0.02, 0.9 + i * 0.05, 0.25), Vector3(-0.15 - i * 0.02, 0.95 + i * 0.05, 0.55),
					["cloth-cream", "cloth-denim", "render-cream"][i])


## Steel shelves of service washes: tied bags with tickets.
static func shelves(m: MeshKit, variant := 0) -> void:
	for x in [-0.7, 0.66]:
		m.box(Vector3(x, 0, 0), Vector3(x + 0.04, 1.9, 0.04), "metal-dark")
		m.box(Vector3(x, 0, 0.36), Vector3(x + 0.04, 1.9, 0.4), "metal-dark")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([variant, "service washes"])
	for k in 4:
		var y := 0.12 + k * 0.5
		m.box(Vector3(-0.7, y, 0.0), Vector3(0.7, y + 0.03, 0.4), "render-grey")
		if k == 3:
			break
		var x := -0.64
		while x < 0.52:
			var w := rng.randf_range(0.26, 0.38)
			if rng.randf() < 0.8:
				var h := rng.randf_range(0.24, 0.36)
				var bag: String = ["cloth-cream", "render-cream", "cloth-denim", "frame"][rng.randi() % 4]
				m.box(Vector3(x, y + 0.03, 0.04), Vector3(x + w - 0.03, y + 0.03 + h, 0.36), bag)
				m.box(Vector3(x + w / 2 - 0.05, y + 0.03 + h, 0.18), Vector3(x + w / 2 + 0.03, y + 0.09 + h, 0.24), bag)  # the knot
				m.box(Vector3(x + 0.04, y + 0.1, 0.36), Vector3(x + 0.12, y + 0.16, 0.37), "cloth-mustard")  # ticket
			x += w


## A wheeled laundry trolley: a wire basket with a hanging rail. Variant 1
## has washing in it.
static func trolley(m: MeshKit, variant := 0) -> void:
	const W := 0.26
	for x in [-W, W - 0.03]:
		for z in [0.04, 0.68]:
			m.box(Vector3(x - 0.02, 0, z - 0.02), Vector3(x + 0.05, 0.06, z + 0.05), "slate")  # castor
			m.box(Vector3(x, 0.06, z), Vector3(x + 0.03, 1.5 if z < 0.1 else 0.85, z + 0.03), "render-grey")
	m.box(Vector3(-W, 1.47, 0.04), Vector3(W, 1.52, 0.1), "render-grey")  # the rail
	for y in [0.3, 0.84]:  # the basket's rims
		m.box(Vector3(-W, y, 0.04), Vector3(W, y + 0.03, 0.71), "render-grey", ["top", "bottom"])
	m.box(Vector3(-W, 0.3, 0.04), Vector3(W, 0.32, 0.71), "render-grey")  # basket floor
	if variant == 1:
		m.box(Vector3(-W + 0.03, 0.32, 0.07), Vector3(W - 0.03, 0.8, 0.68), "cloth-denim")
		m.box(Vector3(-0.1, 0.8, 0.2), Vector3(0.14, 0.9, 0.5), "cloth-cream")
		m.box(Vector3(-0.2, 1.0, 0.06), Vector3(0.0, 1.44, 0.08), "cloth-burgundy")  # a shirt on the rail


## A small transistor radio with a lit dial. Stands on something: put its
## origin on the counter's top.
static func radio(m: MeshKit) -> Array:
	m.box(Vector3(-0.16, 0, 0), Vector3(0.16, 0.18, 0.12), "paint-oxblood")
	m.box(Vector3(-0.13, 0.03, 0.12), Vector3(0.0, 0.15, 0.13), "metal-dark")  # speaker grille
	m.box(Vector3(0.03, 0.08, 0.12), Vector3(0.13, 0.13, 0.13), "window-warm")  # dial
	m.box(Vector3(0.1, 0.18, 0.05), Vector3(0.12, 0.42, 0.07), "metal-dark")  # aerial
	return [{"kind": "dial", "position": Vector3(0.08, 0.12, 0.3)}]


## A fluorescent tube on the ceiling. Put its origin at the ceiling.
static func tube_light(m: MeshKit) -> Array:
	m.box(Vector3(-0.6, -0.06, 0), Vector3(0.6, 0, 0.12), "render-grey")
	m.box(Vector3(-0.56, -0.09, 0.03), Vector3(0.56, -0.06, 0.09), "screen-cold")
	return [{"kind": "tube", "position": Vector3(0, -0.4, 0.06)}]


# --- on the walls --------------------------------------------------------------------

## A cork board with cards for local services. Origin on the wall at its bottom edge.
static func notice_board(m: MeshKit, variant := 0) -> void:
	m.box(Vector3(-0.45, 0, 0), Vector3(0.45, 0.6, 0.02), "wood")
	m.box(Vector3(-0.42, 0.03, 0.02), Vector3(0.42, 0.57, 0.03), "rust")  # cork
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([variant, "notices"])
	for i in 7:
		var w := rng.randf_range(0.1, 0.18)
		var h := rng.randf_range(0.07, 0.14)
		var x := rng.randf_range(-0.4, 0.4 - w)
		var y := rng.randf_range(0.05, 0.55 - h)
		var paper: String = ["cloth-cream", "render-cream", "cloth-mustard", "frame"][rng.randi() % 4]
		m.box(Vector3(x, y, 0.03), Vector3(x + w, y + h, 0.035), paper)


## A wall clock. Origin on the wall at its bottom edge.
static func clock(m: MeshKit) -> void:
	m.box(Vector3(-0.16, 0, 0), Vector3(0.16, 0.32, 0.04), "metal-dark")
	m.box(Vector3(-0.13, 0.03, 0.04), Vector3(0.13, 0.29, 0.05), "frame")
	m.box(Vector3(-0.01, 0.15, 0.05), Vector3(0.02, 0.27, 0.06), "slate")  # minute hand
	m.box(Vector3(-0.01, 0.14, 0.05), Vector3(0.09, 0.17, 0.06), "slate")  # hour hand


## A painted sign of one line, sized to its words. Variant 0 is dark letters
## on cream, 1 light letters on dark, 2 the shop's green. Origin on the wall
## at its bottom middle.
static func sign_board(m: MeshKit, variant := 0, text := "") -> void:
	var w := print_width(text) + 0.06
	var h := PRINT_H + 0.06
	var colors: Array = [["render-cream", "slate"], ["slate", "frame"], ["paint-green", "render-cream"]][variant % 3]
	m.box(Vector3(-w / 2, 0, 0), Vector3(w / 2, h, 0.02), colors[0], [], {"front": text_face(text, w, h, colors[0], colors[1])})


# --- small things --------------------------------------------------------------------

## A plastic laundry basket. Variant 1 is full.
static func basket(m: MeshKit, variant := 0) -> void:
	m.box(Vector3(-0.25, 0, 0), Vector3(0.25, 0.04, 0.36), "cloth-mustard")
	m.box(Vector3(-0.25, 0.04, 0), Vector3(-0.22, 0.3, 0.36), "cloth-mustard")
	m.box(Vector3(0.22, 0.04, 0), Vector3(0.25, 0.3, 0.36), "cloth-mustard")
	m.box(Vector3(-0.22, 0.04, 0), Vector3(0.22, 0.3, 0.03), "cloth-mustard")
	m.box(Vector3(-0.22, 0.04, 0.33), Vector3(0.22, 0.3, 0.36), "cloth-mustard")
	if variant == 1:
		m.box(Vector3(-0.22, 0.04, 0.03), Vector3(0.22, 0.34, 0.33), "cloth-denim")
		m.box(Vector3(-0.1, 0.3, 0.08), Vector3(0.12, 0.38, 0.26), "cloth-cream")


## A pedal bin.
static func bin(m: MeshKit) -> void:
	m.box(Vector3(-0.15, 0, 0.0), Vector3(0.15, 0.44, 0.3), "metal-dark")
	m.box(Vector3(-0.16, 0.44, -0.01), Vector3(0.16, 0.48, 0.31), "render-grey")
	m.box(Vector3(-0.06, 0, 0.3), Vector3(0.06, 0.03, 0.36), "render-grey")  # pedal


## A pot plant, the sort that lives on a laundrette's sill for twenty years.
static func plant(m: MeshKit, variant := 0) -> void:
	m.box(Vector3(-0.15, 0, 0.05), Vector3(0.15, 0.3, 0.35), "rust")
	m.box(Vector3(-0.13, 0.28, 0.07), Vector3(0.13, 0.3, 0.33), "soil")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([variant, "plant"])
	for i in 7:
		var x := rng.randf_range(-0.18, 0.1)
		var z := rng.randf_range(0.0, 0.3)
		var h := rng.randf_range(0.3, 0.75)
		m.box(Vector3(x, 0.3, z), Vector3(x + 0.08, 0.3 + h, z + 0.08), "foliage")
		m.box(Vector3(x - 0.04, 0.3 + h - 0.06, z - 0.02), Vector3(x + 0.12, 0.3 + h, z + 0.1), "foliage")
