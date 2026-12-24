extends "res://tests/test_case.gd"

const Fixture := preload("res://tests/fixtures/story_fixture.gd")
const Kind := SituationOption.Kind
const SPIRIT := StoryDef.Lean.SPIRIT
const REASON := StoryDef.Lean.REASON


func _kinds(options: Array[SituationOption]) -> Array:
	return options.map(func(o: SituationOption) -> int: return o.kind)


func test_a_first_meeting_offers_the_approach_and_ends_with_silence() -> void:
	var c := Conversation.new(StoryState.new(Fixture.make()), HeroTraits.new(), 0)
	check(c.can_start(), "can start")
	check_eq(_kinds(c.options()), [Kind.APPROACH, Kind.WRONG, Kind.BE_THERE], "options")
	check_eq(c.options()[2].shown_label(), "…", "silence is last")


func test_the_spoken_options_swap_but_silence_stays_last() -> void:
	var c := Conversation.new(StoryState.new(Fixture.make()), HeroTraits.new(), 0, true)
	check_eq(_kinds(c.options()), [Kind.WRONG, Kind.APPROACH, Kind.BE_THERE], "swapped")


func test_strain_closes_the_approach() -> void:
	var s := StoryState.new(Fixture.make())
	s.strain = 1
	var c := Conversation.new(s, HeroTraits.new(), 0)
	check_eq(_kinds(c.options()), [Kind.WRONG, Kind.BE_THERE], "options")
	check_eq(c.opening(), PackedStringArray(["resident: Strained."]), "strained opening")


func test_deeper_steps_need_uses_of_the_trait() -> void:
	var s := StoryState.new(Fixture.make())
	s.state = StoryState.State.TRUSTING
	var traits := HeroTraits.new()
	check_eq(_kinds(Conversation.new(s, traits, 0).options()), [Kind.WRONG, Kind.BE_THERE], "no uses yet")
	traits.record(SPIRIT)
	check_eq(_kinds(Conversation.new(s, traits, 0).options()), [Kind.WRONG, Kind.BE_THERE],
			"a use counts only after the night")
	traits.settle()
	check_eq(_kinds(Conversation.new(s, traits, 0).options()), [Kind.APPROACH, Kind.WRONG, Kind.BE_THERE],
			"one use opens step 2")
	traits.record(REASON)
	traits.settle()
	s.state = StoryState.State.ACCEPTING
	check_eq(_kinds(Conversation.new(s, traits, 0).options()), [Kind.WRONG, Kind.BE_THERE],
			"step 3 needs two uses of its own trait")


func test_choosing_the_approach_records_the_trait() -> void:
	var s := StoryState.new(Fixture.make())
	var traits := HeroTraits.new()
	var c := Conversation.new(s, traits, 0)
	var lines := c.choose(c.situation.option(Kind.APPROACH))
	check_eq(lines, PackedStringArray(["resident: A memory."]), "the reply")
	check(not s.can_play(0), "played today")
	traits.settle()
	check_eq(traits.uses(SPIRIT), 1, "one use")
	s.settle(1)
	check_eq(s.state, StoryState.State.TRUSTING, "the story stepped on")


func test_silence_and_wrong_answers_dont_grow_traits() -> void:
	var traits := HeroTraits.new()
	var c := Conversation.new(StoryState.new(Fixture.make()), traits, 0)
	c.choose(c.situation.option(Kind.BE_THERE))
	traits.settle()
	check_eq(traits.voices(), [], "no voices")


func test_walking_away_is_leaving() -> void:
	var s := StoryState.new(Fixture.make())
	var c := Conversation.new(s, HeroTraits.new(), 0)
	c.leave()
	check_eq(c.chosen.kind, Kind.LEAVE, "leave")
	s.settle(1)
	check_eq(s.strain, 1, "strain")


func test_the_strongest_used_trait_speaks() -> void:
	var s := StoryState.new(Fixture.make())
	s.story.situations[0].voice_reason = "Reason."
	s.story.situations[0].voice_spirit = "Spirit."
	var traits := HeroTraits.new()
	check_eq(Conversation.new(s, traits, 0).voice(), {}, "a new hero's head is quiet")
	traits.record(REASON)
	traits.settle()
	check_eq(Conversation.new(s, traits, 0).voice(), {lean = REASON, text = "Reason."}, "reason")
	traits.record(SPIRIT)
	traits.record(SPIRIT)
	traits.settle()
	check_eq(Conversation.new(s, traits, 0).voice(), {lean = SPIRIT, text = "Spirit."}, "spirit is stronger")
	s.story.situations[0].voice_spirit = ""
	check_eq(Conversation.new(s, traits, 0).voice(), {lean = REASON, text = "Reason."},
			"a quiet trait passes to the next")


func test_lines_parse_into_speaker_and_text() -> void:
	check_eq(Conversation.parse_line("winston: Number four."),
			{speaker = &"winston", text = "Number four.", direction = false}, "speech")
	check_eq(Conversation.parse_line("(He thumps it.)"),
			{speaker = &"", text = "He thumps it.", direction = true}, "direction")
	check_eq(Conversation.parse_line("Visiting: till eight"),
			{speaker = &"Visiting", text = "till eight", direction = false},
			"a word and a colon is a speaker")


func test_long_lines_become_more_bubbles() -> void:
	var text := "My mother took in washing. I'd sit on her counter pairing socks, and she'd say, what would I do without you."
	var p := Conversation.pages(text)
	check_eq(p.size(), 2, "two bubbles")
	for page in p:
		var rows := page.split("\n")
		check(rows.size() <= 3, "three rows at most: %s" % page)
		for row in rows:
			check(row.length() <= 28, "28 characters at most: %s" % row)
	check_eq(" ".join(" ".join(p).split("\n")), text, "nothing lost")
	check_eq(Conversation.pages("Evening."), PackedStringArray(["Evening."]), "short")


func test_unsettled_traits_and_story_survive_a_checkpoint() -> void:
	var traits := HeroTraits.new()
	var story := StoryState.new(Fixture.make())
	var first := Conversation.new(story,traits,0)
	first.choose(first.situation.option(Kind.APPROACH))
	var copy := StoryState.new(story.story)
	var restored := HeroTraits.new()
	copy.restore(story.snapshot())
	restored.restore(traits.snapshot())
	check(not copy.can_play(0), "can't replay the encounter")
	check_eq(restored.uses(story.story.lean),0,"the day hasn't ended")
	copy.settle(1)
	restored.settle()
	check_eq(copy.state, StoryState.State.TRUSTING, "move on overnight")
	check_eq(restored.uses(story.story.lean),1,"trait applied once")
