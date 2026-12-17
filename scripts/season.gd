class_name Season
extends RefCounted
## The season: 7 nights, each one adds something new, and the last one has a boss.
##
## Numbers per night:
##   crabs     how fast Brine Crabs come (1 = slow ... 5 = a swarm)
##   fog       fog banks (ships can't see the lamp: sound the horn)
##   buoys     supply buoys out at sea (row out and bring back the cargo)
##   gulls     seagull visits (they steal oil cans left outside)
##   clockwork clockwork jams (the lens stops turning)
##   hermits   hermit crabs (they cling to the glass; two keepers lift them off)
##   fires     lightning fires (put them out with buckets of water)
##   eels      eels lurking by the jetty and the cove
##   waves     rogue waves (they flood the ground floor)
##   boss      the giant crab climbs the tower

const NIGHTS := 7

const PLAN := [
	{"new": "Keep the lamp burning. Row out to supply buoys for extra oil.",
		"crabs": 1, "fog": 1, "buoys": 1, "gulls": 0, "clockwork": 0, "hermits": 0, "fires": 0, "eels": 0, "waves": 0, "boss": false},
	{"new": "New: seagulls steal oil cans left outside. Yell or whack them!",
		"crabs": 2, "fog": 2, "buoys": 2, "gulls": 2, "clockwork": 0, "hermits": 0, "fires": 0, "eels": 0, "waves": 0, "boss": false},
	{"new": "New: the clockwork that turns the lens can jam. Hermit crabs need two keepers to lift.",
		"crabs": 3, "fog": 2, "buoys": 2, "gulls": 2, "clockwork": 1, "hermits": 2, "fires": 0, "eels": 0, "waves": 0, "boss": false},
	{"new": "New: lightning starts fires (grab a bucket). Eels lurk by the jetty.",
		"crabs": 3, "fog": 2, "buoys": 2, "gulls": 2, "clockwork": 1, "hermits": 2, "fires": 2, "eels": 1, "waves": 0, "boss": false},
	{"new": "New: rogue waves flood the tower and the houses. Get indoors when the alarm rings!",
		"crabs": 4, "fog": 2, "buoys": 2, "gulls": 3, "clockwork": 2, "hermits": 2, "fires": 2, "eels": 2, "waves": 1, "boss": false},
	{"new": "The worst storm of the season. Everything at once!",
		"crabs": 5, "fog": 3, "buoys": 3, "gulls": 3, "clockwork": 2, "hermits": 3, "fires": 3, "eels": 2, "waves": 2, "boss": false},
	{"new": "THE GIANT CRAB is coming. It takes the whole crew to push it off the tower!",
		"crabs": 2, "fog": 1, "buoys": 2, "gulls": 2, "clockwork": 1, "hermits": 1, "fires": 1, "eels": 1, "waves": 1, "boss": true},
]


## The plan for a night (nights after the last one reuse it).
static func night_plan(night: int) -> Dictionary:
	return PLAN[clampi(night, 1, NIGHTS) - 1]


static func is_boss_night(night: int) -> bool:
	return night_plan(night)["boss"]
