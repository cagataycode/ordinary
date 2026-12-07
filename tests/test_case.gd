extends RefCounted
## Base for test scripts. run_tests.gd makes a fresh instance for each method
## named test_*, calls it, then calls cleanup. A test passes when it records
## no failures.

var failures := PackedStringArray()
var _nodes: Array[Node] = []


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%s: got %s, wanted %s" % [message, var_to_str(actual), var_to_str(expected)])


func check_near(actual: float, expected: float, message: String) -> void:
	if not is_equal_approx(actual, expected):
		failures.append("%s: got %s, wanted %s" % [message, actual, expected])


## Frees the node after the test.
func autofree(node: Node) -> Node:
	_nodes.append(node)
	return node


func cleanup() -> void:
	for node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()
