class_name Prop
extends RigidBody3D
## Something you can pick up: oil for the lamp, salvage worth money, or a bucket.
##
## The host runs the real physics (including floating and the sea current).
## Everyone else sees a smoothed copy and sends requests ("I grab this") to the host.
##
## Things can also be:
##  - anchored at a supply buoy or a wreck (they stay out there until someone fetches them),
##  - cargo in the rowboat (then every computer places them in the boat itself, so they never lag behind),
##  - carried off by a seagull.

## How hard one keeper can pull, in newtons. ~450 N lifts about 40 kg.
const HOLD_FORCE_PER_KEEPER := 450.0
const HOLD_STIFFNESS := 110.0
const HOLD_DAMPING := 19.0
const MAX_HOLD_ACCEL := 120.0
const BUOYANCY := 1.8
const WATER_DRAG := 1.6
const CURRENT_ACCEL := 2.5
const WIND_FACTOR := 0.2

var kind := ""
var display_name := ""
var fuel := 0.0
var value := 0
## Rough size of the item (used for how far in front of you it floats).
var radius := 0.5

# Replicated from the host. Only sent when they change, so props lying still cost no bandwidth.
var sync_pos := Vector3.ZERO
var sync_rot := Quaternion.IDENTITY
var holder_count := 0
## Which cargo spot of the rowboat this is in (-1 = not in the boat).
var boat_slot := -1
## Buckets only: full of water?
var water := false

# Host only.
## Stays near anchor_point (at a buoy or wreck) until someone takes it.
var anchored := false
var anchor_point := Vector3.ZERO
var site_id := 0
## A seagull flying off with it.
var carrier: Node3D = null

var _holders: Array[int] = []  # host only: peer ids of everyone holding this
var last_holder := 0  # host only: who picked it up last (the season results credit them for salvage)
var _last_target := Vector3.ZERO
var _last_target_valid := false
var _last_velocity := Vector3.ZERO
var _sound_cooldown := 0.0
var _was_in_water := false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _water_mesh: MeshInstance3D
var _boat: Node3D
var _frozen_by_us := false


## Builds the item's looks and collision from the item list (see items.gd).
func setup(p_kind: String) -> void:
	kind = p_kind
	var def := Items.get_def(kind)
	display_name = def["name"]
	mass = def["mass"]
	value = def["value"]
	fuel = def["fuel"]
	radius = 0.2
	var model: Dictionary = def["model"]
	for part: Dictionary in def["parts"]:
		_add_part(part, model.is_empty())
	if not model.is_empty():
		var instance: Node3D = (load(model["path"]) as PackedScene).instantiate()
		instance.name = "Model"
		instance.scale = Vector3.ONE * float(model["scale"])
		instance.position = model["offset"]
		instance.rotation_degrees = model["rotation"]
		add_child(instance)
	if kind == "bucket":
		_add_bucket_water()


func _ready() -> void:
	add_to_group("props")
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	if not multiplayer.is_server():
		# Clients don't simulate: they just follow what the host says.
		freeze = true
	position = sync_pos
	quaternion = sync_rot
	_boat = get_tree().get_first_node_in_group("boat")


func _physics_process(delta: float) -> void:
	if _water_mesh != null:
		_water_mesh.visible = water
	if boat_slot >= 0 and _boat != null:
		# Cargo rides in the boat on every computer.
		global_transform = _boat.slot_transform(boat_slot)
		if multiplayer.is_server():
			_hold_still(true)
			sync_pos = position
			sync_rot = quaternion
		return
	if multiplayer.is_server():
		_sound_cooldown -= delta
		if carrier != null and is_instance_valid(carrier):
			_hold_still(true)
			global_position = carrier.carry_point()
		else:
			carrier = null
			_hold_still(false)
			if not _holders.is_empty():
				_apply_hold_forces(delta)
			_apply_sea_and_wind(delta)
			_check_impacts()
		sync_pos = position
		sync_rot = quaternion
	else:
		var t := 1.0 - exp(-25.0 * delta)
		position = position.lerp(sync_pos, t)
		quaternion = quaternion.slerp(sync_rot.normalized(), t)


## Host: freeze the physics while the boat or a gull carries this (and wake it up again after).
func _hold_still(still: bool) -> void:
	if still == _frozen_by_us:
		return
	_frozen_by_us = still
	freeze = still
	if not still:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		sleeping = false


func keepers_needed() -> int:
	return maxi(1, ceili(mass * _gravity * 1.15 / HOLD_FORCE_PER_KEEPER))


func is_held_by(peer_id: int) -> bool:
	return peer_id in _holders


# --- Requests from players (always run on the host) -----------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_grab() -> void:
	if not multiplayer.is_server():
		return
	var id := Network.sender_id()
	var player := _get_player(id)
	if player == null or id in _holders:
		return
	if player.get_eye_position().distance_to(global_position) > radius + 4.0:
		player.server_dropped_item.rpc_id(id)
		return
	_holders.append(id)
	holder_count = _holders.size()
	last_holder = id
	_last_target_valid = false
	add_collision_exception_with(player)
	sleeping = false
	# Taking it out of the boat, off a buoy, or out of a seagull's beak.
	if boat_slot >= 0:
		unload_from_boat()
	anchored = false
	if carrier != null and is_instance_valid(carrier):
		carrier.lose_prop()
	carrier = null
	_on_holders_changed()


@rpc("any_peer", "call_local", "reliable")
func request_release() -> void:
	if multiplayer.is_server():
		_release(Network.sender_id(), false)


@rpc("any_peer", "call_local", "reliable")
func request_throw() -> void:
	if not multiplayer.is_server():
		return
	var id := Network.sender_id()
	if id not in _holders:
		return
	var player := _get_player(id)
	_release(id, false)
	if player == null:
		return
	var direction := (player.get_look_direction() + Vector3.UP * 0.15).normalized()
	var speed := minf(14.0, 300.0 / mass)
	apply_central_impulse(direction * speed * mass)


## Walking into a prop nudges it.
@rpc("any_peer", "call_local", "unreliable")
func request_push(impulse: Vector3) -> void:
	if multiplayer.is_server() and Network.sender_id() not in _holders:
		apply_central_impulse(impulse.limit_length(8.0))


## Mouse wheel while holding: spin the item.
@rpc("any_peer", "call_local", "reliable")
func request_rotate(direction: int) -> void:
	if multiplayer.is_server() and Network.sender_id() in _holders:
		angular_velocity.y += clampi(direction, -1, 1) * 1.6


## Host only: let go for a player (they disconnected, walked away, or the item got used up).
func force_release(id: int) -> void:
	_release(id, true)


func release_everyone() -> void:
	for id in _holders.duplicate():
		_release(id, true)


## Host only: move the prop (used when something drifts too far away).
func teleport(pos: Vector3) -> void:
	global_position = pos
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func _release(id: int, tell_player: bool) -> void:
	if id not in _holders:
		return
	_holders.erase(id)
	holder_count = _holders.size()
	_last_target_valid = false
	var player := _get_player(id)
	if player != null:
		remove_collision_exception_with(player)
		if tell_player:
			player.server_dropped_item.rpc_id(id)
	_on_holders_changed()


## Host: someone grabbed or let go. (The hermit crab uses this.)
func _on_holders_changed() -> void:
	pass


## Host: put this into one of the rowboat's cargo spots.
func load_into_boat(slot: int) -> void:
	release_everyone()
	anchored = false
	carrier = null
	boat_slot = slot
	if _boat != null:
		add_collision_exception_with(_boat.body)


## Host: take it out of the boat (someone grabbed it).
func unload_from_boat() -> void:
	boat_slot = -1
	_hold_still(false)
	if _boat != null:
		var boat_body: PhysicsBody3D = _boat.body
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			if is_instance_valid(self) and is_instance_valid(boat_body) and boat_slot < 0:
				remove_collision_exception_with(boat_body))


# --- Host-side physics -------------------------------------------------------------------------

func _apply_hold_forces(delta: float) -> void:
	var target := Vector3.ZERO
	var count := 0
	for id in _holders.duplicate():
		var player := _get_player(id)
		if player == null:
			_release(id, false)
			continue
		var point := player.get_hold_point(radius)
		if point.distance_to(global_position) > radius + 3.0:
			_release(id, true)  # stuck or left behind: let go
			continue
		target += point
		count += 1
	if count == 0:
		return
	target /= count
	# How fast the hold point itself moves, so the item keeps up when you walk.
	var target_velocity := Vector3.ZERO
	if _last_target_valid:
		target_velocity = ((target - _last_target) / delta).limit_length(15.0)
	_last_target = target
	_last_target_valid = true
	# A spring toward the hold point plus cancelling gravity, capped by how many keepers hold it.
	var accel := (target - global_position) * HOLD_STIFFNESS + (target_velocity - linear_velocity) * HOLD_DAMPING
	var force := (accel + Vector3.UP * _gravity) * mass
	force = force.limit_length(minf(HOLD_FORCE_PER_KEEPER * count, mass * MAX_HOLD_ACCEL))
	apply_central_force(force)
	angular_velocity = angular_velocity.lerp(Vector3.ZERO, 1.0 - exp(-5.0 * delta))
	sleeping = false


## Floating, the sea current (it carries things into the cove) and the wind.
func _apply_sea_and_wind(delta: float) -> void:
	var water_y := Ocean.surface(global_position)
	var depth := water_y - (global_position.y - radius * 0.5)
	var submerged := clampf(depth / maxf(radius, 0.2), 0.0, 1.0)
	if submerged > 0.0:
		apply_central_force(Vector3.UP * mass * _gravity * BUOYANCY * submerged)
		linear_velocity = linear_velocity * (1.0 - minf(WATER_DRAG * delta * submerged, 0.5))
		angular_velocity = angular_velocity * (1.0 - minf(2.0 * delta * submerged, 0.5))
		if _holders.is_empty():
			if anchored:
				# Bob around the buoy (or wreck) instead of drifting away.
				var pull := anchor_point - global_position
				pull.y = 0.0
				var drift := linear_velocity
				drift.y = 0.0
				apply_central_force((pull.limit_length(3.0) * 2.0 - drift * 1.5) * mass * submerged)
			else:
				apply_central_force(Layout.current_direction(global_position) * CURRENT_ACCEL * mass * submerged)
		sleeping = false
		if kind == "bucket" and not water and submerged > 0.3:
			water = true
			_play_fx.rpc("fill")
	var in_water := submerged > 0.3
	if in_water and not _was_in_water and linear_velocity.y < -2.0 and _sound_cooldown <= 0.0:
		_sound_cooldown = 0.5
		_play_fx.rpc("splash")
	_was_in_water = in_water

	var game := _game()
	if game != null and _holders.is_empty() and submerged == 0.0 and not Layout.is_sheltered(global_position):
		var wind: Vector3 = game.wind_force()
		if wind.length_squared() > 1.0:
			apply_central_force(wind * mass * WIND_FACTOR)
			sleeping = false


func _check_impacts() -> void:
	var change := (linear_velocity - _last_velocity).length()
	_last_velocity = linear_velocity
	if _holders.is_empty() and change > 5.0 and _sound_cooldown <= 0.0:
		_sound_cooldown = 0.25
		_play_fx.rpc("thud")


@rpc("authority", "call_local", "unreliable")
func _play_fx(sound: String) -> void:
	Sfx.play_at(global_position, sound, randf_range(0.9, 1.1))


# --- Looks ------------------------------------------------------------------------------------------

## One shape of an item: collision if it's solid, and drawn if `visible` (items without a model).
func _add_part(part: Dictionary, visible_part: bool) -> void:
	if not part["solid"] and not visible_part:
		return
	var size: Vector3 = part["size"]
	var pos: Vector3 = part["pos"]
	var rot: Vector3 = part.get("rot", Vector3.ZERO)
	var xform := Transform3D(Basis.from_euler(rot * (PI / 180.0)), pos)
	var mesh: PrimitiveMesh
	var shape: Shape3D
	var mesh_xform := xform
	match part["shape"]:
		"box":
			mesh = BoxMesh.new()
			mesh.size = size
			shape = BoxShape3D.new()
			shape.size = size
		"cylinder":
			var taper: float = part.get("taper", 1.0)
			mesh = CylinderMesh.new()
			mesh.bottom_radius = size.x * 0.5
			mesh.top_radius = size.x * 0.5 * taper
			mesh.height = size.y
			shape = CylinderShape3D.new()
			shape.radius = size.x * 0.5 * maxf(1.0, taper)
			shape.height = size.y
		"sphere":
			mesh = SphereMesh.new()
			mesh.radius = size.x * 0.5
			mesh.height = size.y
			mesh_xform = xform.scaled_local(Vector3(1, 1, size.z / size.x))
			shape = SphereShape3D.new()
			shape.radius = minf(size.x, minf(size.y, size.z)) * 0.5

	if visible_part:
		var color: Color = part["color"]
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.7
		if color.a < 1.0:  # glass
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.roughness = 0.05
			material.metallic_specular = 1.0
		mesh.material = material
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = mesh
		mesh_instance.transform = mesh_xform
		add_child(mesh_instance)

	if part["solid"]:
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.transform = xform
		add_child(collision)
	radius = maxf(radius, pos.length() + size.length() * 0.5 * 0.8)


## A bucket shows its water.
func _add_bucket_water() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.25, 0.45, 0.55, 0.85)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.05
	var disc := CylinderMesh.new()
	disc.top_radius = 0.19
	disc.bottom_radius = 0.19
	disc.height = 0.02
	disc.radial_segments = 16
	disc.material = material
	_water_mesh = MeshInstance3D.new()
	_water_mesh.mesh = disc
	_water_mesh.position = Vector3(0, 0.07, 0)
	_water_mesh.visible = false
	add_child(_water_mesh)


func _game() -> Node:
	return get_tree().get_first_node_in_group("game")


func _get_player(id: int) -> Player:
	var game := _game()
	return game.get_player(id) if game != null else null
