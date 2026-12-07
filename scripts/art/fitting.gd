@tool
class_name Fitting
extends Node3D
## One indoor fitting from RoomKit, placed by hand in a room
## (docs/interiors.md). +Z faces into the room. The node's name is the
## fitting's anchor name, so story data and spots can refer to it ("Machine4",
## "Bench", "Radio"); keep names that a story uses stable.

@export var kind := RoomKit.Kind.WASHER:
	set(v): kind = v; _queue()
@export var variant := 0:
	set(v): variant = v; _queue()
## Its text: a machine's number, a sign's words.
@export var label := "":
	set(v): label = v; _queue()
## Off for things too small or high to walk into (a radio, a tube light).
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


## The fitting's footprint in its own space: width along X, depth along Z.
func footprint() -> Vector2:
	return RoomKit.SIZE[kind]


func _rebuild() -> void:
	_queued = false
	var m := MeshKit.new()
	var lights := RoomKit.place(m, kind, Vector3.ZERO, 0.0, variant, label)
	if _mesh_node == null:
		_mesh_node = MeshInstance3D.new()
		add_child(_mesh_node, false, Node.INTERNAL_MODE_FRONT)
		_lights = Node3D.new()
		add_child(_lights, false, Node.INTERNAL_MODE_FRONT)
	var mesh := m.build(RoomKit.sign_overrides(m))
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
		var light := RoomKit.make_light(l.kind)
		light.position = l.position
		_lights.add_child(light)
