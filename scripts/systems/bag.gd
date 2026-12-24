class_name Bag
extends RefCounted
## What the hero carries: six things and the money in their pocket
## (docs/design.md#the-bag-and-money). Plain logic; BagUI shows it.

signal changed

const SLOTS := 6
## Monday's pocket money, and what is left of a day's pay after rent and bills.
const START := 640
const WAGE := 1200

var pence := START
var items: Array[StringName] = []


func has_room() -> bool:
	return items.size() < SLOTS


func add(item: StringName) -> bool:
	if not has_room():
		return false
	items.append(item)
	changed.emit()
	return true


## Takes out what's in a slot; &"" if it's empty.
func take(slot: int) -> StringName:
	if slot < 0 or slot >= items.size():
		return &""
	var item := items[slot]
	items.remove_at(slot)
	changed.emit()
	return item


func can_pay(price: int) -> bool:
	return pence >= price


func pay(price: int) -> bool:
	if price < 0 or not can_pay(price):
		return false
	pence -= price
	changed.emit()
	return true


func earn(amount: int) -> void:
	pence += maxi(0, amount)
	changed.emit()


## Buys one thing. Nothing changes hands unless it can be paid for and carried.
func buy(item: StringName, price: int) -> bool:
	return has_room() and pay(price) and add(item)


func snapshot() -> Dictionary:
	return {pence = pence, items = items.duplicate()}


## Things the installed game doesn't know are left out.
func restore(saved: Dictionary, known: Dictionary) -> void:
	pence = maxi(0, saved.get("pence", START))
	items.clear()
	for item: StringName in saved.get("items", []):
		if known.has(item) and has_room():
			items.append(item)
	changed.emit()


## "£6.40", "80p".
@warning_ignore("integer_division")
static func money(amount: int) -> String:
	return "%dp" % amount if amount < 100 else "£%d.%02d" % [amount / 100, amount % 100]
