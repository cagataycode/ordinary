// Full-screen post-process for the pixel-art look (Forward+ renderer only).
//  - Depth edges: darkens the silhouette of anything in front of something else.
//  - Normal edges: lightens creases on the same surface (roof ridges, box corners).
//  - Color: each pixel takes the color of its spot of ground from the color
//    map, which spreads from the places of the people the hero has reached
//    (docs/design.md#color-spreads-from-peoples-places). Its edge is dithered.
//    Named residents carry their own color instead, darker with strain.
//  - Highlight: while the highlight key is held, a one-pixel ring outlines
//    everyone the hero can talk to within range, all alike
//    (docs/design.md#dialogue).
// Applied by a 2x2 QuadMesh in front of the camera (see camera_rig.tscn).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;

// Shader globals (project.godot), set by ColorSpread (scripts/area/color_spread.gd).
// How much color each spot of ground has, 0 for the starting grey to 1 for full.
global uniform sampler2D color_map : filter_linear, repeat_disable;
// The ground the map covers: corner x and z, then width and depth in meters.
// Zero size: no map, so everything is grey.
global uniform vec4 color_map_rect;
// Color everywhere, 0..1: the debug overlay's slider and the capture tool.
global uniform float color_floor;
// The highlight key, set by main.gd: the hero's position, then the range in
// meters, 0 while the key isn't held.
global uniform vec4 highlight;

// Saturation at the starting grey, at full color, and for a resident at full strain.
uniform float saturation_start : hint_range(0.0, 1.0) = 0.66;
uniform float saturation_full : hint_range(0.0, 1.5) = 1.0;
uniform float saturation_dark : hint_range(0.0, 1.0) = 0.15;
// Color multipliers for full color and for strain.
uniform vec3 tint_full : source_color = vec3(1.05, 1.0, 0.93);
uniform vec3 tint_dark : source_color = vec3(0.9, 0.96, 1.08);
// How much darker a resident gets per point of strain.
uniform float strain_darken : hint_range(0.0, 0.5) = 0.2;
// Dither cells per meter along a patch's edge: 36 is 2 render pixels at the everyday zoom.
uniform float dither_scale = 36.0;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D normal_texture : hint_normal_roughness_texture, repeat_disable, filter_nearest;

// Depth jump (world units) that counts as a silhouette edge.
uniform float wetness = 0.0;
uniform float twilight = 0.0;
uniform float depth_threshold = 0.3;
// 0..2, how different two normals must be to count as a crease.
uniform float normal_threshold = 0.35;
uniform float outline_darken : hint_range(0.0, 1.0) = 0.5;
uniform float highlight_strength : hint_range(0.0, 1.0) = 0.3;
// The highlight key's ring: the palette's window-warm.
uniform vec3 highlight_color : source_color = vec3(1.0, 0.851, 0.627);

void vertex() {
	// Cover the whole screen at the near plane (reverse-Z, Godot 4.3+).
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_texture, uv).r;
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -view.z / view.w;
}

vec3 view_normal(vec2 uv) {
	return normalize(texture(normal_texture, uv).xyz * 2.0 - 1.0);
}

vec3 saturate_to(vec3 color, float saturation) {
	float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
	return mix(vec3(luma), color, saturation);
}

// From the starting grey (0) to full color (1).
vec3 grade(vec3 color, float amount) {
	amount = clamp(amount, 0.0, 1.0);
	color = saturate_to(color, mix(saturation_start, saturation_full, amount));
	return color * mix(vec3(1.0), tint_full, amount);
}

// A resident under strain (1 or 2): greyer and darker than the street.
vec3 grade_strained(vec3 color, float strain) {
	float k = strain / 2.0;
	color = saturate_to(color, mix(saturation_start, saturation_dark, k));
	return color * mix(vec3(1.0), tint_dark, k) * (1.0 - strain_darken * strain);
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// The roughness a material wrote. Godot 4.6 stores it as is, in 8 bits.
float roughness_at(vec2 uv) {
	return texture(normal_texture, uv).a;
}

vec3 world_at(vec2 uv, mat4 inv_proj, mat4 inv_view) {
	float d = texture(depth_texture, uv).r;
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return (inv_view * vec4(view.xyz / view.w, 1.0)).xyz;
}

// A named resident (toon.gdshader's person_code) is drawn at this pixel.
bool is_person(vec2 uv) {
	return texture(depth_texture, uv).r > 0.0 && roughness_at(uv) < 0.45;
}

// Soft pools of coloured light around lit type, leaving each letter sharp.
vec3 light_spill(vec2 uv, vec2 px) {
	vec3 halo = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.785398;
		vec2 d = vec2(cos(angle), sin(angle)) * px;
		vec3 sample_light = texture(screen_texture, uv + d * 3.0).rgb;
		halo += max(sample_light - 0.34, 0.0) * 0.035;
		halo += max(texture(screen_texture, uv + d * 8.0).rgb - 0.53, 0.0) * 0.013;
	}
	return min(halo,vec3(0.38));
}

// Smooth noise, 0..1, one bump per unit.
float bumps(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash(vec3(cell, 3.0)), hash(vec3(cell + vec2(1.0, 0.0), 3.0)), f.x);
	float b = mix(hash(vec3(cell + vec2(0.0, 1.0), 3.0)), hash(vec3(cell + vec2(1.0), 3.0)), f.x);
	return mix(a, b, f.y);
}

// `density` is render pixels per meter.
vec3 sheen(vec2 uv, vec2 px, vec3 world, float density) {
	// Narrow, broken reflections on the ground, stretched down the screen.
	float fleck = hash(floor(world * vec3(5.5, 1.0, 29.0)));
	// Water lies in uneven puddles of different sizes, with a damp film between.
	float pool = bumps(world.xz * 0.45) * 0.6 + bumps(world.xz * 1.6) * 0.4;
	float gloss = 0.18 + 0.82 * smoothstep(0.4, 0.68, pool + (fleck - 0.5) * 0.12);
	vec3 reflection = vec3(0.0);
	for (int i = 0; i < 9; i++) {
		float t = (float(i) + fleck) / 9.0;
		vec2 at = uv + vec2((fleck - 0.5) * 0.23 * t, -0.1 - t * 3.5) * density * px;
		vec3 lamp = texture(screen_texture, at).rgb;
		reflection += max(lamp - 0.075, 0.0) * (1.0 - 0.68 * t) * step(0.0, at.y);
	}
	return (min(reflection, vec3(2.0)) * 0.14 + vec3(0.014, 0.038, 0.067)) * gloss * (0.32 + fleck);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	float depth = linear_depth(uv, INV_PROJECTION_MATRIX);
	vec3 normal = view_normal(uv);

	vec2 offsets[4] = vec2[](vec2(px.x, 0.0), vec2(-px.x, 0.0), vec2(0.0, px.y), vec2(0.0, -px.y));
	float depth_edge = 0.0;
	float normal_edge = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 n_uv = uv + offsets[i];
		float n_depth = linear_depth(n_uv, INV_PROJECTION_MATRIX);
		// Neighbour is further away -> this pixel is the front object's edge.
		depth_edge += clamp(n_depth - depth, 0.0, 1.0);

		// Creases only count on (roughly) the same surface, and only on one
		// side of the crease, so the highlight stays one pixel wide.
		if (abs(n_depth - depth) < depth_threshold) {
			vec3 n_normal = view_normal(n_uv);
			float diff = 1.0 - dot(normal, n_normal);
			float one_side = step(0.0, dot(normal - n_normal, vec3(1.0, 1.0, 1.0)));
			normal_edge = max(normal_edge, step(normal_threshold, diff) * one_side);
		}
	}

	// The highlight ring sits just outside a person in range: this pixel isn't
	// them, or is well behind them, and a neighbour is them.
	bool ring = false;
	if (highlight.w > 0.0) {
		bool here_person = is_person(uv);
		for (int i = 0; i < 4 && !ring; i++) {
			vec2 n_uv = uv + offsets[i];
			if (!is_person(n_uv)) {
				continue;
			}
			float n_depth = linear_depth(n_uv, INV_PROJECTION_MATRIX);
			if (here_person && depth - n_depth < depth_threshold) {
				continue;
			}
			vec3 n_world = world_at(n_uv, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
			ring = distance(n_world.xz, highlight.xz) < highlight.w;
		}
	}

	vec3 color = texture(screen_texture, uv).rgb;
	if (depth_edge > depth_threshold) {
		color *= 1.0 - outline_darken;
	} else if (normal_edge > 0.0) {
		color *= 1.0 + highlight_strength;
	}

	float raw_depth = texture(depth_texture, uv).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, raw_depth, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	float roughness = roughness_at(uv);
	if (raw_depth > 0.0 && roughness < 0.45) {
		// A named resident (toon.gdshader's person_code): their own color.
		int code = int(roughness * 32.0);
		int state = code / 3;
		int strain = code - state * 3;
		ALBEDO = strain > 0
			? grade_strained(color, float(strain))
			: grade(color, max(float(state) / 3.0, color_floor));
	} else if (raw_depth > 0.0 && roughness < 0.8) {
		ALBEDO = roughness < 0.65 ? saturate_to(color, 0.0) : grade(color, 1.0);
	} else {
		float amount = 0.0;
		if (color_map_rect.z > 0.0) {
			vec2 map_uv = (world.xz - color_map_rect.xy) / color_map_rect.zw;
			if (map_uv == clamp(map_uv, 0.0, 1.0)) {
				amount = texture(color_map, map_uv).r;
			}
		}
		// The edge as dithered blotches: each little cell of the world is in or out.
		float in_patch = step(0.01 + 0.98 * hash(floor(world * dither_scale)), amount);
		ALBEDO = grade(color, max(in_patch, color_floor));
	}
	// Separate the indigo shadows from the sodium lights. Residents keep
	// their individual story grade, even when walking between light pools.
	float value = max(max(color.r, color.g), color.b);
	float lit = smoothstep(0.13,0.65,value);
	float vignette = smoothstep(0.18,0.74,length(uv-vec2(0.5)));
	ALBEDO = mix(ALBEDO, color, lit * 0.75 * step(0.8,roughness));
	if (roughness < 0.8 && raw_depth > 0.0) {
		ALBEDO *= 1.35;
		// People never shine: the brightest clothes ease off below the glow.
		float peak = max(max(ALBEDO.r, ALBEDO.g), ALBEDO.b);
		ALBEDO *= peak > 0.6 ? (1.0 - 0.4 * exp((0.6 - peak) / 0.9)) / peak : 1.0;
		ALBEDO += vec3(0.02,0.014,0.009) * smoothstep(0.38,0.94,1.0-abs(normal.z));
	} else if (wetness > 0.0 && world.y > -0.07 && world.y < 0.085 && !(world.z < 0.0 && world.z > -6.0 && world.x > 0.0 && world.x < 14.0)) {
		ALBEDO = ALBEDO * (1.0-wetness*0.19) + wetness * sheen(uv,px,world,VIEWPORT_SIZE.y * PROJECTION_MATRIX[1][1] * 0.5);
	}
	ALBEDO = max(vec3(0.0),ALBEDO - vec3(0.008,0.005,0.0));
	ALBEDO += vec3(0.007,0.009,0.021) * (1.0 - lit);
	ALBEDO += light_spill(uv,px) * (0.50 + twilight * 0.8);
	ALBEDO *= 1.0 - vignette * 0.39;
	if (ring) {
		ALBEDO = highlight_color;
	}
}
