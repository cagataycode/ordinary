class_name TimeWindow
extends Resource
## When something can happen: a span of the game day, on some days of the
## week. Times are written as on a clock, "18:00" to "2:00"; an end in the
## small hours runs past midnight and still belongs to the same game day
## (GameTime). The end is not included.

@export_flags("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun") var days := GameTime.EVERY_DAY
@export var start := "6:00"
@export var end := "3:00"


static func make(from: String, to: String, on_days := GameTime.EVERY_DAY) -> TimeWindow:
	var w := TimeWindow.new()
	w.start = from
	w.end = to
	w.days = on_days
	return w


func start_minute() -> int:
	return GameTime.parse(start)


func end_minute() -> int:
	return GameTime.parse(end)


func is_valid() -> bool:
	var s := start_minute()
	return s >= 0 and end_minute() > s and days & GameTime.EVERY_DAY != 0


func contains(day: int, minute: int) -> bool:
	return GameTime.on_day(days, day) and minute >= start_minute() and minute < end_minute()


## True if the hero is free for some of this window on at least one of its
## days: before the train or after it on weekdays, or at the weekend.
func meets_free_time() -> bool:
	var s := start_minute()
	var e := end_minute()
	for day in 7:
		if not GameTime.on_day(days, day):
			continue
		for span in GameTime.free_spans(day):
			if s < span.y and e > span.x:
				return true
	return false


## "Mon, Wed, Fri 18:30–19:30" or "every day 18:00–2:00", for the debug
## overlay and messages.
func describe() -> String:
	var names := PackedStringArray()
	for day in 7:
		if GameTime.on_day(days, day):
			names.append(GameTime.WEEKDAY_NAMES[day].left(3))
	var when := "every day" if days & GameTime.EVERY_DAY == GameTime.EVERY_DAY else ", ".join(names)
	return "%s %s–%s" % [when, start, end]
