extends "res://tests/test_case.gd"

const Fixture := preload("res://tests/fixtures/story_fixture.gd")
const ClockScript := preload("res://scripts/systems/clock.gd")
const StoriesScript := preload("res://scripts/systems/stories.gd")

const Kind := SituationOption.Kind
const Out := SituationOption.Outcome
const State := StoryState.State
const Tone := SituationDef.Tone

var story: StoryState


func _init() -> void:
	story = StoryState.new(Fixture.make())


## Plays today's situation with an option, then sleeps on it.
func play(day: int, kind: Kind) -> void:
	story.choose(day, kind)
	story.settle(day + 1)


func test_a_story_starts_withdrawn() -> void:
	check_eq(story.state, State.WITHDRAWN, "state")
	check_eq(story.warmth(), 0, "warmth")
	check_eq(story.situation().title, "Step 1", "the first situation")
	check_eq(story.tone(), Tone.WARM, "tone")
	check(story.offers_approach(), "the approach is open")


func test_a_step_shows_the_next_day() -> void:
	check_eq(story.choose(0, Kind.BE_THERE), Out.RESOLVES_WARM, "the outcome")
	check_eq(story.state, State.WITHDRAWN, "nothing changes before the night")
	check_eq(story.warmth(), 0, "nor the warmth")
	story.settle(1)
	check_eq(story.state, State.TRUSTING, "the next morning")
	check_eq(story.warmth(), 1, "warmth")
	check_eq(story.situation().title, "Step 2", "the next situation")


func test_a_situation_plays_once_a_day() -> void:
	var evening := GameTime.parse("19:00")
	check(story.is_open_at(0, evening), "open on the first evening")
	story.choose(0, Kind.LEAVE)
	check(not story.can_play(0), "not again today")
	check(not story.is_open_at(0, evening), "closed for the rest of the evening")
	check_eq(story.choose(0, Kind.BE_THERE), Out.WAITS, "a second choice is refused")
	story.settle(1)
	check_eq(story.strain, 1, "only the first choice counted")
	check(story.is_open_at(1, evening), "back the next evening")


func test_settling_now_plays_the_whole_arc_in_one_day() -> void:
	for step in 3:
		check(story.can_play(0), "step %d can play on day 0" % (step + 1))
		story.choose(0, Kind.BE_THERE)
		story.settle_now(0)
		check_eq(story.patch, story.patch_target(), "color at full size after step %d" % (step + 1))
	check_eq(story.state, State.CONTRIBUTING, "contributing the same day")
	check_eq(story.contributing_since, 0, "since day 0")
	check(story.is_done(), "done")


func test_settling_now_applies_strain_at_once() -> void:
	story.choose(0, Kind.LEAVE)
	story.settle_now(0)
	check_eq(story.strain, 1, "strain")
	check_eq(story.tone(), Tone.STRAINED, "the next try opens strained")
	check(story.can_play(0), "and can play again today")


func test_a_story_moves_one_state_a_day_at_most() -> void:
	story.choose(0, Kind.BE_THERE)
	story.choose(0, Kind.BE_THERE)
	story.settle(1)
	check_eq(story.state, State.TRUSTING, "one step")


func test_the_window_still_applies() -> void:
	check(not story.is_open_at(0, GameTime.parse("12:00")), "outside its window")


func test_leaving_gains_strain() -> void:
	play(0, Kind.LEAVE)
	check_eq(story.state, State.WITHDRAWN, "no step")
	check_eq(story.strain, 1, "strain")
	check_eq(story.warmth(), -1, "warmth below zero")
	check_eq(story.tone(), Tone.STRAINED, "the strained opening")
	check(not story.offers_approach(), "strain closes the approach")


func test_strain_stops_at_two() -> void:
	for day in 3:
		play(day, Kind.LEAVE)
	check_eq(story.strain, 2, "strain")
	check_eq(story.warmth(), -2, "warmth")


func test_the_rescue_strains_and_stays_open() -> void:
	play(0, Kind.BE_THERE)
	play(1, Kind.WRONG)
	check_eq(story.state, State.TRUSTING, "still facing it")
	check_eq(story.strain, 1, "strain")


func test_resolving_clears_strain() -> void:
	play(0, Kind.LEAVE)
	play(1, Kind.LEAVE)
	play(2, Kind.BE_THERE)
	check_eq(story.state, State.TRUSTING, "a step")
	check_eq(story.strain, 0, "no strain")
	check_eq(story.tone(), Tone.WARM, "warm again")


func test_a_cool_answer_opens_the_next_one_cool() -> void:
	play(0, Kind.WRONG)
	check_eq(story.state, State.TRUSTING, "pity still resolves")
	check_eq(story.tone(), Tone.COOL, "cool")
	check(story.offers_approach(), "cool doesn't close the approach")
	play(1, Kind.APPROACH)
	check_eq(story.tone(), Tone.WARM, "warm after the approach")


func test_leaving_can_resolve_a_space_situation() -> void:
	story.story.situations[0].option(Kind.LEAVE).outcome = Out.RESOLVES_WARM
	play(0, Kind.LEAVE)
	check_eq(story.state, State.TRUSTING, "leaving was the answer")
	check_eq(story.strain, 0, "no strain")


func test_contributing_is_permanent() -> void:
	play(0, Kind.BE_THERE)
	play(1, Kind.APPROACH)
	play(2, Kind.BE_THERE)
	check_eq(story.state, State.CONTRIBUTING, "contributing")
	check_eq(story.contributing_since, 3, "from the next morning")
	check_eq(story.warmth(), 3, "warmth")
	check(story.is_done() and story.situation() == null, "no situations left")
	check(not story.can_play(3), "nothing to play")
	check_eq(story.choose(3, Kind.LEAVE), Out.WAITS, "choices are refused")
	story.settle(4)
	check_eq(story.state, State.CONTRIBUTING, "still contributing")
	check_eq(story.warmth(), 3, "no strain")


func test_a_quiet_night_changes_nothing() -> void:
	play(0, Kind.LEAVE)
	story.settle(2)
	check_eq(story.strain, 1, "strain stays until it's resolved")


func test_an_optional_story_can_wait() -> void:
	var optional := Fixture.make()
	optional.required = false
	optional.situations.resize(1)
	optional.situations[0].option(Kind.LEAVE).outcome = Out.WAITS
	story = StoryState.new(optional)
	play(0, Kind.LEAVE)
	check_eq(story.strain, 0, "waiting costs nothing")
	check(story.can_play(1), "it waits for another night")
	play(1, Kind.BE_THERE)
	check(story.is_done(), "one situation and it's done")


func test_area_warmth_counts_required_stories() -> void:
	var book := StoryBook.new()
	var a := book.add(_story(&"a", &"shops", true))
	var b := book.add(_story(&"b", &"shops", true))
	var c := book.add(_story(&"c", &"shops", false))
	book.add(_story(&"d", &"square", true))
	a.state = State.CONTRIBUTING
	b.strain = 1
	c.state = State.TRUSTING
	check_near(book.area_warmth(&"shops"), (3.0 - 1.0) / 6.0, "(3 - 1) / (3 × 2)")
	check_near(book.area_warmth(&"square"), 0.0, "an area at the start")
	check_near(book.area_warmth(&"nowhere"), 0.0, "an area without stories")
	check_eq(book.areas(), [&"shops", &"square"] as Array[StringName], "areas")


func test_area_warmth_runs_from_minus_two_thirds_to_one() -> void:
	var book := StoryBook.new()
	for id in [&"a", &"b", &"c", &"d"]:
		book.add(_story(id, &"shops", true)).strain = 2
	check_near(book.area_warmth(&"shops"), -2.0 / 3.0, "everyone strained")
	for s in book.all():
		s.strain = 0
		s.state = State.CONTRIBUTING
	check_near(book.area_warmth(&"shops"), 1.0, "everyone contributing")


func test_the_night_settles_every_story() -> void:
	var clock: Node = autofree(ClockScript.new())
	var stories: Node = autofree(StoriesScript.new())
	stories.watch(clock)
	var a: StoryState = stories.book.add(_story(&"a", &"shops", true))
	var b: StoryState = stories.book.add(_story(&"b", &"shops", true))
	a.choose(clock.day, Kind.BE_THERE)
	b.choose(clock.day, Kind.LEAVE)
	check_near(stories.book.area_warmth(&"shops"), 0.0, "before the night")
	clock.sleep()
	check_eq(a.state, State.TRUSTING, "a stepped")
	check_eq(b.strain, 1, "b strained")
	check_near(stories.book.area_warmth(&"shops"), 0.0, "(1 - 1) / 6 the next morning")


func _story(id: StringName, area: StringName, required: bool) -> StoryDef:
	var s := Fixture.make()
	s.id = id
	s.area = area
	s.required = required
	return s


func test_a_book_loads_a_folder_of_stories() -> void:
	var folder := "user://test_stories"
	DirAccess.make_dir_recursive_absolute(folder)
	ResourceSaver.save(_story(&"a", &"shops", true), folder.path_join("a.tres"))
	ResourceSaver.save(_story(&"b", &"square", true), folder.path_join("b.tres"))
	var book := StoryBook.from_folder(folder)
	for file in ["a.tres", "b.tres"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	check_eq(book.all().size(), 2, "two stories")
	check(book.state_of(&"b") != null and book.state_of(&"b").story.area == &"square", "found by id")
	check_eq(StoryBook.from_folder("user://no_such_folder").all().size(), 0, "no folder, no stories")


func test_color_creeps_out_over_three_nights() -> void:
	check_eq(story.patch, 0.0, "no color while withdrawn")
	play(0, Kind.BE_THERE)
	check_near(story.patch, 2.0, "the morning after the step, a third of 6 m")
	story.settle(2)
	story.settle(3)
	check_near(story.patch, 6.0, "three nights later, a Trusting patch")
	story.settle(4)
	check_near(story.patch, 6.0, "and no further")


func test_a_patch_never_shrinks() -> void:
	play(0, Kind.BE_THERE)
	story.settle(2)
	story.settle(3)
	for day in range(3, 6):
		play(day, Kind.LEAVE)
	check_eq(story.strain, 2, "strained")
	check_near(story.patch, 6.0, "the place keeps its color")


func test_a_step_mid_creep_heads_further() -> void:
	play(0, Kind.BE_THERE)  # 2 m, headed for 6
	play(1, Kind.APPROACH)  # a new step: from 2 m, headed for 20
	check_near(story.patch, 2.0 + 18.0 / 3.0, "a third of the new gap")
	check_eq(story.patches(), [{source = &"shop", radius = story.patch}] as Array[Dictionary], "one patch")


func test_a_contribution_elsewhere_starts_a_second_patch() -> void:
	story.story.contribution.place = &"square"
	play(0, Kind.BE_THERE)
	play(1, Kind.BE_THERE)
	check_eq(story.contribution_patch, 0.0, "not before Contributing")
	play(2, Kind.BE_THERE)
	check_near(story.contribution_patch, StoryState.CONTRIBUTION_PATCH / 3.0, "the first night")
	check_eq(story.patches().size(), 2, "two patches")
	check_eq(story.patches()[1].source, &"square", "where it landed")


func test_an_optional_story_colors_only_its_spot() -> void:
	var optional := Fixture.make()
	optional.required = false
	story = StoryState.new(optional)
	play(0, Kind.BE_THERE)
	play(1, Kind.BE_THERE)
	for day in range(2, 6):
		story.settle(day + 1)
	check_near(story.patch, StoryState.PATCH_SIZES[State.TRUSTING], "no further than Trusting")


func test_the_book_gathers_every_patch() -> void:
	var book := StoryBook.new()
	var a := book.add(_story(&"a", &"shops", true))
	book.add(_story(&"b", &"shops", true))
	a.choose(0, Kind.BE_THERE)
	book.settle(1)
	check_eq(book.patches().size(), 1, "only the story that stepped")
