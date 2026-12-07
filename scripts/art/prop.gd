@tool
class_name Prop
extends Node3D
## One piece of street furniture from PropKit, placed by hand. Turn it with
## the node's rotation; +Z faces the road. Streets place lamps, bins and
## trees themselves; use this for the rest (benches, bollards, A-boards...).

@export var kind := PropKit.Kind.BENCH:
	set(v): kind = v; _queue()
@export var variant := 0:
	set(v): variant = v; _queue()
@export var collision := true:
	set(v): collision = v; _queue()

var _mesh_node: MeshInstance3D
var _body: StaticBody3D
var _lights: Node3D
var _queued := false


func _ready() -> void:
	_rebuild()


func _queue() -> void:
	if _queued or not is_inside_tree():
		return
	_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_queued = false
	var m := MeshKit.new()
	var lights := PropKit.place(m, kind, Vector3.ZERO, 0.0, variant)
	if _mesh_node == null:
		_mesh_node = MeshInstance3D.new()
		add_child(_mesh_node, false, Node.INTERNAL_MODE_FRONT)
		_lights = Node3D.new()
		add_child(_lights, false, Node.INTERNAL_MODE_FRONT)
	var mesh := m.build()
	_mesh_node.mesh = mesh
	if _body:
		_body.queue_free()
		_body = null
	if collision:
		_body = StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = mesh.create_convex_shape()
		_body.add_child(shape)
		add_child(_body, false, Node.INTERNAL_MODE_FRONT)
	for child in _lights.get_children():
		child.queue_free()
	for l: Dictionary in lights:
		var light := PropKit.make_light(l.kind)
		light.position = l.position
		_lights.add_child(light)
