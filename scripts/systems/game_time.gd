class_name GameTime
## Time arithmetic shared by the clock, routines and situations
## (docs/design.md#days-and-time). Plain functions, no state.
##
## A game day runs from waking (6:00, or 9:00 at weekends) until the hero
## sleeps, at 3:00 the next morning at the latest. Times are minutes from the
## midnight that starts the day, so the small hours run on past 1440: 1:30 on
## Saturday night is Saturday's 1530, not Sunday's 90. A night belongs to the
## day before it, the way people say "Saturday night".
##
## Day 0 is the Monday the game starts on.

enum Weekday { MONDAY, TUESDAY, WEDNESDAY, THURSDAY, FRIDAY, SATURDAY, SUNDAY }

const WEEKDAY_NAMES: PackedStringArray = [
	"Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday",
]

## Masks of days for TimeWindow.days, one bit per Weekday.
const WEEKDAYS := 0b0011111
const WEEKEND := 0b1100000
const EVERY_DAY := 0b1111111

const MINUTES_PER_DAY := 1440

## The hero's day, from the weekday table in docs/design.md#days-and-time.
const WEEKDAY_WAKE := 6 * 60
const WEEKEND_WAKE := 9 * 60
const OUT_OF_DOOR := 6 * 60 + 30
const TRAIN_OUT := 8 * 60 + 20
const WORK_START := 9 * 60
const WORK_END := 17 * 60
const TRAIN_BACK := 17 * 60 + 30
## The latest the hero stays out: 3:00 the next morning.
const LATEST := MINUTES_PER_DAY + 3 * 60

## Clock times before this belong to the night after midnight. Nothing
## happens between 3:00 and 6:00, so any edge between the two would do.
const NIGHT_EDGE := 4 * 60


static func weekday(day: int) -> int:
	return posmod(day, 7)


static func weekday_name(day: int) -> String:
	return WEEKDAY_NAMES[weekday(day)]


static func is_weekend(day: int) -> bool:
	return weekday(day) >= Weekday.SATURDAY


static func on_day(days: int, day: int) -> bool:
	return days & (1 << weekday(day)) != 0


static func wake_minute(day: int) -> int:
	return WEEKEND_WAKE if is_weekend(day) else WEEKDAY_WAKE


## The spans of a day the hero is free to walk about, as [start, end) pairs:
## before the train and after it on weekdays, all day at weekends.
static func free_spans(day: int) -> Array[Vector2i]:
	if is_weekend(day):
		return [Vector2i(WEEKEND_WAKE, LATEST)]
	return [Vector2i(OUT_OF_DOOR, TRAIN_OUT), Vector2i(TRAIN_BACK, LATEST)]


## Where the hero's day has them (docs/design.md#days-and-time).
enum HeroPhase {
	MORNING,  ## At home, the skippable routine from waking to 6:30.
	FREE,  ## Out, choosing where to be.
	AWAY,  ## On the train and at work.
}

## From 8:00 to the train the hero keeps checking their watch.
const WATCH_FROM := 8 * 60
## Sleeping is possible from this time: a day can't be slept away.
const SLEEP_FROM := 18 * 60


static func hero_phase(day: int, minute: int) -> HeroPhase:
	if is_weekend(day):
		return HeroPhase.FREE
	if minute < OUT_OF_DOOR:
		return HeroPhase.MORNING
	if minute >= TRAIN_OUT and minute < TRAIN_BACK:
		return HeroPhase.AWAY
	return HeroPhase.FREE


## The train is due or gone and the hero isn't on it yet: on a weekday, from
## 8:20 until they'd be back.
static func train_due(day: int, minute: int) -> bool:
	return not is_weekend(day) and minute >= TRAIN_OUT and minute < TRAIN_BACK


static func checks_watch(day: int, minute: int) -> bool:
	return not is_weekend(day) and minute >= WATCH_FROM and minute < TRAIN_OUT


static func can_sleep(minute: int) -> bool:
	return minute >= SLEEP_FROM


static func is_free(day: int, minute: int) -> bool:
	for span in free_spans(day):
		if minute >= span.x and minute < span.y:
			return true
	return false


## A time written as on a clock, "18:00" or "2:00", as minutes of the game
## day: times in the small hours come after midnight ("2:00" is 1560), and
## "24:00" is midnight. Returns -1 if the text isn't a time.
static func parse(text: String) -> int:
	var parts := text.strip_edges().split(":")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return -1
	var h := parts[0].to_int()
	var m := parts[1].to_int()
	if h < 0 or h > 24 or m < 0 or m > 59 or (h == 24 and m != 0):
		return -1
	return after_midnight(h * 60 + m)


## A time on the face of a clock (0 to 1439) as minutes of the game day.
static func after_midnight(clock_minute: int) -> int:
	return clock_minute + MINUTES_PER_DAY if clock_minute < NIGHT_EDGE else clock_minute


## Minutes of the game day back to the face of a clock, 0 to 1439.
static func on_clock(minute: int) -> int:
	return posmod(minute, MINUTES_PER_DAY)


@warning_ignore("integer_division")
static func hour(minute: int) -> int:
	return on_clock(minute) / 60


## "6:30", "18:05", "1:30".
@warning_ignore("integer_division")
static func format(minute: int) -> String:
	var m := on_clock(minute)
	return "%d:%02d" % [m / 60, m % 60]


## The hero's next fixed point, as the HUD shows it under the time: the
## train on a weekday morning, then when they can go to bed and how late
## they can stay out. Empty while they're away at work or in the morning
## routine.
static func hero_plan(day: int, minute: int) -> String:
	match hero_phase(day, minute):
		HeroPhase.MORNING, HeroPhase.AWAY:
			return ""
	if not is_weekend(day) and minute < TRAIN_OUT:
		return "Work: the %s train" % format(TRAIN_OUT)
	if minute < SLEEP_FROM:
		return "Day off. Home after %s" % format(SLEEP_FROM) if is_weekend(day) \
				else "Home after %s" % format(SLEEP_FROM)
	return "Home by %s" % format(LATEST)
