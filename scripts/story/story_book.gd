class_name StoryBook
extends RefCounted
## Every story's state, by id, and the sums across them
## (docs/design.md#area-warmth).

var _states: Dictionary[StringName, StoryState] = {}


## Loads every story resource in a folder. Works in exported games too.
static func from_folder(path: String) -> StoryBook:
	var book := StoryBook.new()
	if not DirAccess.dir_exists_absolute(path):
		return book
	for file in ResourceLoader.list_directory(path):
		var story := load(path.path_join(file)) as StoryDef
		if story:
			book.add(story)
	return book


func add(story: StoryDef) -> StoryState:
	if _states.has(story.id):
		push_error("StoryBook: two stories with the id %s" % story.id)
	var s := StoryState.new(story)
	_states[story.id] = s
	return s


func state_of(id: StringName) -> StoryState:
	return _states.get(id)


func all() -> Array[StoryState]:
	var list: Array[StoryState] = []
	for s in _states.values():
		list.append(s)
	return list


## The night: every story applies what happened today.
func settle(new_day: int) -> void:
	for s in _states.values():
		s.settle(new_day)


## Every patch of color the stories have spread, for the color map:
## [{source = place id, radius = meters}].
func patches() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for s in _states.values():
		found.append_array(s.patches())
	return found


## The home areas the stories belong to, sorted.
func areas() -> Array[StringName]:
	var found: Array[StringName] = []
	for s in _states.values():
		if s.story.area not in found:
			found.append(s.story.area)
	found.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return found


## The sum of the area's required stories' warmth over its most, so 0 at the
## start, 1 when everyone contributes, and -2/3 if everyone's at full strain.
## Optional stories don't count.
func area_warmth(area: StringName) -> float:
	var total := 0
	var required := 0
	for s in _states.values():
		if s.story.area == area and s.story.required:
			total += s.warmth()
			required += 1
	if required == 0:
		return 0.0
	return float(total) / (StoryState.State.CONTRIBUTING * required)


## Called after settlement. No calendar deadline, and no optional story gates it.
func ready_for_festival() -> bool:
	var districts := areas()
	if districts.size() != 4:
		return false
	for area in districts:
		if area_warmth(area) < 0.6:
			return false
	return true
