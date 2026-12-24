extends RefCounted
## What the shops sell, what each thing is for, and who would like it
## (docs/design.md#the-bag-and-money). Prices are in pence.

## `verb` is what the hero can do with it themselves; empty means it's for
## someone else. `line` is what they think as they do it.
const ITEMS := {
	&"tea": {name = "Tea bags", price = 180, about = "Eighty. The strong ones."},
	&"milk": {name = "Milk", price = 110, about = "A pint. Cats notice.", verb = "Drink", line = "Cold. Like being eight."},
	&"biscuits": {name = "Biscuits", price = 125, about = "Better with someone.", verb = "Eat", line = "One. Two. All right, three."},
	&"soup": {name = "Tin of soup", price = 110, about = "Tomato. Needs a stove."},
	&"sandwich": {name = "Sandwich", price = 260, about = "Cheese and pickle.", verb = "Eat", line = "I was hungrier than I thought."},
	&"batteries": {name = "Batteries", price = 220, about = "Four, the fat kind."},
	&"catfood": {name = "Cat food", price = 90, about = "Fish, it says."},
	&"paper": {name = "Kilnside Echo", price = 90, about = "Somebody writes down what they hear.", verb = "Read"},
	&"mints": {name = "Mints", price = 80, about = "They rattle in a pocket.", verb = "Eat", line = "Too strong. Another one."},
	&"pencils": {name = "Pencils", price = 100, about = "Soft, for drawing."},
	&"puzzles": {name = "Puzzle book", price = 150, about = "Two hundred, and the answers."},
	&"postcard": {name = "Postcard", price = 60, about = "A harbour, very blue."},
	&"paperback": {name = "Paperback", price = 100, about = "Someone's bus ticket is still in it.", verb = "Read", line = "Four pages. The ticket's from 1994."},
	&"record": {name = "Old record", price = 200, about = "Cello suites. One scratch."},
	&"football": {name = "Football", price = 250, about = "Nearly round."},
	&"gloves": {name = "Wool gloves", price = 250, about = "Hand-knitted, by the look."},
	&"cream": {name = "Hand cream", price = 240, about = "For hands that work."},
	&"lozenges": {name = "Throat sweets", price = 190, about = "Honey and something worse.", verb = "Eat", line = "That's medicine, not a sweet."},
	&"oranges": {name = "Oranges", price = 130, about = "Four, in a net."},
	&"apple": {name = "Apple", price = 40, about = "A bit of a bruise.", verb = "Eat", line = "Sharp. That woke me up."},
	&"flowers": {name = "Flowers", price = 300, about = "Yellow. They won't last. That's all right."},
	&"seeds": {name = "Seeds", price = 90, about = "Tomatoes, if you're patient."},
	&"chips": {name = "Chips", price = 220, about = "Hot. Open the paper quickly.", verb = "Eat", line = "Burnt my tongue. Worth it."},
	&"cuppa": {name = "Cup of tea", price = 100, about = "Paper cup. Mind your fingers.", verb = "Drink", line = "I can feel my hands again."},
	&"cola": {name = "Cola", price = 120, about = "Ice cold, whatever the weather.", verb = "Drink", line = "All bubbles."},
	&"crisps": {name = "Crisps", price = 90, about = "Half air.", verb = "Eat", line = "Gone already."},
	&"chocolate": {name = "Chocolate", price = 100, about = "Breaks into four.", verb = "Eat", line = "I meant to save half."},
	&"loaf": {name = "Loaf", price = 50, about = "Still warm in the middle.", verb = "Eat", line = "The end piece. The best piece."},
	&"bun": {name = "Iced bun", price = 50, about = "Fiona's. More ice than bun.", verb = "Eat", line = "Sugar to the elbows."},
}

## What a passer-by or a resident will take from someone they know.
const TREATS: Array[StringName] = [
	&"milk", &"biscuits", &"sandwich", &"mints", &"lozenges", &"oranges", &"apple", &"chips",
	&"cuppa", &"cola", &"crisps", &"chocolate", &"loaf", &"bun", &"flowers",
]
const CAT_FOOD: Array[StringName] = [&"catfood", &"milk"]

const SHOPS := {
	&"market": {title = "Mini Market", keeper = "Hana", hello = "Open all hours. I sleep in February.",
		goods = [&"tea", &"biscuits", &"soup", &"batteries", &"catfood", &"milk", &"sandwich"]},
	&"shelf": {title = "The shelves", keeper = "Hana", hello = "Pay me when you've found it.",
		goods = [&"tea", &"biscuits", &"soup", &"batteries", &"catfood"]},
	&"fridge": {title = "The fridge", keeper = "Hana", hello = "Shut the door after, love.",
		goods = [&"milk", &"sandwich", &"cola"]},
	&"news": {title = "News", keeper = "The newsagent", hello = "Papers are fresh. The news isn't.",
		goods = [&"paper", &"mints", &"pencils", &"puzzles", &"postcard"]},
	&"charity": {title = "Charity shop", keeper = "The volunteer", hello = "It all belonged to someone.",
		goods = [&"paperback", &"record", &"football", &"gloves"]},
	&"pharmacy": {title = "Pharmacy", keeper = "Mrs Mistry", hello = "Take a ticket. No, there's no queue.",
		goods = [&"cream", &"lozenges"]},
	&"greengrocer": {title = "Greengrocer", keeper = "The greengrocer", hello = "Squeeze it, you buy it.",
		goods = [&"oranges", &"apple", &"flowers", &"seeds"]},
	&"fryer": {title = "The Fryer", keeper = "Bev", hello = "Salt? Vinegar? Both. Good.",
		goods = [&"chips", &"cuppa", &"cola"]},
	&"vending": {title = "Vending machine", keeper = "", hello = "It hums. One light still works.",
		goods = [&"cola", &"crisps", &"chocolate"]},
	&"bakery": {title = "Lyle's", keeper = "Fiona", hello = "Pay what you can.",
		goods = [&"loaf", &"bun"]},
}

## The one thing each resident would like, and what they say to it. A gift
## never moves a story: that stays with being there.
const LIKES := {
	&"winston": [&"tea", "Proper ones. Sit down, I'll put the kettle on."],
	&"edna": [&"oranges", "Oranges. You remembered."],
	&"dev": [&"cola", "Cold, too. That'll do me till two."],
	&"kez": [&"pencils", "Soft ones. How did you know?"],
	&"leon": [&"chips", "Salt and vinegar? Safe."],
	&"ball": [&"football", "A real one! Are you any good in goal?"],
	&"fiona": [&"flowers", "They can go by the till, where people look."],
	&"gary": [&"gloves", "They fit. It's cold work, standing about."],
	&"nadia": [&"mints", "The drivers had the last lot. These are mine."],
	&"train": [&"puzzles", "That's an hour gone already. Thank you."],
	&"iris": [&"record", "I learned side two by heart once."],
	&"pete": [&"postcard", "Look at that water. I know that harbour."],
	&"ruth": [&"paperback", "We haven't got this one. That never happens."],
	&"malcolm": [&"paper", "Page twelve is the jobs. I'll start there."],
	&"book": [&"biscuits", "One now. The rest for the last chapter."],
	&"hamid": [&"seeds", "These want warmth. We have warmth."],
	&"priya": [&"batteries", "The class torch! They'll fight over it."],
	&"callum": [&"soup", "That'll go on the stove tonight."],
	&"sofia": [&"cream", "Twelve hours of washing up. Bless you."],
	&"trolley": [&"sandwich", "Cheese and pickle. Now I can stay till dark."],
}
const KIND := ["That's kind. I'll have it later.", "Go on, then. Thank you.", "For me? You didn't have to."]
const NO_USE := "You keep that. But thank you."
const ENOUGH := "You've done enough for one day."
const STRANGER := "I'm all right, thanks."


static func title(item: StringName) -> String:
	return ITEMS[item].name


static func verb(item: StringName) -> String:
	return ITEMS[item].get("verb", "")


## What a resident says to a gift, and whether they take it. `met` is whether
## the hero has been there for them before; `today` whether they have had
## something today already.
static func offer(id: StringName, item: StringName, met: bool, today: bool) -> Dictionary:
	if not met:
		return {taken = false, liked = false, says = STRANGER}
	if today:
		return {taken = false, liked = false, says = ENOUGH}
	if LIKES.has(id) and LIKES[id][0] == item:
		return {taken = true, liked = true, says = LIKES[id][1]}
	if item in TREATS:
		return {taken = true, liked = false, says = KIND[posmod(hash(id) + hash(item), KIND.size())]}
	return {taken = false, liked = false, says = NO_USE}
