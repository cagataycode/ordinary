extends RefCounted
## A page of street sounds and a record of what people actually said.
## Resolve windows against free time, including the hours after midnight.
const Plan = preload("res://scripts/kilnside/plan.gd")


static func address(id: StringName) -> String:
	for group: Dictionary in Plan.STOPS:
		var name = group.find_key(String(id))
		if name:
			return name
	return {"bakery":"Inside Lyle's","chimney":"Kiln Square","home":"No. 12"}.get(String(id),String(id).capitalize())


static func next_visit(s: StoryState) -> Dictionary:
	if s.is_done():
		return {}
	var first := Clock.day if s.can_play(Clock.day) else Clock.day + 1
	for day in range(first,first+8):
		var best := {}
		for span in GameTime.free_spans(day):
			for w in s.situation().windows:
				if not GameTime.on_day(w.days,day):
					continue
				var start := maxi(span.x,w.start_minute())
				var end := mini(span.y,w.end_minute())
				if day == Clock.day:
					start = maxi(start,Clock.minute)
				if start < end and start < best.get("at",GameTime.LATEST):
					best = {day=day, at=start, until=end, place=s.situation().place, story=s}
		if best:
			return best
	return {}


static func today() -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	for s in Stories.book.all():
		if not s.can_play(Clock.day):
			continue
		var visit := next_visit(s)
		if visit and visit.day == Clock.day:
			lines.append(visit)
	lines.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.at != b.at:
			return a.at < b.at
		var left := Stories.book.area_warmth(a.story.story.area)
		var right := Stories.book.area_warmth(b.story.story.area)
		return left < right if left != right else a.until < b.until)
	return lines


static func remembered() -> Array[StoryState]:
	var people: Array[StoryState] = []
	for s in Stories.book.all():
		if s.last_visit() >= 0:
			people.append(s)
	people.sort_custom(func(a: StoryState,b: StoryState): return a.last_visit() > b.last_visit())
	return people
