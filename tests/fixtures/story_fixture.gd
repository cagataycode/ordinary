extends RefCounted
## A made-up required story that fits the template, for tests to break.
## Not content: the lines are placeholders.


static func make() -> StoryDef:
	var s := StoryDef.new()
	s.id = &"test_story"
	s.resident = "Test Resident"
	s.area = &"test_area"
	s.place = &"shop"
	s.lean = StoryDef.Lean.SPIRIT
	s.avoids = StoryDef.LifeTask.LOVE
	s.avoided_place = &"avoided"
	s.cue = StoryCue.new()
	s.cue.behavior = &"talking_alone"
	s.cue.caption = "A radio, through a door"
	s.routine = [
		RoutineEntry.make(&"shop", &"folding", TimeWindow.make("18:00", "3:00")),
		RoutineEntry.make(&"home", &"sleep", TimeWindow.make("6:00", "18:00")),
	]
	s.situations = [
		situation(0, SituationDef.WrongAnswer.PITY),
		situation(1, SituationDef.WrongAnswer.RESCUE),
		situation(2, SituationDef.WrongAnswer.ADVICE),
	]
	s.situations[0].is_space = true
	s.contribution = ContributionDef.new()
	s.contribution.title = "Done"
	s.contribution.place = &"shop"
	s.contribution.window = TimeWindow.make("18:00", "2:00")
	s.contribution.lines = ["resident: First.", "resident: Second."]
	s.contribution.prop = &"kettle"
	s.contribution.chord_part = &"whistling"
	s.contribution.outro_piece = &"shirt"
	return s


static func situation(step: int, wrong: SituationDef.WrongAnswer) -> SituationDef:
	var Kind := SituationOption.Kind
	var Out := SituationOption.Outcome
	var s := SituationDef.new()
	s.title = "Step %d" % (step + 1)
	s.place = &"shop"
	s.windows = [TimeWindow.make("18:00", "2:00")]
	s.length_minutes = 60
	s.wrong_answer = wrong
	s.opening = ["(A door won't shut.)", "resident: Warm."]
	s.cool_opening = ["resident: Cool."]
	s.strained_opening = ["resident: Strained."]
	var be_there := SituationOption.make(Kind.BE_THERE, Out.RESOLVES_WARM, "", ["resident: Thanks."])
	be_there.hero_act = &"sit"
	s.options = [
		be_there,
		SituationOption.make(Kind.APPROACH, Out.RESOLVES_WARM, "Approach.", ["resident: A memory."]),
		SituationOption.make(Kind.WRONG,
				Out.STRAINS if wrong == SituationDef.WrongAnswer.RESCUE else Out.RESOLVES_COOL,
				"Wrong.", ["resident: Hm."]),
		SituationOption.make(Kind.LEAVE, Out.STRAINS),
	]
	return s
