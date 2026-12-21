class_name CrewStats
## What each keeper did this season, for the results screen at the end of it.
##
## The host counts (game.gd: tally()). The numbers are kept by keeper name, not by connection,
## so someone who drops out and joins again, or a season continued another day, keeps them.
## Each keeper also gets a title for the thing they stood out at, compared with the rest of the crew.

## In the order the results table shows them: key, column title, keeper title, what the title is for
## ("%s" is the number; "(s)" is left out for 1, and "1 time(s)" reads "once"), and a "notable" amount: below it, a number counts for less when titles are handed out (so one
## blast of the horn doesn't beat 25 cans of oil).
const STATS := [
	["oil", "Oil", "Lamplighter", "poured %s can(s) of oil into the lamp", 5],
	["glass", "Glass", "Glazier", "fixed the lamp glass %s time(s)", 6],
	["clockwork", "Clock", "Clockmaker", "got the clockwork turning %s time(s)", 2],
	["fires", "Fires", "Firefighter", "threw %s bucket(s) of water on fires", 3],
	["whacks", "Whacks", "Crab Basher", "whacked creatures %s time(s)", 10],
	["horn", "Horn", "Foghorn", "blew the foghorn %s time(s)", 5],
	["salvage", "Salvage", "Treasure Hunter", "brought in %s of salvage", 200],
	["swims", "Swims", "Sea Dog", "fell into the sea %s time(s)", 3],
	["shoves", "Shoves", "Troublemaker", "shoved the crew around %s time(s)", 5],
]
const NO_TITLE := ["Moral Support", "kept the crew company"]
const HELPER_TITLE := ["Deckhand", "lent a hand wherever it was needed"]  # did things, but others did more
const MAX_VALUE := 1000000


static func keys() -> Array[String]:
	var result: Array[String] = []
	for stat: Array in STATS:
		result.append(stat[0])
	return result


## Adds to one keeper's number.
static func add(stats: Dictionary, keeper: String, key: String, amount := 1) -> void:
	if keeper.is_empty() or key not in keys() or amount <= 0:
		return
	if not stats.has(keeper):
		stats[keeper] = {}
	var numbers: Dictionary = stats[keeper]
	numbers[key] = mini(int(numbers.get(key, 0)) + amount, MAX_VALUE)


static func value(stats: Dictionary, keeper: String, key: String) -> int:
	return int(stats.get(keeper, {}).get(key, 0))


## How a number reads in the table and in a title ("$240" for salvage).
static func shown(key: String, number: int) -> String:
	return "$%d" % number if key == "salvage" else str(number)


## What a title is for, with the number in it ("poured 1 can of oil", "fell into the sea once").
static func line(stat: Array, number: int) -> String:
	var text: String = stat[3]
	if number == 1:
		text = text.replace("%s time(s)", "once").replace("(s)", "")
	return text.replace("(s)", "s").replace("%s", shown(stat[0], number))


## A title for every keeper in the crew: {name: [title, what it is for]}. Each title goes to one keeper.
## A keeper's claim to a title is their share of the crew's total, lowered when the number is small
## (see STATS). The strongest claims are handed out first; ties go to the title higher up in STATS,
## then to the keeper first in the crew list.
static func titles(stats: Dictionary, crew: Array) -> Dictionary:
	var claims: Array = []  # [claim, stat order, crew order, keeper, number]
	for order in STATS.size():
		var stat: Array = STATS[order]
		var total := 0
		for keeper: String in crew:
			total += value(stats, keeper, stat[0])
		for index in crew.size():
			var number := value(stats, crew[index], stat[0])
			if number > 0:
				var claim := float(number) / total * minf(1.0, float(number) / stat[4])
				claims.append([claim, order, index, crew[index], number])
	claims.sort_custom(func(a: Array, b: Array) -> bool:
		if not is_equal_approx(a[0], b[0]):
			return a[0] > b[0]
		if a[1] != b[1]:
			return a[1] < b[1]
		return a[2] < b[2])
	var result := {}
	var taken := {}
	for claim: Array in claims:
		var keeper: String = claim[3]
		var stat: Array = STATS[claim[1]]
		if result.has(keeper) or taken.has(stat[0]):
			continue
		taken[stat[0]] = true
		result[keeper] = [stat[2], line(stat, claim[4])]
	for keeper: String in crew:
		if not result.has(keeper):
			var did_something := false
			for key in keys():
				did_something = did_something or value(stats, keeper, key) > 0
			result[keeper] = (HELPER_TITLE if did_something else NO_TITLE).duplicate()
	return result


## A copy that only holds sensible numbers (for loading a save, or what the host sent).
static func cleaned(data: Variant, max_keepers: int) -> Dictionary:
	var result := {}
	if not data is Dictionary:
		return result
	for keeper: Variant in data:
		if result.size() >= max_keepers or not keeper is String or not data[keeper] is Dictionary:
			continue
		if String(keeper).strip_edges().is_empty():
			continue
		var keeper_name := Network.sanitize_name(keeper)
		if result.has(keeper_name):
			continue
		var raw: Dictionary = data[keeper]
		var numbers := {}
		for key: String in keys():
			var number: Variant = raw.get(key, 0)
			if (number is int or number is float) and number >= 1:
				numbers[key] = clampi(int(number), 1, MAX_VALUE)
		result[keeper_name] = numbers
	return result
