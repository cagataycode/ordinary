class_name Conversation
extends RefCounted
## One situation as it plays (docs/plan.md#dialogue-tool): which opening, which
## voice, which options in which order, and what choosing one records. Plain
## logic; the world and the screen drive it (SituationSpot, TalkUI).
##
## Lines are written as in SituationOption: "speaker: what they say", or a
## stage direction in brackets.

var state: StoryState
var traits: HeroTraits
var day: int
var situation: SituationDef
## Which spoken option comes first. Swapped from one situation to the next,
## so position never gives the answer away.
var swap := false
## The option chosen, or null while the conversation runs.
var chosen: SituationOption


func _init(story_state: StoryState, hero_traits: HeroTraits, today: int, swapped := false) -> void:
	state = story_state
	traits = hero_traits
	day = today
	swap = swapped
	situation = state.situation()


func can_start() -> bool:
	return situation != null and state.can_play(day)


func opening() -> PackedStringArray:
	return situation.opening_for(state.tone())


## The trait voice the hero hears before the choice, as {lean, text}, or an
## empty dictionary: the strongest trait the hero has used that has a line here.
func voice() -> Dictionary:
	for lean in traits.voices():
		var text := situation.voice(lean)
		if not text.is_empty():
			return {lean = lean, text = text}
	return {}


func step() -> int:
	return state.state


## The options beside the hero, top to bottom: the two spoken ones (the
## approach only when open) and "…" always last. Leaving isn't shown.
func options() -> Array[SituationOption]:
	var spoken: Array[SituationOption] = []
	var approach := situation.option(SituationOption.Kind.APPROACH)
	if approach and state.offers_approach() and traits.approach_open(step(), state.story.lean):
		spoken.append(approach)
	var wrong := situation.option(SituationOption.Kind.WRONG)
	if wrong:
		spoken.append(wrong)
	if swap:
		spoken.reverse()
	var be_there := situation.option(SituationOption.Kind.BE_THERE)
	if be_there:
		spoken.append(be_there)
	return spoken


## The hero picks an option (LEAVE when they walk away). Records it for the
## night and returns what the resident says and does next.
func choose(option: SituationOption) -> PackedStringArray:
	chosen = option
	state.choose(day, option.kind)
	state.memory = situation.title
	for line in option.lines:
		var spoken := parse_line(line)
		if not spoken.direction and spoken.speaker != &"hero":
			state.memory = "“" + spoken.text + "”"
			break
	if option.kind == SituationOption.Kind.APPROACH:
		traits.record(state.story.lean)
	return option.lines


func leave() -> PackedStringArray:
	return choose(situation.option(SituationOption.Kind.LEAVE))


## "winston: Number four." -> {speaker = &"winston", text = "Number four."};
## "(He thumps it.)" -> {speaker = &"", text = "He thumps it.", direction = true}.
static func parse_line(line: String) -> Dictionary:
	var t := line.strip_edges()
	if t.begins_with("(") and t.ends_with(")"):
		return {speaker = &"", text = t.substr(1, t.length() - 2), direction = true}
	var colon := t.find(": ")
	if colon > 0 and not t.left(colon).contains(" "):
		return {speaker = StringName(t.left(colon)), text = t.substr(colon + 2), direction = false}
	return {speaker = &"", text = t, direction = false}


## Splits a line into bubbles of at most `rows` lines of `width` characters,
## breaking between words (docs/design.md#dialogue: three lines of about 28).
static func pages(text: String, width := 28, rows := 3) -> PackedStringArray:
	var lines := PackedStringArray()
	var current := ""
	for word in text.split(" ", false):
		if current.is_empty():
			current = word
		elif current.length() + 1 + word.length() <= width:
			current += " " + word
		else:
			lines.append(current)
			current = word
	if not current.is_empty():
		lines.append(current)
	var result := PackedStringArray()
	for i in range(0, lines.size(), rows):
		result.append("\n".join(lines.slice(i, i + rows)))
	return result
