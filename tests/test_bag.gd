extends "res://tests/test_case.gd"
## The bag, the money, and what's for sale (docs/design.md#the-bag-and-money).

const Goods = preload("res://scripts/kilnside/goods.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Plan = preload("res://scripts/kilnside/plan.gd")


func test_buying_takes_the_money_and_fills_a_slot() -> void:
	var bag := Bag.new()
	check(bag.buy(&"tea", 180), "tea can be bought")
	check_eq(bag.pence, Bag.START - 180, "the price is paid")
	check_eq(bag.items, [&"tea"] as Array[StringName], "tea is in the bag")
	check_eq(bag.take(0), &"tea", "tea comes out again")
	check(bag.items.is_empty(), "and leaves an empty slot")


func test_no_sale_without_money_or_room() -> void:
	var bag := Bag.new()
	check(not bag.buy(&"tea", Bag.START + 1), "too dear")
	check_eq(bag.pence, Bag.START, "a refused sale costs nothing")
	for i in Bag.SLOTS:
		bag.add(&"tea")
	check(not bag.buy(&"tea", 1), "no room")
	check_eq(bag.pence, Bag.START, "a full bag costs nothing")


func test_the_bag_survives_a_save() -> void:
	var bag := Bag.new()
	bag.buy(&"tea", 180)
	bag.earn(Bag.WAGE)
	var other := Bag.new()
	other.restore(bag.snapshot(), Goods.ITEMS)
	check_eq(other.pence, bag.pence, "money")
	check_eq(other.items, bag.items, "items")
	other.restore({}, Goods.ITEMS)
	check_eq(other.pence, Bag.START, "a save from before the bag starts with some money")
	other.restore({pence = 5, items = ["tea", "sword"]}, Goods.ITEMS)
	check_eq(other.items, [&"tea"] as Array[StringName], "things that no longer exist are dropped")


func test_money_reads_as_a_price_tag() -> void:
	check_eq(Bag.money(80), "80p", "pence")
	check_eq(Bag.money(640), "£6.40", "pounds")
	check_eq(Bag.money(1205), "£12.05", "a nought in the middle")


func test_everything_is_sold_somewhere_and_drawn() -> void:
	var sold := {}
	for shop: StringName in Goods.SHOPS:
		check(Goods.SHOPS[shop].goods.size() <= 9, "%s fits the number keys" % shop)
		for item: StringName in Goods.SHOPS[shop].goods:
			sold[item] = true
	for item: StringName in Goods.ITEMS:
		check(sold.has(item), "%s is sold somewhere" % item)
		check(Goods.ITEMS[item].price > 0, "%s has a price" % item)
		check(Icons.of(item) != null, "%s has a picture" % item)
	for item: StringName in sold:
		check(Goods.ITEMS.has(item), "%s is a real thing" % item)


func test_every_resident_likes_something_for_sale() -> void:
	for id: String in Plan.RESIDENTS:
		check(Goods.LIKES.has(StringName(id)), "%s likes something" % id)
		var item: StringName = Goods.LIKES[StringName(id)][0]
		check(Goods.ITEMS.has(item), "%s's %s is for sale" % [id, item])
		check(Goods.offer(id, item, true, false).liked, "%s takes it" % id)


func test_a_gift_needs_an_introduction_and_a_day_between() -> void:
	check(not Goods.offer(&"winston", &"tea", false, false).taken, "not from a stranger")
	check(not Goods.offer(&"winston", &"tea", true, true).taken, "not twice a day")
	var treat: Dictionary = Goods.offer(&"winston", Goods.TREATS[0], true, false)
	check(treat.taken, "anyone takes a treat")
