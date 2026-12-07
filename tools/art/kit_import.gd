@tool
extends EditorScenePostImport
## Post-import script for hand-made props and pieces exported from Blender as
## glTF. Set it as a model's import script. It:
## - swaps every glTF material for the shared toon material of the same name
##   (KitMaterials: "<token>", "t_<texture>", "e_<texture>"). Library models
##   name their materials their own way: a "<model>.tokens.cfg" next to the
##   file maps them, e.g. [materials] M_Main="hero-coat". Skinned meshes get
##   grain-free versions, since world-space grain crawls over a moving body;
## - turns empties named "Light_<kind>_<n>" into lights (PropKit.LIGHTS kinds).
## Collision comes from Godot's own "-col" name suffix.
## Buildings, streets and street furniture are generated in Godot instead:
## see scripts/art/.


var _aliases := {}


func _post_import(scene: Node) -> Object:
	_aliases = _read_aliases(get_source_file())
	_convert(scene, scene)
	return scene


func _read_aliases(source_file: String) -> Dictionary:
	var config := ConfigFile.new()
	if config.load(source_file.get_basename() + ".tokens.cfg") != OK:
		return {}
	var aliases := {}
	for key in config.get_section_keys("materials"):
		aliases[key] = config.get_value("materials", key)
	return aliases


func _convert(node: Node, owner: Node) -> void:
	for child in node.get_children():
		_convert(child, owner)
	if node is MeshInstance3D:
		var instance := node as MeshInstance3D
		var skinned := instance.skin != null
		var mesh: Mesh = instance.mesh
		for i in mesh.get_surface_count():
			var source := mesh.surface_get_material(i)
			if source:
				var token: String = _aliases.get(source.resource_name, source.resource_name)
				mesh.surface_set_material(i, KitMaterials.get_material(token, skinned))
	elif node.name.begins_with("Light_"):
		var kind := String(node.name).get_slice("_", 1)
		if not PropKit.LIGHTS.has(kind):
			push_warning("kit_import: unknown light kind in '%s'" % node.name)
			return
		var light := PropKit.make_light(kind)
		light.name = node.name
		light.transform = (node as Node3D).transform
		node.replace_by(light)
		light.owner = owner
		node.free()
