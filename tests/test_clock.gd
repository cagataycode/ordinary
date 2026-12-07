extends "res://tests/test_case.gd"

const ClockScript := preload("res://scripts/systems/clock.gd")

var clock: Node
var hours: Array[int] = []
var jumps: Array[Vector2i] = []
var days: Array[String] = []


func _init() -> void:
	clock = autofree(ClockScript.new())
	clock.hour_struck.connect(func(h: int) -> void: hours.append(h))
	clock.jumped.connect(func(a: int, b: int) -> void: jumps.append(Vector2i(a, b)))
	clock.day_ended.connect(func(d: int) -> void: days.append("ended %d" % d))
	clock.day_started.connect(func(d: int) -> void: days.append("started %d" % d))


func test_the_game_starts_on_monday_at_six() -> void:
	check_eq(clock.describe(), "Monday 6:00", "the start")
	check(clock.is_running(), "it runs")


func test_an_hour_takes_two_real_minutes() -> void:
	clock.tick(2.0)
	check_eq(clock.minute, 6 * 60 + 1, "two real seconds")
	clock.tick(118.0)
	check_eq(clock.minute, 7 * 60, "two real minutes")
	check_eq(hours, [7] as Array[int], "the bell")


func test_small_frames_add_up() -> void:
	for i in 3:
		clock.tick(0.5)
	check_eq(clock.minute, 6 * 60, "a second and a half")
	clock.tick(0.5)
	check_eq(clock.minute, 6 * 60 + 1, "two seconds")


func test_talk_stops_the_clock() -> void:
	clock.hold(&"talk")
	clock.hold(&"menu")
	clock.tick(60.0)
	check_eq(clock.minute, 6 * 60, "held")
	clock.release(&"talk")
	clock.tick(60.0)
	check_eq(clock.minute, 6 * 60, "still held for the menu")
	clock.release(&"menu")
	clock.tick(60.0)
	check_eq(clock.minute, 6 * 60 + 30, "running again")


func test_waiting_fast_forwards() -> void:
	clock.waiting = true
	clock.tick(6.0)
	check_eq(clock.minute, 7 * 60, "six real seconds of waiting")


func test_a_situation_jumps_the_clock() -> void:
	clock.set_time(0, GameTime.parse("18:30"))
	clock.hold(&"talk")
	clock.advance(60)
	check_eq(clock.minute, GameTime.parse("19:30"), "after an hour's wash")
	check_eq(jumps, [Vector2i(1110, 1170)] as Array[Vector2i], "the watch glance")
	check_eq(hours, [19] as Array[int], "the bell rings once")


func test_a_long_jump_rings_once() -> void:
	clock.set_time(0, GameTime.TRAIN_OUT)
	clock.advance(GameTime.TRAIN_BACK - GameTime.TRAIN_OUT)
	check_eq(hours, [17] as Array[int], "one bell after work")


func test_sleeping_starts_the_next_day() -> void:
	clock.set_time(0, GameTime.parse("23:00"))
	clock.waiting = true
	clock.sleep()
	check_eq(clock.describe(), "Tuesday 6:00", "the next morning")
	check(not clock.waiting, "no longer waiting")
	check_eq(days, ["ended 0", "started 1"] as Array[String], "the night settles first")


func test_the_weekend_starts_at_nine() -> void:
	clock.set_time(4, GameTime.parse("22:00"))
	clock.sleep()
	check_eq(clock.describe(), "Saturday 9:00", "the lie-in")
	clock.set_time(6, GameTime.parse("22:00"))
	clock.sleep()
	check_eq(clock.describe(), "Monday 6:00", "Sunday night")
	check_eq(clock.day, 7, "a week has passed")


func test_three_in_the_morning_sends_the_hero_home() -> void:
	clock.set_time(4, GameTime.LATEST - 1)
	clock.tick(2.0)
	check_eq(clock.describe(), "Saturday 9:00", "Friday night ends at three")
	check_eq(days, ["ended 4", "started 5"] as Array[String], "the day ends once")


func test_a_jump_past_three_stops_there() -> void:
	clock.set_time(0, GameTime.parse("2:30"))
	clock.advance(45)
	check_eq(jumps, [Vector2i(1590, GameTime.LATEST)] as Array[Vector2i], "the jump stops at three")
	check_eq(clock.describe(), "Tuesday 6:00", "and the day ends")


func test_hours_read_the_clock_face() -> void:
	clock.set_time(0, GameTime.parse("1:30"))
	check_eq(clock.hours(), 1.5, "half past one")
