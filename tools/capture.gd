extends SceneTree
## Runs the game and saves 1280x720 screenshots, so visual changes can be
## checked without playing. Opens a window for a few seconds.
##
## Usage, from the project folder:
##   tools/godot.sh --path . -s res://tools/capture.gd -- [options]
##
## Options:
##   --out <folder>      Where to save PNGs (default: user://captures).
##   --scene <res path>  Scene to load (default: the project's main scene).
##   --color <list>      Comma-separated amounts of color everywhere, 0 to 1,
##                       e.g. 0,0.5,1. Saves one shot per value at the default
##                       camera view. Without it, or --spread, saves every zoom
##                       level at two rotations.
##   --spread <patches>  Patches of color, "x,z,radius" separated by ";", e.g.
##                       "1.5,1.5,6;10,1.5,20". Saves one shot.
##   --zoom <index>      Camera zoom level for --color and --spread shots (default 0).
##                       On its own, saves one shot, "zoom<index>", at that level.
##   --set <list>        Properties to set on the scene's root before it enters
##                       the tree, "name=value" separated by ";", values parsed
##                       with str_to_var, e.g. "turn=2.356".
##   --hide <names>      Comma-separated node names under the scene root to hide,
##                       e.g. Player,ClickMarker for clean backdrop frames.
##   --at <x,z>          Move the Player there first, so the camera frames it.

const SETTLE_SECONDS := 0.6


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := _parse_args(OS.get_cmdline_user_args())
	var out_dir: String = args.get("out", ProjectSettings.globalize_path("user://captures"))
	var scene_path: String = args.get("scene", ProjectSettings.get_setting("application/run/main_scene"))
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.mode = Window.MODE_WINDOWED  # The game itself opens full screen.
	root.size = root.content_scale_size

	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("capture: could not load scene %s" % scene_path)
		quit(1)
		return
	var scene := packed.instantiate()
	for pair in (args.get("set", "") as String).split(";", false):
		var parts := pair.split("=", true, 1)
		if parts.size() == 2:
			scene.set(parts[0].strip_edges(), str_to_var(parts[1]))
	root.add_child(scene)
	if args.has("at"):
		var xz := (args["at"] as String).split_floats(",")
		var player := scene.get_node_or_null("Player") as Node3D
		if player and xz.size() == 2:
			player.global_position = Vector3(xz[0], player.global_position.y, xz[1])
	for node_name in (args.get("hide", "") as String).split(",", false):
		var node := scene.get_node_or_null(node_name) as Node3D
		if node:
			node.visible = false
	await create_timer(SETTLE_SECONDS).timeout

	var rig := _find_camera_rig(scene)
	var spread := root.get_tree().get_first_node_in_group(&"color_spread")
	if (args.has("color") or args.has("spread")) and rig and args.has("zoom"):
		rig.set_zoom(int(args["zoom"]))
		await create_timer(SETTLE_SECONDS).timeout
	if args.has("spread") and spread:
		for patch in (args["spread"] as String).split(";", false):
			var v := patch.split_floats(",")
			if v.size() == 3:
				spread.add_debug_patch(Vector3(v[0], 0.0, v[1]), v[2])
		await create_timer(0.3).timeout
		await _save(out_dir, "spread")
	elif args.has("color") and spread:
		for value in (args["color"] as String).split(","):
			spread.color_floor = value.to_float()
			await create_timer(0.3).timeout
			await _save(out_dir, "color_%.2f" % value.to_float())
	elif rig == null:
		await _save(out_dir, "scene")
	elif args.has("zoom"):
		rig.set_zoom(int(args["zoom"]))
		await create_timer(SETTLE_SECONDS).timeout
		await _save(out_dir, "zoom%d" % int(args["zoom"]))
	else:
		for turn in 2:
			for zoom in rig.zoom_levels.size():
				rig.set_zoom(zoom)
				await create_timer(SETTLE_SECONDS).timeout
				await _save(out_dir, "zoom%d_yaw%d" % [zoom, posmod(int(rig.yaw_degrees), 360)])
			rig.rotate_by(1)
	quit()


func _save(out_dir: String, label: String) -> void:
	# Rebuilds (color dressing) can stall a frame: save only freshly drawn ones.
	for i in 3:
		await RenderingServer.frame_post_draw
	var path := out_dir.path_join(label + ".png")
	root.get_texture().get_image().save_png(path)
	print("capture: saved ", path)


## Finds the camera rig by its API so this script doesn't depend on class names.
func _find_camera_rig(node: Node) -> Node:
	if node.has_method("set_zoom") and node.has_method("rotate_by") and "zoom_levels" in node:
		return node
	for child in node.get_children():
		var found := _find_camera_rig(child)
		if found:
			return found
	return null


func _parse_args(raw: PackedStringArray) -> Dictionary:
	var parsed := {}
	var i := 0
	while i < raw.size():
		var key := raw[i]
		if key.begins_with("--") and i + 1 < raw.size():
			parsed[key.trim_prefix("--")] = raw[i + 1]
			i += 2
		else:
			i += 1
	return parsed
