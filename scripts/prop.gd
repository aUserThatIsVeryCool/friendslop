class_name Prop
extends RigidBody3D
## Something you can pick up and (hopefully) put into the truck.
##
## The host runs the real physics for every prop. Everyone else sees a smoothed
## copy and sends requests ("I grab this", "I throw this") to the host.

## How hard one goblin can pull, in newtons. ~450 N lifts about 40 kg.
const HOLD_FORCE_PER_GOBLIN := 450.0
const HOLD_STIFFNESS := 110.0
const HOLD_DAMPING := 19.0
## Max acceleration while held, so light things don't go flying.
const MAX_HOLD_ACCEL := 120.0
## A fragile item breaks a bit when its speed changes by more than this in one tick (m/s).
const BREAK_SPEED := 6.5
## Value left after each hit: undamaged, 1 hit, 2 hits, broken.
const DAMAGE_STEPS := [1.0, 0.6, 0.3, 0.0]

var kind := ""
var display_name := ""
var fragile := false
var squeaky := false
var base_value := 0
## Rough size of the item (used for how far in front of you it floats).
var radius := 0.5

# Replicated from the host (see the MultiplayerSynchronizer in prop.tscn).
# They are only sent when they change, so props lying still cost no bandwidth.
var sync_pos := Vector3.ZERO
var sync_rot := Quaternion.IDENTITY
var value := 0
var damage := 0
var holder_count := 0

var _holders: Array[int] = []  # host only: peer ids of everyone holding this
var _last_target := Vector3.ZERO
var _last_target_valid := false
var _last_velocity := Vector3.ZERO
var _impact_cooldown := 0.0
var _materials: Array[StandardMaterial3D] = []
var _colors: Array[Color] = []
var _shown_damage := 0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


## Builds the item's looks and collision from the item database (see items.gd).
func setup(p_kind: String) -> void:
	kind = p_kind
	var def := Items.get_def(kind)
	display_name = def["name"]
	mass = def["mass"]
	base_value = def["value"]
	value = base_value
	fragile = def["fragile"]
	squeaky = def["squeaky"]
	radius = 0.2
	for part: Dictionary in def["parts"]:
		_add_part(part)


func _ready() -> void:
	add_to_group("props")
	if not multiplayer.is_server():
		# Clients don't simulate: they just follow what the host says.
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
	position = sync_pos
	quaternion = sync_rot


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_impact_cooldown -= delta
		if not _holders.is_empty():
			_apply_hold_forces(delta)
		_check_impacts()
		sync_pos = position
		sync_rot = quaternion
	else:
		var t := 1.0 - exp(-25.0 * delta)
		position = position.lerp(sync_pos, t)
		quaternion = quaternion.slerp(sync_rot.normalized(), t)
	if damage != _shown_damage:
		_show_damage()


func goblins_needed() -> int:
	return maxi(1, ceili(mass * _gravity * 1.15 / HOLD_FORCE_PER_GOBLIN))


func is_broken() -> bool:
	return damage >= DAMAGE_STEPS.size() - 1


# --- Requests from players (always run on the host) -------------------------------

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
	_last_target_valid = false
	add_collision_exception_with(player)
	sleeping = false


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
	_impact_cooldown = 0.15


## Walking into a prop nudges it.
@rpc("any_peer", "call_local", "unreliable")
func request_push(impulse: Vector3) -> void:
	if multiplayer.is_server() and Network.sender_id() not in _holders:
		apply_central_impulse(impulse.limit_length(8.0))


## Mouse wheel while holding: spin the item (useful for getting couches through doors).
@rpc("any_peer", "call_local", "reliable")
func request_rotate(direction: int) -> void:
	if multiplayer.is_server() and Network.sender_id() in _holders:
		angular_velocity.y += clampi(direction, -1, 1) * 1.6


## Host only: let go for a player (e.g. they disconnected or walked too far away).
func force_release(id: int) -> void:
	_release(id, true)


## Host only: put the prop somewhere else (used when something falls off the map).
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


# --- Host-side physics --------------------------------------------------------------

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
	# How fast the hold point itself is moving, so the item keeps up when you walk.
	var target_velocity := Vector3.ZERO
	if _last_target_valid:
		target_velocity = ((target - _last_target) / delta).limit_length(15.0)
	_last_target = target
	_last_target_valid = true
	# A spring pulling the item toward the hold point, plus cancelling gravity.
	# The pull is capped by how many goblins are holding it, so heavy things need a team.
	var accel := (target - global_position) * HOLD_STIFFNESS + (target_velocity - linear_velocity) * HOLD_DAMPING
	var force := (accel + Vector3.UP * _gravity) * mass
	force = force.limit_length(minf(HOLD_FORCE_PER_GOBLIN * count, mass * MAX_HOLD_ACCEL))
	apply_central_force(force)
	angular_velocity = angular_velocity.lerp(Vector3.ZERO, 1.0 - exp(-5.0 * delta))
	sleeping = false


func _check_impacts() -> void:
	var change := (linear_velocity - _last_velocity).length()
	_last_velocity = linear_velocity
	if _impact_cooldown > 0.0:
		return
	if not _holders.is_empty():
		change -= 2.0  # being yanked around by goblins isn't an impact
	if squeaky and change > 2.5:
		_impact_cooldown = 0.25
		_play_fx.rpc("squeak")
	elif fragile and change > BREAK_SPEED and not is_broken():
		_impact_cooldown = 0.4
		damage += 1
		value = int(base_value * DAMAGE_STEPS[damage])
		_play_fx.rpc("crash")
	elif change > 5.0:
		_impact_cooldown = 0.2
		_play_fx.rpc("thud")


@rpc("authority", "call_local", "unreliable")
func _play_fx(sound: String) -> void:
	Sfx.play_at(global_position, sound, randf_range(0.9, 1.1))


# --- Looks ------------------------------------------------------------------------------

func _add_part(part: Dictionary) -> void:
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

	var material := StandardMaterial3D.new()
	material.albedo_color = part["color"]
	material.roughness = 0.75
	if part.get("glow", false):
		material.emission_enabled = true
		material.emission = part["color"]
		material.emission_energy_multiplier = 1.5
	mesh.material = material
	_materials.append(material)
	_colors.append(part["color"])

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


func _show_damage() -> void:
	_shown_damage = damage
	for i in _materials.size():
		var c := _colors[i].darkened(0.22 * damage)
		if is_broken():
			c = c.lerp(Color(0.3, 0.3, 0.3), 0.5)
		_materials[i].albedo_color = c


func _get_player(id: int) -> Player:
	var game := get_tree().get_first_node_in_group("game")
	return game.get_player(id) if game != null else null
