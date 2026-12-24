class_name Lighting
extends Node
## The street's lamps and what they do to things around them. Every lamp is
## made here, so their strength is set in one place. Only the lamps nearest
## the hero cast shadows, which keeps the frame rate up on an M1 Mac.

## How much stronger and wider lamps are than their listed settings.
const POWER := 1.7
const REACH := 1.25
const CASTERS := 6
const FADE := 0.5  # Seconds for a lamp's shadows to come or go.
## People are drawn on their own layer, so the soft shade under their feet
## falls on the ground and not on their shoes.
const PEOPLE_LAYER := 2

static var _shade: GradientTexture2D
var _casters: Array[OmniLight3D] = []


static func lamp(color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy * POWER
	light.omni_range = reach * REACH
	light.shadow_blur = 0.6
	light.add_to_group(&"lamps")
	return light


## Bounced light is worked out from things that stay put. Call this on
## anything that moves, or it leaves a dark patch where it stood.
static func moving(node: Node) -> void:
	for part: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
		part.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC


## Lights a person: out of the bounced light, with a soft shade underfoot.
static func person(body: Node3D) -> void:
	moving(body)
	for part: GeometryInstance3D in body.find_children("*", "GeometryInstance3D", true, false):
		part.layers = PEOPLE_LAYER
	var shade := Decal.new()
	shade.name = "Shade"
	shade.texture_albedo = _shade_texture()
	shade.size = Vector3(1.0, 0.5, 1.0)
	shade.modulate = Color(0.02, 0.025, 0.06, 0.8)
	shade.cull_mask = 1
	body.add_child(shade)


static func _shade_texture() -> GradientTexture2D:
	if not _shade:
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		_shade = GradientTexture2D.new()
		_shade.gradient = ramp
		_shade.fill = GradientTexture2D.FILL_RADIAL
		_shade.fill_from = Vector2(0.5, 0.5)
		_shade.fill_to = Vector2(1.0, 0.5)
		_shade.width = 32
		_shade.height = 32
	return _shade


## Gives shadows to the lamps nearest a point and fades out the others.
func update(at: Vector3, delta: float) -> void:
	var near: Array[OmniLight3D] = []
	for light: OmniLight3D in get_tree().get_nodes_in_group(&"lamps"):
		if light.is_visible_in_tree() and light.light_energy > 0.0:
			near.append(light)
	near.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	near.resize(mini(near.size(), CASTERS))
	for light in near:
		if light not in _casters:
			_casters.append(light)
			if not light.shadow_enabled:
				light.shadow_opacity = 0.0
				light.shadow_enabled = true
	for i in range(_casters.size() - 1, -1, -1):
		var light: OmniLight3D = _casters[i] if is_instance_valid(_casters[i]) else null
		if not light:
			_casters.remove_at(i)
			continue
		light.shadow_opacity = move_toward(light.shadow_opacity, 1.0 if light in near else 0.0, delta / FADE)
		if light.shadow_opacity <= 0.0 and light not in near:
			light.shadow_enabled = false
			_casters.remove_at(i)
