extends Node3D
## Short showers and, on the last walk, embers from the kiln.
var _rain: GPUParticles3D
var _sparks: GPUParticles3D
var _grade: ShaderMaterial
var _wet := 0.0


func setup(cam: Camera3D) -> void:
	var pass_node: MeshInstance3D = cam.get_node("OutlinePass")
	_grade = pass_node.get_active_material(0).duplicate()
	pass_node.material_override = _grade
	if DisplayServer.get_name() == "headless":
		return
	_rain = _particles(false)
	_sparks = _particles(true)


func _particles(fire: bool) -> GPUParticles3D:
	var drops := GPUParticles3D.new()
	drops.amount = 140 if fire else 580
	drops.lifetime = 5.2 if fire else 0.78
	drops.preprocess = drops.lifetime
	drops.visibility_aabb = AABB(Vector3(-16,-11,-16),Vector3(32,23,32))
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(8,0.2,7) if fire else Vector3(12,0.1,12)
	mat.direction = Vector3.UP if fire else Vector3.DOWN
	mat.spread = 22 if fire else 2
	mat.initial_velocity_min = 0.9 if fire else 10
	mat.initial_velocity_max = 2 if fire else 13
	mat.gravity = Vector3(0.13,0,0.08) if fire else Vector3(-2,-6,0)
	mat.scale_min = 0.43
	mat.scale_max = 1.18
	drops.process_material = mat
	var particle := BoxMesh.new()
	particle.size = Vector3(0.048,0.053,0.048) if fire else Vector3(0.015,0.162,0.015)
	var tint := StandardMaterial3D.new()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.albedo_color = Color("ffe596ed") if fire else Color("b0d8ff51")
	particle.material = tint
	drops.draw_pass_1 = particle
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drops)
	return drops


func light(hour: int, dusk: float, title: bool, festival: bool) -> void:
	_wet = 0 if festival else (1.0 if title or (Clock.day%3 == 0 and hour < 9) else (0.63 if hour >= 19 else 0.12))
	_grade.set_shader_parameter("wetness",_wet)
	_grade.set_shader_parameter("twilight",dusk)


func follow(at: Vector3, inside: bool, festival: bool) -> void:
	if not _rain:
		return
	_rain.visible = _wet >= 0.6 and not festival and not inside
	_rain.emitting = _rain.visible
	_rain.global_position = at + Vector3.UP*7.9
	_sparks.visible = festival
	_sparks.emitting = festival
	_sparks.global_position = at
