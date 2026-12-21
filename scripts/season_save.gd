class_name SeasonSave
extends RefCounted
## Saves the season between nights, so the crew can continue it another day.
##
## The host's game saves at every dawn (and after each purchase in the dawn shop) to user://season.json:
## the next night, the money, the upgrades, the shop's offers, the lamp's oil, the season's totals and
## what each keeper did so far (crew_stats.gd).
## Getting fired or winning ends the season, and its save is deleted. Leaving in the middle of a night
## is fine: you continue from the dawn before it.
## There is one save: Play Solo and Host a Game share it (only the host's computer saves).
## A new season replaces the saved one at its first dawn; until then the old one stays.

const PATH := "user://season.json"
const FORMAT := 1
const MAX_STATS_KEEPERS := 32  # keepers who came and went during one season
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


## A new id for a season (so a new season never deletes another season's save).
static func new_id() -> String:
	return "%d-%d" % [int(Time.get_unix_time_from_system()), randi()]


## The saved season, checked and cleaned up, or {} if there is none (or it can't be read).
static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK or not json.data is Dictionary:
		return {}
	var raw: Dictionary = json.data
	if int(raw.get("format", 0)) != FORMAT or not raw.get("id", null) is String:
		return {}
	var owned := {}
	var raw_owned: Variant = raw.get("owned", {})
	if raw_owned is Dictionary:
		for upgrade: Variant in raw_owned:
			if upgrade is String and Game.UPGRADES.has(upgrade):
				var bought := clampi(int(_number(raw_owned[upgrade])), 0, Game.UPGRADES[upgrade]["max"])
				if bought > 0:
					owned[upgrade] = bought
	var offers: Array = []
	var raw_offers: Variant = raw.get("offers", [])
	if raw_offers is Array:
		for offer: Variant in raw_offers:
			var ok: bool = offer is String and Game.UPGRADES.has(offer) and int(owned.get(offer, 0)) < Game.UPGRADES[offer]["max"]
			offers.append(offer if ok else "")
	offers.resize(3)
	for i in 3:
		if offers[i] == null:
			offers[i] = ""
	var crew: Array[String] = []
	var raw_crew: Variant = raw.get("crew", [])
	if raw_crew is Array:
		for crew_name: Variant in raw_crew:
			if crew_name is String and crew.size() < Network.MAX_PLAYERS:
				crew.append(Network.sanitize_name(crew_name, "Keeper"))
	return {
		"id": raw["id"],
		"night": clampi(int(_number(raw.get("night"))), 1, Season.NIGHTS),
		"money": maxi(int(_number(raw.get("money"))), 0),
		"owned": owned,
		"offers": offers,
		"fuel": maxf(_number(raw.get("fuel")), 0.0),
		"nights_survived": maxi(int(_number(raw.get("nights_survived"))), 0),
		"season_saved": maxi(int(_number(raw.get("season_saved"))), 0),
		"season_wrecks": maxi(int(_number(raw.get("season_wrecks"))), 0),
		"season_earned": maxi(int(_number(raw.get("season_earned"))), 0),
		"boss_beaten": raw.get("boss_beaten") is bool and raw["boss_beaten"],
		"crew": crew,
		"stats": CrewStats.cleaned(raw.get("stats", {}), MAX_STATS_KEEPERS),
		"saved_at": maxi(int(_number(raw.get("saved_at"))), 0),
	}


static func _number(value: Variant) -> float:
	return float(value) if value is float or value is int else 0.0


## Saves the season (written to a temporary file first, so a crash never leaves half a save).
static func write(data: Dictionary) -> void:
	var out := data.duplicate()
	out["format"] = FORMAT
	out["saved_at"] = int(Time.get_unix_time_from_system())
	var temp := PATH + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't save the season (error %d)." % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(out, "\t"))
	file.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(PATH))


## Deletes the saved season, but only if it is this season (id from new_id()).
static func delete(id: String) -> void:
	var saved := read()
	if not saved.is_empty() and saved["id"] == id:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


## One line for the menu: "Night 4 of 7 is next · $640".
static func short_text(data: Dictionary) -> String:
	return "%s is next  ·  $%d" % [night_name(data["night"]), data["money"]]


## A few lines about the saved season, for the Continue window.
static func long_text(data: Dictionary) -> String:
	var upgrades := 0
	for upgrade: String in data["owned"]:
		upgrades += int(data["owned"][upgrade])
	var lines := ["%s is next." % night_name(data["night"])]
	lines.append("$%d to spend  ·  %d upgrade%s  ·  %d ship%s saved so far" % [data["money"], upgrades,
		"" if upgrades == 1 else "s", data["season_saved"], "" if data["season_saved"] == 1 else "s"])
	var crew: Array[String] = data["crew"]
	var when := _date(data["saved_at"])
	if crew.is_empty():
		lines.append("Last played %s." % when if not when.is_empty() else "")
	else:
		var names := ", ".join(crew.slice(0, crew.size() - 1)) + " and " + crew[-1] if crew.size() > 1 else crew[0]
		lines.append("Last played with %s%s." % [names, (" " + when) if not when.is_empty() else ""])
	return "\n".join(lines).strip_edges()


## "Night 4 of 7" (or "The last night (7 of 7)").
static func night_name(night: int) -> String:
	if Season.is_boss_night(night):
		return "The last night (%d of %d)" % [night, Season.NIGHTS]
	return "Night %d of %d" % [night, Season.NIGHTS]


static func _date(unix_time: int) -> String:
	if unix_time <= 0:
		return ""
	var bias_minutes: int = Time.get_time_zone_from_system().get("bias", 0)
	var day := Time.get_datetime_dict_from_unix_time(unix_time + bias_minutes * 60)
	return "on %s %d" % [MONTHS[clampi(int(day["month"]) - 1, 0, 11)], day["day"]]
