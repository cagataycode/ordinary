extends Node
## Every story in the game and where it stands, an autoload. Loads the story
## data from data/stories, and settles the day's outcomes each night when the
## Clock ends the day (docs/design.md#pacing).

const FOLDER := "res://data/stories"

var book := StoryBook.new()
## The hero's hidden traits, settled with the stories each night.
var traits := HeroTraits.new()
## Situations started so far: their parity swaps the two spoken options.
var situations_started := 0
## Timeless mode, the default for now: residents are always out at their
## story's place, situations are open at any hour, each outcome applies as
## soon as the situation ends (so a whole arc plays in one sitting), and the
## hero's routine (the waking card, the 8:20 train) stands aside. The clock
## still runs. Off (the hours and the train enforced) with `-- --timed` on
## the command line, or from the F1 overlay.
var timeless := true


func _ready() -> void:
	book = StoryBook.from_folder(FOLDER)
	watch(Clock)
	if "--timed" in OS.get_cmdline_user_args():
		timeless = false


## In timeless mode, applies a story's outcome as soon as its situation ends,
## and shows it: the color map, the dressing and the resident.
func settle_now(s: StoryState) -> void:
	s.settle_now(Clock.day)
	traits.settle()
	var spread := get_tree().get_first_node_in_group(&"color_spread") as ColorSpread
	if spread:
		spread.repaint()


## Settles the stories whenever this clock ends a day.
func watch(clock: Node) -> void:
	clock.day_ended.connect(func(day: int) -> void:
		book.settle(day + 1)
		traits.settle())
