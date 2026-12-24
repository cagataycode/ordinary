// Stepped ("cel") lighting for the pixel-art look.
// Light is quantised into a few bands, and a little world-space grain
// breaks up flat colours so surfaces read as dense pixel art.
// Optional painted texture (48 texels per meter, sampled nearest) and emission,
// for the street kit (see tools/art/street_kit_import.gd).
shader_type spatial;

uniform vec4 albedo : source_color = vec4(0.8, 0.8, 0.8, 1.0);
// Painted texture, multiplied with albedo. White when unset.
uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable, hint_default_white;
// Number of light bands. 2-4 looks best.
uniform float bands : hint_range(1.0, 8.0, 1.0) = 3.0;
// Strength of the per-texel colour noise. 0 = flat colour.
uniform float grain : hint_range(0.0, 0.3) = 0.08;
// Noise cells per world unit. Roughly match the on-screen pixel density:
// 720 render pixels / 10 units (the camera's everyday zoom) = 72.
uniform float grain_scale = 72.0;
// Light the surface gives off: emission colour x emission_texture x energy.
uniform vec3 emission : source_color = vec3(0.0);
uniform sampler2D emission_texture : source_color, filter_nearest, repeat_enable, hint_default_white;
uniform float emission_energy = 1.0;
// Set on a named resident's meshes (CharacterModel.show_story): their story's
// state × 3 + strain. The outline pass reads it back from the roughness
// buffer and grades them by it instead of by the color map. -1: not a resident.
instance uniform int person_code = -1;
// The last walk brings colour back from the hero's boots upwards.
instance uniform float hero_colour = -1.0;

varying vec3 world_pos;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = hash(floor(world_pos * grain_scale)) - 0.5;
	ALBEDO = albedo.rgb * texture(albedo_texture, UV).rgb * (1.0 + n * grain);
	EMISSION = emission * texture(emission_texture, UV).rgb * emission_energy;
	ROUGHNESS = 1.0;
	if (hero_colour >= 0.0 || person_code >= 0) {
		// A soft key light on skin and clothing even deep inside the shops.
		EMISSION += ALBEDO * (0.27 + 0.24 * pow(1.0-abs(dot(NORMAL,VIEW)),2.0));
	}
	if (hero_colour >= 0.0) {
		ROUGHNESS = world_pos.y < mix(-0.15, 2.2, hero_colour) ? 0.72 : 0.58;
		SPECULAR = 0.0;
	} else if (person_code >= 0) {
		// Roughness carries the code; no specular, so it changes nothing else.
		ROUGHNESS = (float(person_code) + 0.5) / 32.0;
		SPECULAR = 0.0;
	}
}

void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float lit = floor(facing * bands + 0.5) / bands * ATTENUATION;
	if (!LIGHT_IS_DIRECTIONAL) {
		// Level off right beside a lamp, so pale walls and coats keep their color.
		lit = (0.14 + facing * 0.86) * (1.0 - exp(-ATTENUATION * 1.45));
	}
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
}
