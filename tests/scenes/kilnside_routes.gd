extends Node
## Catch misplaced entrances, disconnected pavements and missing residents.
const Plan = preload("res://scripts/kilnside/plan.gd")


func _ready() -> void:
	var game := preload("res://scenes/kilnside.tscn").instantiate()
	add_child(game)
	await game.level.bake_finished
	var map: RID = game.level.get_world_3d().navigation_map
	for i in 200:
		await get_tree().process_frame
		if NavigationServer3D.map_get_closest_point(map, Plan.point("home")).distance_to(Plan.point("home")) < 1:
			break
	var failures := []
	for s in Stories.book.all():
		if not game.town.spots.has(s.story.id):
			failures.append(s.story.id)
		for situation in s.story.situations:
			if not Plan.PLACES.has(situation.place):
				failures.append(situation.place)
	for place in Plan.PLACES:
		var goal := Plan.point(place)
		var path := NavigationServer3D.map_get_path(map, Plan.point("home"), goal, true)
		if path.is_empty() or path[-1].distance_to(goal) > 0.9:
			failures.append(place)
	if failures:
		print("FAIL Kilnside routes: ", failures)
		get_tree().quit(1)
	else:
		print("PASS Kilnside routes: all story places reachable from home")
		get_tree().quit()
