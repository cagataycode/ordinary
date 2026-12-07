extends Node
## Every story in the game and where it stands, an autoload. Loads the story
## data from data/stories, and settles the day's outcomes each night when the
## Clock ends the day (docs/design.md#pacing).

const FOLDER := "res://data/stories"

var book := StoryBook.new()


func _ready() -> void:
	book = StoryBook.from_folder(FOLDER)
	watch(Clock)


## Settles the stories whenever this clock ends a day.
func watch(clock: Node) -> void:
	clock.day_ended.connect(func(day: int) -> void: book.settle(day + 1))
