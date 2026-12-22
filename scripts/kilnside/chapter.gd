extends "res://scripts/main.gd"
const Plan = preload("res://scripts/kilnside/plan.gd")
const District = preload("res://scripts/kilnside/district.gd")
var town := District.new()


func _enter_tree() -> void:
	Stories.timeless = false
	for path in ["Area/Street","Area/EastStreet","Area/Junction","Area/BendStreet","Home","Laundrette","Lyles","Halt"]:
		$Level.get_node(path).free()
	$Player.position = Plan.point("home") + Vector3.UP*0.05
	$CameraRig.yaw_degrees = 25
	$CameraRig.pitch_degrees = -33
	$CameraRig.zoom_index = 1


func _ready() -> void:
	town.build(level)
	super._ready()


func _process(delta: float) -> void:
	super._process(delta)
	town.cut_away(player.global_position,camera_rig.camera)
