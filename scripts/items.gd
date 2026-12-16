class_name Items
extends RefCounted
## Everything you can pick up. Add your own by copying an entry in _build()!
##
## fuel  = how much lamp oil it gives when poured into the lamp (0 = not fuel)
## value = money it's worth when brought into the tower's storage room (0 = not salvage)
## mass  = kg. One keeper lifts about 40 kg, heavier things need teamwork.
## Parts are simple shapes used for collision (solid = false: decoration only).
## Items with a "model" (a real 3D model) only use their parts for collision;
## the others are drawn from their parts.

## What a wrecked ship spills into the sea (repeats = more common).
const WRECK_LOOT := ["crate", "crate", "crate", "oil", "oil", "barrel", "compass", "bottle", "lifebuoy", "chest"]
const MODELS := "res://assets/models/%s/%s_1k.gltf"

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
	var glass := Color(0.3, 0.6, 0.4, 0.55)
	var paper := Color(0.95, 0.9, 0.75)
	var shape := Color.WHITE  # (collision only, never drawn)

	# 3D models: Poly Haven (CC0). See CREDITS.md.
	_add("oil", "Oil Can", 8, 0, 35, [
		_box(Vector3(0.36, 0.5, 0.18), Vector3.ZERO, shape),
	], _model("metal_jerrycan_green", 1.0, Vector3(0.015, -0.25, 0)))
	_add("barrel", "Oil Barrel", 34, 0, 100, [
		_cyl(0.59, 0.91, Vector3.ZERO, shape),
	], _model("Barrel_01", 1.05, Vector3(0, -0.455, 0)))
	_add("crate", "Salvage Crate", 14, 40, 0, [
		_box(Vector3(0.44, 0.39, 0.98), Vector3.ZERO, shape),
	], _model("wooden_crate_02", 0.85, Vector3(0, -0.19, 0)))
	_add("compass", "Brass Compass", 6, 90, 0, [
		_box(Vector3(0.2, 0.22, 0.36), Vector3.ZERO, shape),
	], _model("seadogs_compass", 2.4, Vector3(0, -0.11, 0.03)))
	_add("bottle", "Message in a Bottle", 1, 25, 0, [
		_cyl(0.12, 0.3, Vector3.ZERO, glass),
		_cyl(0.05, 0.1, Vector3(0, 0.19, 0), glass),
		_box(Vector3(0.06, 0.18, 0.02), Vector3(0, 0, 0), paper, false),
	])
	_add("chest", "Sea Chest", 55, 250, 0, [
		_box(Vector3(0.96, 0.62, 0.52), Vector3.ZERO, shape),
	], _model("treasure_chest", 1.0, Vector3(0, -0.31, 0)))
	_add("bucket", "Bucket", 3, 0, 0, [
		_cyl(0.5, 0.3, Vector3.ZERO, shape),
	], _model("wooden_bucket_02", 0.8, Vector3(0, -0.15, 0)))
	# Not really an item: the hermit crab (hermit.gd) becomes one when keepers pry it loose.
	_add("hermit", "Hermit Crab", 70, 0, 0, [
		_box(Vector3(1.0, 0.55, 0.8), Vector3.ZERO, shape),
	], {"path": "res://assets/models/crab/crab.glb", "scale": 0.3, "offset": Vector3(0, -0.3, 0), "rotation": Vector3(0, 180, 0)})
	_add("lifebuoy", "Life Ring", 3, 30, 0, [
		_cyl(0.78, 0.15, Vector3.ZERO, shape),
	], _model("lifebuoy", 1.0, Vector3.ZERO, Vector3(-90, 0, 0)))


static func _add(kind: String, display_name: String, mass: float, value: int, fuel: float, parts: Array,
		model := {}) -> void:
	_db[kind] = {"name": display_name, "mass": mass, "value": value, "fuel": fuel, "parts": parts, "model": model}


## A Poly Haven model: scale, where its origin sits (relative to the item's center) and its rotation.
static func _model(asset: String, scale: float, offset: Vector3, rotation_degrees := Vector3.ZERO) -> Dictionary:
	return {"path": MODELS % [asset, asset], "scale": scale, "offset": offset, "rotation": rotation_degrees}


static func _box(size: Vector3, pos: Vector3, color: Color, solid := true) -> Dictionary:
	return {"shape": "box", "size": size, "pos": pos, "color": color, "solid": solid}


## A cylinder: diameter, height. taper = top width / bottom width (0 = cone).
static func _cyl(diameter: float, height: float, pos: Vector3, color: Color, solid := true,
		taper := 1.0, rot := Vector3.ZERO) -> Dictionary:
	return {"shape": "cylinder", "size": Vector3(diameter, height, diameter), "pos": pos, "color": color,
		"solid": solid, "taper": taper, "rot": rot}


static func _sphere(size: Vector3, pos: Vector3, color: Color, solid := true) -> Dictionary:
	return {"shape": "sphere", "size": size, "pos": pos, "color": color, "solid": solid}
