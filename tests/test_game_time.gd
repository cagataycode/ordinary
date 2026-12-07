extends "res://tests/test_case.gd"


func test_parse_reads_clock_times() -> void:
	check_eq(GameTime.parse("6:30"), 390, "6:30")
	check_eq(GameTime.parse("18:00"), 1080, "18:00")
	check_eq(GameTime.parse(" 07:05 "), 425, "07:05 with spaces")


func test_parse_puts_the_small_hours_after_midnight() -> void:
	check_eq(GameTime.parse("2:00"), 1560, "2:00 is the same game day's night")
	check_eq(GameTime.parse("0:00"), 1440, "0:00")
	check_eq(GameTime.parse("24:00"), 1440, "24:00 is midnight too")
	check_eq(GameTime.parse("3:00"), GameTime.LATEST, "3:00 is the latest")


func test_parse_refuses_what_isnt_a_time() -> void:
	for text in ["", "six", "6", "6:60", "25:00", "24:30", "-1:00", "6:30:00"]:
		check_eq(GameTime.parse(text), -1, "'%s'" % text)


func test_format_shows_the_clock_face() -> void:
	check_eq(GameTime.format(390), "6:30", "390")
	check_eq(GameTime.format(1085), "18:05", "1085")
	check_eq(GameTime.format(1530), "1:30", "1530, after midnight")
	check_eq(GameTime.hour(1530), 1, "the hour of 1530")


func test_day_zero_is_a_monday() -> void:
	check_eq(GameTime.weekday_name(0), "Monday", "day 0")
	check_eq(GameTime.weekday_name(5), "Saturday", "day 5")
	check_eq(GameTime.weekday_name(7), "Monday", "day 7")
	check(not GameTime.is_weekend(4), "Friday is a weekday")
	check(GameTime.is_weekend(5) and GameTime.is_weekend(6), "Saturday and Sunday are the weekend")


func test_the_hero_wakes_at_six_or_nine() -> void:
	check_eq(GameTime.wake_minute(0), 6 * 60, "Monday")
	check_eq(GameTime.wake_minute(5), 9 * 60, "Saturday")
	check_eq(GameTime.wake_minute(6), 9 * 60, "Sunday")


func test_free_time_skips_the_working_day() -> void:
	check(GameTime.is_free(0, GameTime.parse("7:00")), "a weekday before the train")
	check(not GameTime.is_free(0, GameTime.parse("8:20")), "the train has gone")
	check(not GameTime.is_free(0, GameTime.parse("12:00")), "work")
	check(GameTime.is_free(0, GameTime.parse("17:30")), "off the train")
	check(GameTime.is_free(0, GameTime.parse("2:59")), "late")
	check(GameTime.is_free(5, GameTime.parse("12:00")), "a Saturday")
	check(not GameTime.is_free(5, GameTime.parse("8:00")), "the lie-in")


func test_day_masks_pick_days() -> void:
	check(GameTime.on_day(GameTime.WEEKDAYS, 4), "Friday is in WEEKDAYS")
	check(not GameTime.on_day(GameTime.WEEKDAYS, 5), "Saturday isn't")
	check(GameTime.on_day(GameTime.WEEKEND, 13), "day 13 is a Sunday")


func test_the_heros_day_has_its_phases() -> void:
	var P := GameTime.HeroPhase
	check_eq(GameTime.hero_phase(0, GameTime.parse("6:10")), P.MORNING, "the routine")
	check_eq(GameTime.hero_phase(0, GameTime.parse("6:30")), P.FREE, "out of the door")
	check_eq(GameTime.hero_phase(0, GameTime.parse("8:20")), P.AWAY, "the train")
	check_eq(GameTime.hero_phase(0, GameTime.parse("17:30")), P.FREE, "back")
	check_eq(GameTime.hero_phase(5, GameTime.parse("12:00")), P.FREE, "Saturday")


func test_the_train_and_the_watch() -> void:
	check(not GameTime.train_due(0, GameTime.parse("8:19")), "not yet")
	check(GameTime.train_due(0, GameTime.parse("8:20")), "8:20")
	check(GameTime.train_due(0, GameTime.parse("9:05")), "a jump past it still catches it")
	check(not GameTime.train_due(0, GameTime.parse("17:30")), "back")
	check(not GameTime.train_due(6, GameTime.parse("8:20")), "no train on Sunday")
	check(GameTime.checks_watch(0, GameTime.parse("8:05")), "watch from eight")
	check(not GameTime.checks_watch(0, GameTime.parse("7:59")), "not before")
	check(not GameTime.checks_watch(5, GameTime.parse("8:05")), "not at weekends")
	check(not GameTime.can_sleep(GameTime.parse("12:00")), "no sleeping the day away")
	check(GameTime.can_sleep(GameTime.parse("1:00")), "late")


func test_hero_plan_names_the_next_fixed_point() -> void:
	check_eq(GameTime.hero_plan(0, 7 * 60), "Work: the 8:20 train", "Monday 7:00")
	check_eq(GameTime.hero_plan(0, 18 * 60 - 1), "Home after 18:00", "Monday 17:59")
	check_eq(GameTime.hero_plan(0, 18 * 60), "Home by 3:00", "Monday 18:00")
	check_eq(GameTime.hero_plan(0, GameTime.parse("1:30")), "Home by 3:00", "Monday night 1:30")
	check_eq(GameTime.hero_plan(5, 10 * 60), "Day off. Home after 18:00", "Saturday 10:00")


func test_hero_plan_is_empty_while_away_or_at_home() -> void:
	check_eq(GameTime.hero_plan(0, 6 * 60), "", "Monday 6:00, the morning routine")
	check_eq(GameTime.hero_plan(0, 12 * 60), "", "Monday noon, at work")
