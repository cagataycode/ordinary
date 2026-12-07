class_name Palette
## The design system's palette, read from assets/palette/pixel-rpg.gpl.
## Colors are by token name ("brick", "lamp-sodium"). Shade steps follow the
## design system: darker mixes toward "slate", lighter toward "frame".

const PATH := "res://assets/palette/pixel-rpg.gpl"

static var _colors := {}


static func color(token: String) -> Color:
	if _colors.is_empty():
		_load()
	if not _colors.has(token):
		push_warning("Palette: unknown token '%s'" % token)
		return Color.MAGENTA
	return _colors[token]


static func has(token: String) -> bool:
	if _colors.is_empty():
		_load()
	return _colors.has(token)


## k < 0 darkens toward slate, k > 0 lightens toward frame.
static func shade(c: Color, k: float) -> Color:
	return c.lerp(color("slate" if k < 0.0 else "frame"), absf(k))


static func _load() -> void:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		push_error("Palette: can't read %s" % PATH)
		return
	while not file.eof_reached():
		var parts := file.get_line().split("\t")
		if parts.size() != 2:
			continue
		var rgb := parts[0].split(" ", false)
		if rgb.size() == 3 and rgb[0].is_valid_int():
			_colors[parts[1].strip_edges()] = Color8(int(rgb[0]), int(rgb[1]), int(rgb[2]))
