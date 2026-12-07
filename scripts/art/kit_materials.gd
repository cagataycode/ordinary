class_name KitMaterials
## Toon materials for generated and imported kit meshes, shared by name:
##   "<token>"      flat palette color; light tokens also glow
##   "t_<texture>"  res://assets/textures/street/<texture>.png
##   "e_<texture>"  that texture lit (its "<texture>_emit.png" mask if present)
## Values follow the design system's light tokens.

const TOON := preload("res://shaders/toon.gdshader")
const TEXTURE_DIR := "res://assets/textures/street/"

## Palette tokens that give off light, and how strongly.
const EMISSIVE_TOKENS := {
	"lamp-sodium": 2.0,
	"window-warm": 1.5,
	"screen-cold": 1.2,
	"neon-rose": 1.5,
	"neon-cyan": 1.5,
	"ember": 1.5,
}
const TEXTURE_EMISSION := 0.6
## Lit textures carry their look in emission; a dim albedo keeps nearby lights
## from washing them out.
const LIT_ALBEDO := Color(0.3, 0.3, 0.3)
const TEXTURE_GRAIN := 0.03


## Light bands on bodies: a lit side and a shadow side per garment, so a figure
## reads as a few flat shapes, like a drawn sprite.
const BODY_BANDS := 2.0

static var _cache := {}


## `body`: for skinned meshes (characters). No world-space grain, which would
## crawl over a body as it moves, and fewer light bands.
static func get_material(mat_name: String, body := false) -> ShaderMaterial:
	if body:
		var key := "body:" + mat_name
		if not _cache.has(key):
			var still := get_material(mat_name)
			var mat := still.duplicate() as ShaderMaterial
			mat.set_shader_parameter("grain", 0.0)
			mat.set_shader_parameter("bands", BODY_BANDS)
			mat.resource_name = mat_name
			_cache[key] = mat
		return _cache[key]
	if _cache.has(mat_name):
		return _cache[mat_name]
	var mat: ShaderMaterial
	if mat_name.begins_with("t_") or mat_name.begins_with("e_"):
		var tex_name := mat_name.substr(2)
		var tex: Texture2D = load(TEXTURE_DIR + tex_name + ".png")
		var mask_path := TEXTURE_DIR + tex_name + "_emit.png"
		var mask: Texture2D = load(mask_path) if ResourceLoader.exists(mask_path) else null
		mat = textured(tex, mat_name.begins_with("e_"), mask)
	else:
		mat = flat(mat_name)
	mat.resource_name = mat_name
	_cache[mat_name] = mat
	return mat


static func flat(token: String) -> ShaderMaterial:
	var mat := _new()
	var c := Palette.color(token)
	mat.set_shader_parameter("albedo", c)
	if EMISSIVE_TOKENS.has(token):
		mat.set_shader_parameter("emission", c)
		mat.set_shader_parameter("emission_energy", EMISSIVE_TOKENS[token])
	return mat


## A painted texture; lit ones glow with the texture itself, or with `mask`.
static func textured(tex: Texture2D, lit := false, mask: Texture2D = null) -> ShaderMaterial:
	var mat := _new()
	mat.set_shader_parameter("albedo", LIT_ALBEDO if lit else Color.WHITE)
	mat.set_shader_parameter("albedo_texture", tex)
	mat.set_shader_parameter("grain", TEXTURE_GRAIN)
	if lit:
		mat.set_shader_parameter("emission", Color.WHITE)
		mat.set_shader_parameter("emission_texture", mask if mask else tex)
		mat.set_shader_parameter("emission_energy", TEXTURE_EMISSION)
	return mat


static func _new() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TOON
	return mat
