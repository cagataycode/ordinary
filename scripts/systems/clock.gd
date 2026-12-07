extends Node
## The in-game clock, an autoload (docs/design.md#days-and-time).
##
## One in-game hour takes two real minutes. The clock stops while people talk
## (hold and release), then jumps forward by the situation's set length
## (advance). Waiting fast-forwards it. Sleeping, or reaching 3:00, ends the
## day, and the next one starts when the hero wakes. Times are minutes of the
## game day (GameTime), so the small hours run on past 1440.
##
## Hooks: minute_passed for the light and shop hours, hour_struck for St
## Saggar's bell, jumped for the watch glance, and day_ended (the night's
## changes settle) followed by day_started.

## Each in-game minute while the clock runs, and once after a jump.
signal minute_passed(minute: int)
## On the hour. After a jump, once, for the last hour it passed.
signal hour_struck(hour: int)
## When a situation ends and the clock jumps forward.
signal jumped(from_minute: int, to_minute: int)
## The hero has gone to sleep: settle the night's changes.
signal day_ended(day: int)
## The hero wakes on a new day.
signal day_started(day: int)

const REAL_SECONDS_PER_HOUR := 120.0
## How many times faster the clock runs while the hero waits.
const WAIT_SPEED := 20.0

## Days since the game began. Day 0 is a Monday.
var day := 0
## Whole minutes of the game day.
var minute := GameTime.WEEKDAY_WAKE
## While true the clock fast-forwards: the hero is waiting.
var waiting := false

var _fraction := 0.0  # Part of a minute carried from one frame to the next.
var _holds := {}  # Why the clock is stopped, e.g. &"talk". Runs when empty.


func _process(delta: float) -> void:
	tick(delta)


## Moves the clock on by real time. Called every frame; tests call it directly.
func tick(real_seconds: float) -> void:
	if not is_running():
		return
	var speed := WAIT_SPEED if waiting else 1.0
	_fraction += real_seconds * 60.0 / REAL_SECONDS_PER_HOUR * speed
	var whole := floori(_fraction)
	_fraction -= whole
	for i in whole:
		minute += 1
		if minute % 60 == 0:
			hour_struck.emit(GameTime.hour(minute))
		minute_passed.emit(minute)
		if minute >= GameTime.LATEST:
			sleep()
			return


## Stops the clock for a reason, such as &"talk". It runs again once every
## reason has been released.
func hold(reason: StringName) -> void:
	_holds[reason] = true


func release(reason: StringName) -> void:
	_holds.erase(reason)


func is_running() -> bool:
	return _holds.is_empty()


## Jumps forward, as when a situation ends. Works while the clock is held.
## A jump past 3:00 stops there and ends the day.
func advance(minutes: int) -> void:
	if minutes <= 0:
		return
	var from := minute
	minute = mini(minute + minutes, GameTime.LATEST)
	_fraction = 0.0
	if floori(minute / 60.0) > floori(from / 60.0):
		hour_struck.emit(GameTime.hour(minute))
	minute_passed.emit(minute)
	jumped.emit(from, minute)
	if minute >= GameTime.LATEST:
		sleep()


## Ends the day. The next one starts at the hero's wake time: six on
## weekdays, nine at weekends.
func sleep() -> void:
	day_ended.emit(day)
	day += 1
	minute = GameTime.wake_minute(day)
	_fraction = 0.0
	waiting = false
	day_started.emit(day)


## Sets the time outright, for loading a save and for the debug overlay.
func set_time(new_day: int, new_minute: int) -> void:
	day = new_day
	minute = new_minute
	_fraction = 0.0
	minute_passed.emit(minute)


func weekday() -> int:
	return GameTime.weekday(day)


func is_weekend() -> bool:
	return GameTime.is_weekend(day)


## The time on the face of a clock in hours, 0 to 24, moving smoothly
## between minutes: for the sky and the light.
func hours() -> float:
	return (GameTime.on_clock(minute) + _fraction) / 60.0


func is_within(window: TimeWindow) -> bool:
	return window.contains(day, minute)


## "Monday 6:30", for the debug overlay.
func describe() -> String:
	return "%s %s" % [GameTime.weekday_name(day), GameTime.format(minute)]
