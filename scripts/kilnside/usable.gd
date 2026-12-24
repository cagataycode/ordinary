class_name Usable
extends Marker3D
## Something on the street the hero can use: a counter, a machine, a sign.
## Its origin is the thing's foot; `stand` is where the hero uses it from.

var title := ""
## What using it does, as the hint shows it: "Buy something".
var prompt := ""
var stand := Vector3.ZERO  ## In the world.
var height := 1.6
var half_width := 0.7
## How close to `stand` the hero has to be.
var reach := 1.3
## Whether it can be used now, and the shop whose hours to give if it can't.
var open := func() -> bool: return true
var shut_title := ""
var action := Callable()


func _enter_tree() -> void:
	add_to_group(&"usables")


func distance(from: Vector3) -> float:
	return Vector2(from.x - stand.x, from.z - stand.z).length()
