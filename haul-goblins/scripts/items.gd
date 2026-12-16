class_name Items
extends RefCounted
## Every item you can haul. Add your own by copying an entry in _build()!
##
## An item is made of simple "parts" (boxes, cylinders, spheres). Parts are used
## for both the looks and the collision, unless a part says solid = false
## (handy for decorations like tape, screens or eyes).
##
## mass is in kg. One goblin can lift about 40 kg, so heavier things need teamwork.

## Items that spawn on the small spawn points (listed more than once = more common).
const SMALL := ["box", "box", "box", "mugs", "lamp", "plant", "duck", "tv", "chair", "microwave", "trophy"]
## Items that spawn on the big spawn points.
const BIG := ["couch", "fridge", "piano", "bookshelf", "mattress", "washer", "arcade"]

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
	var cardboard := Color(0.72, 0.53, 0.33)
	var tape := Color(0.86, 0.76, 0.55)
	var fragile_tape := Color(0.85, 0.2, 0.15)
	var white := Color(0.92, 0.93, 0.95)
	var grey := Color(0.55, 0.56, 0.6)
	var black := Color(0.08, 0.08, 0.09)
	var dark := Color(0.14, 0.14, 0.16)
	var wood := Color(0.55, 0.36, 0.2)
	var dark_wood := Color(0.2, 0.11, 0.07)
	var gold := Color(1.0, 0.78, 0.25)
	var yellow := Color(1.0, 0.86, 0.1)
	var teal := Color(0.2, 0.55, 0.6)
	var teal_dark := Color(0.15, 0.42, 0.47)

	# --- Small stuff (one goblin can carry these) ---
	_add("box", "Cardboard Box", 6, 15, {}, [
		_box(Vector3(0.6, 0.45, 0.6), Vector3.ZERO, cardboard),
		_box(Vector3(0.61, 0.46, 0.12), Vector3.ZERO, tape, false),
	])
	_add("mugs", "Box of Mugs", 5, 35, {"fragile": true}, [
		_box(Vector3(0.45, 0.35, 0.45), Vector3.ZERO, cardboard.lightened(0.15)),
		_box(Vector3(0.46, 0.36, 0.1), Vector3.ZERO, fragile_tape, false),
		_box(Vector3(0.1, 0.36, 0.46), Vector3.ZERO, fragile_tape, false),
	])
	_add("lamp", "Floor Lamp", 5, 40, {"fragile": true}, [
		_cyl(0.36, 0.05, Vector3(0, -0.7, 0), dark),
		_cyl(0.05, 1.2, Vector3(0, -0.1, 0), dark),
		_cyl(0.5, 0.35, Vector3(0, 0.55, 0), Color(1.0, 0.93, 0.75), true, 0.55),
	])
	_add("plant", "Potted Plant", 7, 25, {"fragile": true}, [
		_cyl(0.36, 0.4, Vector3(0, -0.2, 0), Color(0.75, 0.38, 0.22), true, 1.25),
		_sphere(Vector3(0.6, 0.55, 0.6), Vector3(0, 0.25, 0), Color(0.25, 0.6, 0.25)),
	])
	_add("duck", "Giant Rubber Duck", 2, 5, {"squeaky": true}, [
		_sphere(Vector3(0.7, 0.55, 0.8), Vector3.ZERO, yellow),
		_sphere(Vector3(0.4, 0.4, 0.4), Vector3(0, 0.35, -0.25), yellow),
		_box(Vector3(0.18, 0.06, 0.16), Vector3(0, 0.33, -0.5), Color(1.0, 0.5, 0.1), false),
		_sphere(Vector3(0.07, 0.07, 0.07), Vector3(-0.1, 0.42, -0.42), black, false),
		_sphere(Vector3(0.07, 0.07, 0.07), Vector3(0.1, 0.42, -0.42), black, false),
	])
	_add("tv", "Big TV", 18, 120, {"fragile": true}, [
		_box(Vector3(1.1, 0.65, 0.12), Vector3(0, 0.05, 0), dark),
		_box(Vector3(1.0, 0.56, 0.01), Vector3(0, 0.05, -0.065), Color(0.1, 0.2, 0.35), false),
		_box(Vector3(0.12, 0.12, 0.08), Vector3(0, -0.33, 0), dark),
		_box(Vector3(0.45, 0.04, 0.28), Vector3(0, -0.41, 0), dark),
	])
	_add("chair", "Gamer Chair", 14, 70, {}, [
		_box(Vector3(0.55, 0.12, 0.55), Vector3.ZERO, Color(0.8, 0.15, 0.15)),
		_box(Vector3(0.55, 0.8, 0.12), Vector3(0, 0.46, 0.24), black),
		_box(Vector3(0.2, 0.6, 0.01), Vector3(0, 0.5, 0.175), Color(0.8, 0.15, 0.15), false),
		_cyl(0.08, 0.4, Vector3(0, -0.26, 0), grey),
		_box(Vector3(0.6, 0.05, 0.6), Vector3(0, -0.485, 0), black),
	])
	_add("microwave", "Microwave", 12, 55, {"fragile": true}, [
		_box(Vector3(0.55, 0.33, 0.4), Vector3.ZERO, white),
		_box(Vector3(0.32, 0.22, 0.01), Vector3(-0.08, 0, -0.2), black, false),
		_box(Vector3(0.1, 0.22, 0.01), Vector3(0.19, 0, -0.2), grey, false),
	])
	_add("trophy", "Bowling Trophy", 3, 50, {"fragile": true}, [
		_box(Vector3(0.25, 0.08, 0.25), Vector3(0, -0.25, 0), dark_wood),
		_cyl(0.06, 0.3, Vector3(0, -0.06, 0), gold),
		_cyl(0.18, 0.18, Vector3(0, 0.18, 0), gold, true, 1.7),
	])

	# --- Big stuff (teamwork!) ---
	_add("couch", "Couch", 55, 160, {}, [
		_box(Vector3(2.0, 0.45, 0.9), Vector3(0, -0.125, 0), teal),
		_box(Vector3(2.0, 0.5, 0.22), Vector3(0, 0.35, 0.34), teal_dark),
		_box(Vector3(0.2, 0.3, 0.9), Vector3(-0.9, 0.25, 0), teal_dark),
		_box(Vector3(0.2, 0.3, 0.9), Vector3(0.9, 0.25, 0), teal_dark),
		_box(Vector3(0.78, 0.08, 0.62), Vector3(-0.4, 0.13, -0.1), teal.lightened(0.2), false),
		_box(Vector3(0.78, 0.08, 0.62), Vector3(0.4, 0.13, -0.1), teal.lightened(0.2), false),
	])
	_add("fridge", "Fridge", 85, 220, {}, [
		_box(Vector3(0.8, 1.8, 0.75), Vector3.ZERO, white),
		_box(Vector3(0.81, 0.02, 0.76), Vector3(0, 0.35, 0), grey, false),
		_box(Vector3(0.04, 0.45, 0.05), Vector3(0.32, 0.65, -0.4), grey, false),
		_box(Vector3(0.04, 0.6, 0.05), Vector3(0.32, -0.1, -0.4), grey, false),
		_box(Vector3(0.1, 0.1, 0.02), Vector3(-0.2, 0.1, -0.38), Color(0.9, 0.2, 0.2), false),
		_box(Vector3(0.08, 0.12, 0.02), Vector3(-0.05, -0.05, -0.38), Color(0.2, 0.5, 0.95), false),
	])
	_add("piano", "Upright Piano", 140, 450, {"fragile": true}, [
		_box(Vector3(1.5, 1.25, 0.6), Vector3.ZERO, dark_wood),
		_box(Vector3(1.3, 0.06, 0.28), Vector3(0, -0.05, -0.43), white),
		_box(Vector3(1.3, 0.03, 0.12), Vector3(0, -0.005, -0.36), black, false),
	])
	_add("bookshelf", "Bookshelf", 40, 90, {}, [
		_box(Vector3(1.0, 1.8, 0.35), Vector3.ZERO, wood),
		_box(Vector3(0.85, 0.32, 0.02), Vector3(0, 0.5, -0.175), Color(0.7, 0.2, 0.2), false),
		_box(Vector3(0.85, 0.32, 0.02), Vector3(0, 0.0, -0.175), Color(0.2, 0.35, 0.7), false),
		_box(Vector3(0.85, 0.32, 0.02), Vector3(0, -0.5, -0.175), Color(0.25, 0.6, 0.3), false),
	])
	_add("mattress", "Mattress", 22, 60, {}, [
		_box(Vector3(1.9, 0.25, 1.4), Vector3.ZERO, Color(0.85, 0.88, 0.95)),
		_box(Vector3(1.92, 0.04, 1.42), Vector3.ZERO, Color(0.5, 0.6, 0.85), false),
	])
	_add("washer", "Washing Machine", 70, 180, {}, [
		_box(Vector3(0.65, 0.85, 0.6), Vector3.ZERO, white),
		_cyl(0.4, 0.03, Vector3(0, -0.02, -0.3), Color(0.25, 0.3, 0.38), false, 1.0, Vector3(90, 0, 0)),
		_box(Vector3(0.55, 0.1, 0.01), Vector3(0, 0.33, -0.3), grey, false),
	])
	_add("arcade", "Arcade Cabinet", 75, 260, {"fragile": true}, [
		_box(Vector3(0.7, 1.7, 0.7), Vector3.ZERO, Color(0.35, 0.15, 0.55)),
		_box(Vector3(0.55, 0.42, 0.01), Vector3(0, 0.4, -0.355), Color(0.2, 0.9, 0.7), false, true),
		_box(Vector3(0.6, 0.06, 0.25), Vector3(0, 0.05, -0.45), black),
	])


static func _add(kind: String, display_name: String, mass: float, value: int, flags: Dictionary, parts: Array) -> void:
	_db[kind] = {
		"name": display_name,
		"mass": mass,
		"value": value,
		"fragile": flags.get("fragile", false),
		"squeaky": flags.get("squeaky", false),
		"parts": parts,
	}


static func _box(size: Vector3, pos: Vector3, color: Color, solid := true, glow := false) -> Dictionary:
	return {"shape": "box", "size": size, "pos": pos, "color": color, "solid": solid, "glow": glow}


## A cylinder: diameter, height. taper = top width / bottom width (0 = cone).
static func _cyl(diameter: float, height: float, pos: Vector3, color: Color, solid := true,
		taper := 1.0, rot := Vector3.ZERO) -> Dictionary:
	return {"shape": "cylinder", "size": Vector3(diameter, height, diameter), "pos": pos, "color": color,
		"solid": solid, "taper": taper, "rot": rot}


static func _sphere(size: Vector3, pos: Vector3, color: Color, solid := true) -> Dictionary:
	return {"shape": "sphere", "size": size, "pos": pos, "color": color, "solid": solid}
