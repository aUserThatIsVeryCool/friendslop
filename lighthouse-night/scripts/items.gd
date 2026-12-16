class_name Items
extends RefCounted
## Everything you can pick up. Add your own by copying an entry in _build()!
##
## fuel  = how much lamp oil it gives when poured into the lamp (0 = not fuel)
## value = money it's worth when brought into the tower's storage room (0 = not salvage)
## mass  = kg. One keeper lifts about 40 kg, heavier things need teamwork.
## Parts are simple shapes used for both looks and collision (solid = false for decoration).

## What a wrecked ship spills into the sea (repeats = more common).
const WRECK_LOOT := ["crate", "crate", "crate", "oil", "oil", "barrel", "bell", "bottle", "lifebuoy", "chest"]

static var _db: Dictionary = {}


static func get_def(kind: String) -> Dictionary:
	if _db.is_empty():
		_build()
	return _db[kind]


## How far below the item's center its lowest solid point is (used to spawn it on the floor).
static func bottom_offset(kind: String) -> float:
	var lowest := 0.0
	for part: Dictionary in get_def(kind)["parts"]:
		if part["solid"]:
			var size: Vector3 = part["size"]
			var half := size.y * 0.5
			if part["shape"] == "sphere":
				half = minf(size.x, minf(size.y, size.z)) * 0.5
			lowest = minf(lowest, part["pos"].y - half)
	return -lowest


static func _build() -> void:
	var oil_red := Color(0.75, 0.13, 0.1)
	var metal := Color(0.5, 0.52, 0.55)
	var wood := Color(0.5, 0.33, 0.18)
	var dark_wood := Color(0.3, 0.18, 0.1)
	var gold := Color(1.0, 0.78, 0.25)
	var rope := Color(0.75, 0.65, 0.45)

	_add("oil", "Oil Can", 8, 0, 35, [
		_cyl(0.32, 0.5, Vector3.ZERO, oil_red),
		_cyl(0.1, 0.08, Vector3(0.06, 0.29, 0), metal),
		_box(Vector3(0.04, 0.12, 0.2), Vector3(0, 0.3, 0), metal, false),
	])
	_add("barrel", "Oil Barrel", 34, 0, 100, [
		_cyl(0.6, 0.9, Vector3.ZERO, Color(0.18, 0.32, 0.3)),
		_cyl(0.62, 0.05, Vector3(0, 0.28, 0), metal, false),
		_cyl(0.62, 0.05, Vector3(0, -0.28, 0), metal, false),
	])
	_add("crate", "Salvage Crate", 14, 40, 0, [
		_box(Vector3(0.6, 0.5, 0.6), Vector3.ZERO, wood),
		_box(Vector3(0.62, 0.08, 0.62), Vector3(0, 0.12, 0), dark_wood, false),
		_box(Vector3(0.62, 0.08, 0.62), Vector3(0, -0.12, 0), dark_wood, false),
	])
	_add("bell", "Ship's Bell", 10, 90, 0, [
		_cyl(0.3, 0.38, Vector3(0, -0.05, 0), gold, true, 1.0 / 1.5),
		_box(Vector3(0.08, 0.12, 0.08), Vector3(0, 0.2, 0), gold),
		_sphere(Vector3(0.08, 0.08, 0.08), Vector3(0, -0.26, 0), metal, false),
	])
	_add("bottle", "Message in a Bottle", 1, 25, 0, [
		_cyl(0.12, 0.3, Vector3.ZERO, Color(0.3, 0.6, 0.4)),
		_cyl(0.05, 0.1, Vector3(0, 0.19, 0), Color(0.3, 0.6, 0.4)),
		_box(Vector3(0.06, 0.18, 0.02), Vector3(0, 0, 0), Color(0.95, 0.9, 0.75), false),
	])
	_add("chest", "Sea Chest", 55, 250, 0, [
		_box(Vector3(0.9, 0.5, 0.6), Vector3.ZERO, dark_wood),
		_box(Vector3(0.92, 0.18, 0.62), Vector3(0, 0.3, 0), wood),
		_box(Vector3(0.08, 0.7, 0.64), Vector3(-0.3, 0.06, 0), gold, false),
		_box(Vector3(0.08, 0.7, 0.64), Vector3(0.3, 0.06, 0), gold, false),
		_box(Vector3(0.12, 0.12, 0.02), Vector3(0, 0.12, -0.31), gold, false),
	])
	_add("lifebuoy", "Life Ring", 3, 30, 0, [
		_cyl(0.8, 0.14, Vector3.ZERO, Color(0.95, 0.45, 0.15)),
		_cyl(0.42, 0.16, Vector3.ZERO, rope, false),
	])


static func _add(kind: String, display_name: String, mass: float, value: int, fuel: float, parts: Array) -> void:
	_db[kind] = {"name": display_name, "mass": mass, "value": value, "fuel": fuel, "parts": parts}


static func _box(size: Vector3, pos: Vector3, color: Color, solid := true) -> Dictionary:
	return {"shape": "box", "size": size, "pos": pos, "color": color, "solid": solid}


## A cylinder: diameter, height. taper = top width / bottom width (0 = cone).
static func _cyl(diameter: float, height: float, pos: Vector3, color: Color, solid := true,
		taper := 1.0, rot := Vector3.ZERO) -> Dictionary:
	return {"shape": "cylinder", "size": Vector3(diameter, height, diameter), "pos": pos, "color": color,
		"solid": solid, "taper": taper, "rot": rot}


static func _sphere(size: Vector3, pos: Vector3, color: Color, solid := true) -> Dictionary:
	return {"shape": "sphere", "size": size, "pos": pos, "color": color, "solid": solid}
