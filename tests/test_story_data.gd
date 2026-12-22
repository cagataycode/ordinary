extends "res://tests/test_case.gd"

const Fixture := preload("res://tests/fixtures/story_fixture.gd")
const STORIES := "res://data/stories"


func test_a_window_runs_past_midnight() -> void:
	var w := TimeWindow.make("18:00", "2:00")
	check(w.is_valid(), "valid")
	check(w.contains(5, GameTime.parse("1:30")), "Saturday night at half one")
	check(not w.contains(5, GameTime.parse("17:59")), "before it opens")
	check(not w.contains(5, GameTime.parse("2:00")), "the end isn't included")


func test_a_window_keeps_to_its_days() -> void:
	var w := TimeWindow.make("18:30", "19:30", 0b0010101)
	check(w.contains(2, GameTime.parse("19:00")), "Wednesday")
	check(not w.contains(1, GameTime.parse("19:00")), "Tuesday")
	check_eq(w.describe(), "Mon, Wed, Fri 18:30–19:30", "describe")


func test_bad_windows_are_invalid() -> void:
	check(not TimeWindow.make("x", "2:00").is_valid(), "unreadable start")
	check(not TimeWindow.make("19:00", "18:00").is_valid(), "ends before it starts")
	check(not TimeWindow.make("18:00", "19:00", 0).is_valid(), "no days")


func test_a_window_inside_working_hours_misses_free_time() -> void:
	check(not TimeWindow.make("10:00", "16:00", GameTime.WEEKDAYS).meets_free_time(), "weekday daytime")
	check(TimeWindow.make("10:00", "16:00").meets_free_time(), "the same on any day")
	check(TimeWindow.make("6:30", "6:55", GameTime.WEEKDAYS).meets_free_time(), "before the train")


func test_the_fixture_fits_the_template() -> void:
	check_eq(Fixture.make().problems(), PackedStringArray(), "problems")


func test_the_template_wants_three_situations_and_a_space_one() -> void:
	var s := Fixture.make()
	s.situations[0].is_space = false
	s.situations.remove_at(2)
	check_eq(s.problems(), PackedStringArray(["2 situations, wants 3", "no space situation"]), "problems")


func test_options_must_have_their_outcomes() -> void:
	var s := Fixture.make()
	var face_it := s.situations[1]
	face_it.option(SituationOption.Kind.APPROACH).outcome = SituationOption.Outcome.RESOLVES_COOL
	face_it.option(SituationOption.Kind.WRONG).outcome = SituationOption.Outcome.RESOLVES_COOL
	face_it.option(SituationOption.Kind.LEAVE).outcome = SituationOption.Outcome.RESOLVES_WARM
	check_eq(s.problems(), PackedStringArray([
		"situation 2: APPROACH RESOLVES_COOL, wants RESOLVES_WARM",
		"situation 2: WRONG RESOLVES_COOL, wants STRAINS",
		"situation 2: LEAVE RESOLVES_WARM, wants STRAINS",
	]), "problems")


func test_leaving_can_resolve_a_space_situation() -> void:
	var s := Fixture.make()
	s.situations[0].option(SituationOption.Kind.LEAVE).outcome = SituationOption.Outcome.RESOLVES_WARM
	check_eq(s.problems(), PackedStringArray(), "problems")


func test_each_step_has_its_wrong_answer() -> void:
	var s := Fixture.make()
	s.situations[2].wrong_answer = SituationDef.WrongAnswer.PITY
	check_eq(s.problems(), PackedStringArray(["situation 3: PITY doesn't fit step 3"]), "problems")


func test_a_situation_needs_one_of_each_option() -> void:
	var s := Fixture.make()
	s.situations[0].options.remove_at(1)
	s.situations[0].strained_opening = PackedStringArray()
	check_eq(s.problems(), PackedStringArray([
		"situation 1: no strained opening",
		"situation 1: 0 APPROACH options, wants 1",
	]), "problems")


func test_a_situation_must_meet_the_heros_free_time() -> void:
	var s := Fixture.make()
	s.situations[1].windows = [TimeWindow.make("10:00", "16:00", GameTime.WEEKDAYS)]
	check_eq(s.problems(), PackedStringArray(["situation 2: never open in the hero's free time"]), "problems")


func test_a_contribution_leaves_three_things() -> void:
	var s := Fixture.make()
	s.contribution.chord_part = &""
	check_eq(s.problems(), PackedStringArray(
			["contribution: it must leave a prop, a chord part and an outro piece"]), "problems")


func test_optional_stories_skip_the_template() -> void:
	var s := Fixture.make()
	s.required = false
	s.situations.resize(1)
	s.contribution = null
	check_eq(s.problems(), PackedStringArray(), "problems")


func test_openings_and_line_counts() -> void:
	var sit := Fixture.situation(0, SituationDef.WrongAnswer.PITY)
	check_eq(sit.resident_line_count(), 6, "lines, without stage directions")
	check_eq(sit.opening_for(SituationDef.Tone.COOL), PackedStringArray(["resident: Cool."]), "cool")
	sit.cool_opening = PackedStringArray()
	check_eq(sit.opening_for(SituationDef.Tone.COOL), sit.opening, "no cool opening: the warm one")
	check_eq(sit.opening_for(SituationDef.Tone.STRAINED), PackedStringArray(["resident: Strained."]), "strained")


func test_voices_are_optional_and_short() -> void:
	var s := Fixture.make()
	var sit := s.situations[0]
	check_eq(sit.voice(StoryDef.Lean.SPIRIT), "", "quiet by default")
	sit.voice_spirit = "Stay a minute."
	check_eq(sit.voice(StoryDef.Lean.SPIRIT), "Stay a minute.", "spirit")
	check_eq(sit.voice(StoryDef.Lean.REASON), "", "reason stays quiet")
	check_eq(sit.resident_line_count(), 6, "voices aren't resident lines")
	check_eq(s.problems(), PackedStringArray(), "fits")
	sit.voice_reason = "x".repeat(SituationDef.VOICE_MAX_CHARS + 1)
	check_eq(s.problems(), PackedStringArray(
			["situation 1: REASON voice is 85 characters, wants 84 at most"]), "too long")


func test_the_routine_says_where_they_are() -> void:
	var s := Fixture.make()
	check_eq(s.where_at(5, GameTime.parse("1:00")).place, &"shop", "Saturday night")
	check_eq(s.where_at(5, GameTime.parse("12:00")).place, &"home", "Saturday noon")


func test_a_story_survives_saving_and_loading() -> void:
	var path := "user://test_story.tres"
	check_eq(ResourceSaver.save(Fixture.make(), path), OK, "save")
	var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as StoryDef
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(loaded != null, "loads as a StoryDef")
	if loaded:
		check_eq(loaded.problems(), PackedStringArray(), "still fits the template")
		check_eq(loaded.situations[1].windows[0].end, "2:00", "a nested window")
		check_eq(loaded.situations[2].option(SituationOption.Kind.WRONG).label, "Wrong.", "an option")


func test_story_files_fit_the_template() -> void:
	var dir := DirAccess.open(STORIES)
	if not dir:
		return  # No story data yet.
	for file in dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var story := load(STORIES.path_join(file)) as StoryDef
		check(story != null, "%s is a StoryDef" % file)
		if story:
			for p in story.problems():
				failures.append("%s: %s" % [file, p])


func test_kilnside_can_end_without_everyone() -> void:
	var book := StoryBook.from_folder(STORIES)
	check_eq(book.areas().size(), 4, "district count")
	check_eq(book.all().size(), 20, "cast")
	for area in book.areas():
		var count := 0
		var optional := 0
		for s in book.all():
			if s.story.area != area:
				continue
			if not s.story.required:
				optional += 1
				check_eq(s.story.situations.size(), 1, "optional encounter")
				continue
			check(not book.ready_for_festival(), "a cold area holds the ending")
			for day in range([3, 3, 1, 0][count]):
				s.choose(day, SituationOption.Kind.BE_THERE)
				s.settle(day + 1)
			count += 1
		check_eq(count, 4, "four required")
		check_eq(optional, 1, "one optional")
		check_near(book.area_warmth(area), 7.0 / 12, "one point short")
		for s in book.all():
			if s.story.area == area and s.state == StoryState.State.TRUSTING:
				s.choose(2, SituationOption.Kind.BE_THERE)
				check(not book.ready_for_festival(), "wait for the night")
				s.settle(3)
	check(book.ready_for_festival(), "eight in each")
