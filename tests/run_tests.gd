extends SceneTree
## Runs every method named test_* in every tests/**/test_*.gd script, prints
## what failed, and quits with 1 if anything did. An optional word after --
## runs only the scripts whose file name contains it.
##   tools/godot.sh --headless --path . -s res://tests/run_tests.gd [-- clock]

const ROOT := "res://tests"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var only := args[0] if args.size() > 0 else ""
	var passed := 0
	var failed := 0
	for path in _test_scripts(ROOT):
		if only and only not in path.get_file():
			continue
		var script := load(path) as GDScript
		if not script or not script.can_instantiate():
			print("FAIL %s: doesn't load" % path)
			failed += 1
			continue
		for method in script.get_script_method_list():
			var test_name: String = method.name
			if not test_name.begins_with("test_"):
				continue
			var case: RefCounted = script.new()
			case.call(test_name)
			case.call(&"cleanup")
			var failures: PackedStringArray = case.get(&"failures")
			if failures.is_empty():
				passed += 1
			else:
				failed += 1
				print("FAIL %s %s" % [path.get_file(), test_name])
				for f in failures:
					print("     %s" % f)
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _test_scripts(dir_path: String) -> PackedStringArray:
	var found := PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if not dir:
		return found
	for sub in dir.get_directories():
		found.append_array(_test_scripts(dir_path.path_join(sub)))
	for file in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd"):
			found.append(dir_path.path_join(file))
	found.sort()
	return found
