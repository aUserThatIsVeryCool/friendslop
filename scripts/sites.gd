class_name Sites
extends Node3D
## Places out at sea worth rowing to:
##  - SUPPLY BUOYS: the supply boat ties oil cans and a crate to a floating marker.
##  - WRECKS: when a ship goes down, its valuables stay out at the wreck.
## Things at a site stay there (they don't drift into the cove) until someone fetches them
## with the rowboat. A site disappears once everything has been taken.
##
## The host decides where sites are; every computer draws them (and the HUD shows a marker).

const BUOY_MODEL := "res://assets/models/lateral_sea_marker/lateral_sea_marker_1k.gltf"
const MAX_SITES := 5

## Shared: site id -> {"kind": "buoy" or "wreck", "pos": Vector3}.
var sites: Dictionary = {}

var _next_id := 0
var _check_timer := 0.0
var _nodes: Dictionary = {}  # site id -> its 3D model

@onready var game: Node = get_parent()


func get_state() -> Dictionary:
	return sites.duplicate(true)


func set_state(state: Dictionary) -> void:
	sites = state


## Host: everything goes (new season).
func reset() -> void:
	for prop: Prop in get_tree().get_nodes_in_group("props"):
		if prop.site_id != 0 and prop.anchored:
			prop.release_everyone()
			prop.queue_free()
	sites.clear()


## Host: the supply boat leaves a buoy with oil and salvage, somewhere 28-34 m out.
func add_buoy() -> void:
	if sites.size() >= MAX_SITES:
		return
	var angle := _free_angle()
	var pos := Vector3(sin(angle), 0, cos(angle)) * randf_range(32.0, 40.0)
	var id := _add_site("buoy", pos)
	var loot := ["oil", "oil", "crate"]
	if randf() < 0.35:
		loot.append("chest")
	elif randf() < 0.5:
		loot.append("barrel")
	_spawn_loot(id, pos, loot)
	game._play_at.rpc(pos, "ship_bell", 6.0)
	game._announce.rpc("SUPPLY BUOY", "The supply boat left oil and goods at a buoy to the %s. Row out and fetch them!" \
		% Layout.compass(pos), "ship_bell")


## Host: a ship went down here. Its valuables stay on the wreck.
func add_wreck(pos: Vector3) -> void:
	if sites.size() >= MAX_SITES:
		return
	pos.y = 0.0
	var id := _add_site("wreck", pos)
	_spawn_loot(id, pos, ["chest", ["compass", "crate", "barrel"].pick_random()])


func _add_site(kind: String, pos: Vector3) -> int:
	_next_id += 1
	sites[_next_id] = {"kind": kind, "pos": pos}
	return _next_id


func _spawn_loot(id: int, pos: Vector3, loot: Array) -> void:
	for i in loot.size():
		var a := TAU * i / loot.size() + randf() * 0.5
		var spot := pos + Vector3(sin(a), 0, cos(a)) * 1.6
		var prop: Prop = game.spawn_prop(loot[i], spot + Vector3.UP * 0.6, randf() * TAU)
		if prop != null:
			prop.anchored = true
			prop.anchor_point = spot
			prop.site_id = id


## An angle around the island away from the other sites (and not right in the cove).
func _free_angle() -> float:
	var best := 0.0
	var best_gap := -1.0
	for attempt in 12:
		var angle := randf_range(-PI, PI)
		if absf(angle) < 0.5:
			continue
		var gap := PI
		for site: Dictionary in sites.values():
			var pos: Vector3 = site["pos"]
			gap = minf(gap, absf(angle_difference(angle, atan2(pos.x, pos.z))))
		if gap > best_gap:
			best = angle
			best_gap = gap
	return best


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_check_timer -= delta
	if _check_timer > 0.0:
		return
	_check_timer = 1.0
	# A site is done when nothing is left tied to it.
	var left: Dictionary = {}
	for prop: Prop in get_tree().get_nodes_in_group("props"):
		if prop.anchored and prop.site_id != 0 and not prop.is_queued_for_deletion():
			left[prop.site_id] = true
	for id: int in sites.keys():
		if not left.has(id):
			if sites[id]["kind"] == "buoy":
				Network.system_message("The %s supply buoy is empty." % Layout.compass(sites[id]["pos"]))
			sites.erase(id)


# --- Everyone: looks ----------------------------------------------------------------------------

func _process(_delta: float) -> void:
	for id: int in _nodes.keys():
		if not sites.has(id):
			_nodes[id].queue_free()
			_nodes.erase(id)
	for id: int in sites:
		if not _nodes.has(id):
			var site: Dictionary = sites[id]
			var node := _build_buoy() if site["kind"] == "buoy" else _build_wreck()
			add_child(node)
			node.global_position = site["pos"]
			node.rotation.y = randf() * TAU
			_nodes[id] = node
	var t := Time.get_ticks_msec() / 1000.0
	for id: int in _nodes:
		var node: Node3D = _nodes[id]
		var pos := node.global_position
		if sites[id]["kind"] == "buoy":
			# Bob and sway on the waves, blink green.
			node.global_position.y = Ocean.height(pos.x, pos.z)
			node.rotation.x = sin(t * 1.3 + pos.x) * 0.12
			node.rotation.z = sin(t * 1.1 + pos.z) * 0.12
			var light: OmniLight3D = node.get_node("Light")
			light.visible = fmod(t + id * 0.37, 2.0) < 0.6
			(node.get_node("Lamp") as MeshInstance3D).visible = light.visible


func _build_buoy() -> Node3D:
	var root := Node3D.new()
	var marker: Node3D = (load(BUOY_MODEL) as PackedScene).instantiate()
	marker.scale = Vector3.ONE * 0.6
	marker.position.y = 0.25
	root.add_child(marker)
	var lamp := MeshInstance3D.new()
	lamp.name = "Lamp"
	var bulb := SphereMesh.new()
	bulb.radius = 0.14
	bulb.height = 0.28
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.4, 1.0, 0.5)
	glow.disable_fog = true
	bulb.material = glow
	lamp.mesh = bulb
	lamp.position.y = 4.55
	root.add_child(lamp)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(0.4, 1.0, 0.5)
	light.light_energy = 3.0
	light.omni_range = 12.0
	light.position.y = 4.4
	root.add_child(light)
	return root


## The sunken ship: tilted, mostly under water, only the masts and one side stick out.
func _build_wreck() -> Node3D:
	var root := Node3D.new()
	var ship: Node3D = (load(Ship.MODEL) as PackedScene).instantiate()
	ship.scale = Vector3.ONE * Ship.MODEL_SCALE
	ship.position = Vector3(0, -3.2, 0)
	ship.rotation_degrees = Vector3(8, 90, 28)
	root.add_child(ship)
	var lantern := OmniLight3D.new()  # a lantern still burning on the wreck
	lantern.light_color = Color(1.0, 0.6, 0.3)
	lantern.light_energy = 1.4
	lantern.omni_range = 9.0
	lantern.position = Vector3(0.5, 1.2, 0)
	root.add_child(lantern)
	return root
