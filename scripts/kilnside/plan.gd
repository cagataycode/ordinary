extends RefCounted
## Metres on the street plane. North is -Z. The map and the actors use
## these same addresses, including stories that move on their third visit.

const HOMES := &"terraces_backstreets"
const SHOPS := &"shopping_street_transit_hub"
const SQUARE := &"kiln_square_civic"
const RIVER := &"school_waterfront"
const AREAS := [HOMES, SHOPS, SQUARE, RIVER]
const NAMES := ["Terraces & Backstreets", "Kiln Road & the Halt", "Kiln Square & Civic", "Chapel St & Waterfront"]

const PLACES := {
	"home": Vector2(-24, -33), "pottery": Vector2(-41, -33), "wall": Vector2(-55, -34),
	"arch": Vector2(-35, -51), "ginnel": Vector2(-10, -47), "clay_step": Vector2(-33, -14),
	"pub": Vector2(-47, -14), "cross_lane": Vector2(-17, -11), "hall_phone": Vector2(-34,-14),
	"winston_home": Vector2(-5, -14), "kiln_road": Vector2(0, 7),
	"cars": Vector2(29, -33), "platform": Vector2(42, -49), "halt": Vector2(34, -45),
	"lucky_star": Vector2(-34, 1.5), "market": Vector2(-10, 2), "laundrette": Vector2(3, -1.3),
	"lyles": Vector2(10.5, 1.5), "bakery": Vector2(10.5, -2),
	"stage": Vector2(-1, 24), "chimney": Vector2(9, 24), "bench": Vector2(16, 29),
	"phone_bench": Vector2(23, 18), "library": Vector2(40, 23), "board": Vector2(41, 22),
	"returns": Vector2(40, 16), "health": Vector2(40, 31), "job_club": Vector2(40, 40),
	"flats": Vector2(9, 35), "embankment": Vector2(7, 59),
	"school": Vector2(-39, 23), "staff_room": Vector2(-39, 19), "boiler": Vector2(-39, 34),
	"garden": Vector2(-15, 46), "cafe": Vector2(-24, 55), "counter": Vector2(-27, 55),
	"boat": Vector2(-54, 60), "canal": Vector2(-64, 45), "care_home": Vector2(21, 54),
}

const LOOKS := {
	"edna": "older", "dev": "thin", "kez": "short", "leon": "teen", "ball": "child",
	"fiona": "heavy", "gary": "broad", "nadia": "short", "train": "thin",
	"iris": "tall", "pete": "older_heavy", "ruth": "older", "malcolm": "thin", "book": "short",
	"priya": "short", "hamid": "tall", "callum": "broad", "sofia": "heavy", "trolley": "teen",
}

# Centre, length and width. A vertical street swaps the last two values.
const ROADS := [
	[0, 7, 136, 6], [34, 0, 6, 94], [-17, -21, 4, 55],
	[-33, 33, 4, 49], [-21, -30, 82, 4], [-21, -11, 82, 3],
	[-13, -48, 98, 3], [8, 49, 56, 4],
]

# Landmarks in the printed street index, by district.
const STOPS := [
	{"Pottery Row":"pottery", "Clay Street":"clay_step", "Arches Lane":"arch",
	"Ginnel":"ginnel", "Yard wall":"wall", "Kilnworkers":"pub"},
	{"Kilnside Halt":"platform", "Kilnside Cars":"cars", "Lucky Star":"lucky_star",
	"Mini Market":"market", "Laundrette":"laundrette", "Lyle's":"lyles"},
	{"Kiln chimney":"stage", "Square gardens":"bench", "East steps":"phone_bench",
	"Library":"library", "Book return":"returns", "Job club":"job_club"},
	{"Primary school":"school", "Boiler house":"boiler", "St Saggar's":"garden",
	"Towpath":"canal", "Basin Café":"cafe", "Moorings":"boat"},
]


static func point(id: StringName) -> Vector3:
	var p: Vector2 = PLACES[id]
	return Vector3(p.x, 0, p.y)


static func district(p: Vector3) -> int:
	if p.z < -8 and p.x < 23:
		return 0
	if p.z < 13:
		return 1
	return 3 if p.x < -15 or p.z > 51 else 2
