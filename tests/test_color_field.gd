extends "res://tests/test_case.gd"

## A 30 m × 12 m test ground, laid out in cells of 0.5 m:
##   z 0..4    the north pavement, x 0..30
##   z 4..5    a wall, x 0..26 (it ends 4 m short of the east end)
##   z 5..9    the south pavement, x 0..30
##   z 9..12   a building: no ground, only its face
var field: ColorField


func _init() -> void:
	field = ColorField.new(Vector2.ZERO, Vector2i(60, 24))
	field.mark_walkable_rect(Rect2(0, 0, 30, 4))
	field.mark_walkable_rect(Rect2(0, 5, 30, 4))
	field.mark_walkable_rect(Rect2(26, 4, 4, 1))  # round the end of the wall
	field.finish()
	field.ragged = 0.0
	field.feather = 0.5
	field.add_source(&"shop", Vector3(2, 0, 2))


func paint(radius: float) -> void:
	field.paint([{source = &"shop", radius = radius}])


func at(x: float, z: float) -> float:
	return field.value_at(Vector3(x, 0, z))


func test_color_fills_its_radius_along_the_ground() -> void:
	paint(6.0)
	check_near(at(2, 2), 1.0, "at the place")
	check_near(at(6.5, 2), 1.0, "4.5 m along")
	check_near(at(10, 2), 0.0, "8 m along")


func test_nothing_paints_with_no_patches() -> void:
	field.paint([])
	check_near(at(2, 2), 0.0, "grey")


func test_color_goes_round_a_wall_not_through_it() -> void:
	paint(8.0)
	check_near(at(2, 6), 0.0, "straight across the wall, 4 m away, but 52 m round it")
	paint(60.0)
	check(at(2, 6) > 0.9, "a patch big enough to go round reaches it")


func test_color_climbs_onto_a_face_but_not_into_it() -> void:
	paint(60.0)  # the building is on the far side of the wall
	check(at(5, 9.25) > 0.9, "the face beside the pavement")
	check(at(5, 10.25) > 0.9, "1.25 m up it")
	check_near(at(5, 11.25), 0.0, "deep inside the building")


func test_a_wall_takes_color_from_both_sides_without_passing_it_on() -> void:
	paint(3.0)
	check(at(2, 4.25) > 0.9, "the wall beside the colored pavement")
	check_near(at(2, 5.25), 0.0, "the pavement on its far side")


func test_the_edge_fades_over_the_feather() -> void:
	field.feather = 2.0
	paint(6.0)
	var x := 2.25 + 6.0  # a cell center 6 m from the place's cell center
	check(at(x, 2.25) > 0.3 and at(x, 2.25) < 0.7, "half color at the edge: %s" % at(x, 2.25))


func test_overlapping_patches_take_the_stronger() -> void:
	field.add_source(&"cafe", Vector3(12, 0, 2))
	field.paint([{source = &"shop", radius = 6.0}, {source = &"cafe", radius = 2.0}])
	check_near(at(6.5, 2), 1.0, "the shop's")
	check_near(at(12, 2), 1.0, "the cafe's")
	check_near(at(9.5, 2), 0.0, "between them")


func test_unknown_places_are_skipped() -> void:
	field.paint([{source = &"nowhere", radius = 10.0}])
	check_near(at(2, 2), 0.0, "grey")


func test_a_place_snaps_to_the_ground() -> void:
	check(field.add_source(&"door", Vector3(5, 0, 10)), "a door in the building's face")
	field.paint([{source = &"door", radius = 1.0}])
	check(at(5, 8.75) > 0.9, "colors the pavement in front")
	check(not field.add_source(&"far", Vector3(5, 0, 40)), "nothing walkable nearby")


func test_the_image_holds_the_color() -> void:
	paint(6.0)
	var c := field.cell_of(Vector3(2, 0, 2))
	check_near(field.image.get_pixel(c.x, c.y).r, 1.0, "full color in the image")
	check_eq(field.rect(), Vector4(0, 0, 30, 12), "the ground it covers")


func test_a_field_from_a_navigation_mesh() -> void:
	var nav := NavigationMesh.new()
	nav.vertices = PackedVector3Array([
		Vector3(0, 0, 0), Vector3(10, 0, 0), Vector3(10, 0, 3), Vector3(0, 0, 3),
	])
	nav.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var f := ColorField.from_navigation(nav, Transform3D(Basis(), Vector3(100, 0, 0)), 2.0)
	check_eq(f.origin, Vector2(98, -2), "the corner, with the margin")
	check(f.is_walkable(Vector3(105, 0, 1.5)), "inside the polygon")
	check(not f.is_walkable(Vector3(105, 0, 4.5)), "outside it")
