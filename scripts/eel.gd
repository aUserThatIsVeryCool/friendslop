class_name Eel
extends CharacterBody3D
## A big eel that lurks in the water by the jetty and the cove.
## When a keeper comes close to the water (on the jetty, the cove ramp, swimming or in the rowboat),
## it rises (bubbles and glowing eyes: you have a moment to step back!), then lunges and knocks
## the keeper into the sea. Whack it [F] while it's up to scare it off; three whacks and it leaves.
##
## The body is made from code: a chain of segments that follows the head's path.

enum State { LURK, RISE, LUNGE, DIVE }

const RISE_TIME := 1.4
const LUNGE_TIME := 0.45
const DIVE_TIME := 1.0
const NOTICE_RANGE := 6.5
const STRIKE_RANGE := 1.8
const HIT_RANGE := 3.6
const SEGMENTS := 16
const SEGMENT_GAP := 0.2

# Replicated from the host.
var sync_pos := Vector3.ZERO
var state := State.LURK
## Where it lives (set when spawned).
var home := Vector3.ZERO

# Host only.
var _timer := 0.0
var _cooldown := 3.0
var _look_timer := 0.0
var _target: Player = null
var _rise_point := Vector3.ZERO
var _lunge_from := Vector3.ZERO
var _struck := false
var _hits := 0
var _lurk_angle := 0.0
var _leaving := false

var _trail: Array[Vector3] = []
var _segments: Array[MeshInstance3D] = []
var _head: MeshInstance3D
var _eye_material: StandardMaterial3D
var _bubbles: CPUParticles3D


func _ready() -> void:
	add_to_group("creatures")
	add_to_group("eels")
	global_position = sync_pos
	_lurk_angle = randf() * TAU
	_build_body()


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_think(delta)
		sync_pos = global_position
	else:
		global_position = global_position.lerp(sync_pos, 1.0 - exp(-14.0 * delta))
	_update_body(delta)


# --- Host --------------------------------------------------------------------------------------

func _think(delta: float) -> void:
	_timer += delta
	_cooldown -= delta
	var sea := Ocean.height(global_position.x, global_position.z)
	match state:
		State.LURK:
			_lurk_angle += delta * 0.6
			var goal := home + Vector3(sin(_lurk_angle) * 2.2, 0, cos(_lurk_angle) * 2.2)
			goal.y = Ocean.height(goal.x, goal.z) - 1.5
			_move_toward(goal, 2.0, delta)
			_look_timer -= delta
			if _look_timer <= 0.0 and _cooldown <= 0.0 and not _leaving:
				_look_timer = 0.3
				_target = _find_target()
				if _target != null:
					_start(State.RISE)
					_play_fx.rpc("eel_hiss")
					_play_fx.rpc("bubbles")
		State.RISE:
			if not _target_ok():
				_start(State.DIVE)
				return
			var target_flat := Vector3(_target.global_position.x, 0, _target.global_position.z)
			var home_flat := Vector3(home.x, 0, home.z)
			var away := (home_flat - target_flat).normalized() if home_flat.distance_to(target_flat) > 0.1 else Vector3.RIGHT
			# Up out of the water like a sea serpent, close enough to whack (and to lunge).
			_rise_point = target_flat + away * 1.8
			_rise_point.y = Ocean.height(_rise_point.x, _rise_point.z) + 2.0
			_move_toward(_rise_point, 4.0, delta)
			if _timer >= RISE_TIME:
				_lunge_from = global_position
				_struck = false
				_start(State.LUNGE)
				_play_fx.rpc("eel_hiss")
		State.LUNGE:
			if not _target_ok():
				_start(State.DIVE)
				return
			var chest := _target.global_position + Vector3.UP * 1.0
			var t := clampf(_timer / LUNGE_TIME, 0.0, 1.0)
			var reach := sin(t * PI)  # out and back
			global_position = _lunge_from.lerp(chest, reach * 0.95)
			if not _struck and t > 0.35 and global_position.distance_to(chest) < STRIKE_RANGE:
				_struck = true
				_strike(_target)
			if _timer >= LUNGE_TIME:
				_start(State.DIVE)
		State.DIVE:
			var goal := global_position
			goal.y = sea - 1.7
			_move_toward(goal, 3.0, delta)
			if _timer >= DIVE_TIME:
				if _leaving:
					queue_free()
					return
				_cooldown = randf_range(6.0, 8.0)
				_target = null
				_start(State.LURK)


func _start(new_state: State) -> void:
	state = new_state
	_timer = 0.0


func _move_toward(goal: Vector3, speed: float, delta: float) -> void:
	global_position += (goal - global_position).limit_length(speed * delta)


## Keepers close to the water near the eel's home.
func _find_target() -> Player:
	var boat: Rowboat = get_tree().get_first_node_in_group("boat")
	var best: Player = null
	var best_distance := NOTICE_RANGE
	for player: Player in get_tree().get_nodes_in_group("players"):
		var pos := player.global_position
		var near_water := Layout.on_jetty(pos) or (Layout.in_cove(pos) and pos.y < 1.6) \
			or pos.y < Ocean.height(pos.x, pos.z) - 0.6 or (boat != null and boat.seat_of(player.peer_id) >= 0)
		if not near_water:
			continue
		var distance := Vector2(pos.x - global_position.x, pos.z - global_position.z).length()
		if distance < best_distance and Vector2(pos.x - home.x, pos.z - home.z).length() < 10.0:
			best = player
			best_distance = distance
	return best


func _target_ok() -> bool:
	return _target != null and is_instance_valid(_target) \
		and _target.global_position.distance_to(global_position) < NOTICE_RANGE + 3.0


## Knock the keeper into the sea (out of the boat too).
func _strike(player: Player) -> void:
	var boat: Rowboat = get_tree().get_first_node_in_group("boat")
	if boat != null and boat.seat_of(player.peer_id) >= 0:
		boat.kick_out(player.peer_id)
	var push := Vector3(home.x - player.global_position.x, 0, home.z - player.global_position.z)
	push = push.normalized() if push.length() > 0.1 else Vector3.RIGHT
	player.receive_shove.rpc(push * 7.5 + Vector3.UP * 4.5)
	_play_fx.rpc("big_splash")


## [F] from a keeper: only works while it's up out of the water.
@rpc("any_peer", "call_local", "reliable")
func request_hit(_direction: Vector3) -> void:
	if not multiplayer.is_server() or state not in [State.RISE, State.LUNGE]:
		return
	var game := get_tree().get_first_node_in_group("game")
	var player: Player = game.get_player(Network.sender_id()) if game != null else null
	if player == null or player.global_position.distance_to(global_position) > HIT_RANGE:
		return
	game.tally(player.peer_id, "whacks")
	scare()


## Host: whacked (or hit by something thrown). Dives; after three hits it leaves for the night.
func scare() -> void:
	_hits += 1
	_cooldown = 15.0
	_play_fx.rpc("creature_hurt")
	if _hits >= 3:
		_leaving = true
		Network.system_message("The eel had enough and swam away.")
	_start(State.DIVE)


# --- Everyone: looks ----------------------------------------------------------------------------

func _build_body() -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.16, 0.2, 0.12)
	skin.roughness = 0.25
	skin.metallic_specular = 0.8
	skin.rim_enabled = true
	skin.rim = 0.5
	skin.emission_enabled = true
	skin.emission = Color(0.05, 0.12, 0.06)
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 12
	sphere.rings = 6
	sphere.material = skin
	for i in SEGMENTS:
		var segment := MeshInstance3D.new()
		segment.mesh = sphere
		segment.top_level = true
		add_child(segment)
		_segments.append(segment)
	_head = MeshInstance3D.new()
	_head.mesh = sphere
	_head.scale = Vector3(0.42, 0.36, 0.75)
	add_child(_head)
	_eye_material = StandardMaterial3D.new()
	_eye_material.albedo_color = Color(1.0, 0.85, 0.2)
	_eye_material.emission_enabled = true
	_eye_material.emission = Color(1.0, 0.8, 0.15)
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.06
	eye_mesh.height = 0.12
	eye_mesh.material = _eye_material
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.mesh = eye_mesh
		eye.position = Vector3(side * 0.15, 0.1, -0.22)
		_head.add_child(eye)
	_bubbles = CPUParticles3D.new()
	_bubbles.emitting = false
	_bubbles.amount = 24
	_bubbles.lifetime = 0.9
	_bubbles.direction = Vector3.UP
	_bubbles.spread = 25.0
	_bubbles.initial_velocity_min = 1.0
	_bubbles.initial_velocity_max = 2.2
	_bubbles.gravity = Vector3(0, 0.5, 0)
	_bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_bubbles.emission_sphere_radius = 0.6
	var bubble_mesh := SphereMesh.new()
	bubble_mesh.radius = 0.05
	bubble_mesh.height = 0.1
	var foam := StandardMaterial3D.new()
	foam.albedo_color = Color(0.85, 0.95, 1.0, 0.7)
	foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bubble_mesh.material = foam
	_bubbles.mesh = bubble_mesh
	add_child(_bubbles)
	for i in SEGMENTS + 2:
		_trail.append(global_position + Vector3.DOWN * SEGMENT_GAP * i)


func _update_body(delta: float) -> void:
	var head_pos := global_position
	if head_pos.distance_to(_trail[0]) > 0.05:
		_trail.push_front(head_pos)
		if _trail.size() > SEGMENTS * 6:
			_trail.pop_back()
	# The head faces where it's going (up out of the water when it lunges).
	var forward := (head_pos - _trail[mini(3, _trail.size() - 1)])
	if forward.length() > 0.05:
		var direction := forward.normalized()
		var wanted := Basis.looking_at(direction, Vector3.UP if absf(direction.y) < 0.95 else Vector3.FORWARD)
		_head.global_basis = _head.global_basis.orthonormalized().slerp(wanted, 1.0 - exp(-10.0 * delta))
		_head.scale = Vector3(0.42, 0.36, 0.75)
	# Each segment sits further along the path the head took, getting thinner toward the tail.
	var distance_along := 0.0
	var index := 0
	for i in SEGMENTS:
		var wanted_distance := SEGMENT_GAP * (i + 1)
		while index < _trail.size() - 2 and distance_along + _trail[index].distance_to(_trail[index + 1]) < wanted_distance:
			distance_along += _trail[index].distance_to(_trail[index + 1])
			index += 1
		var a := _trail[mini(index, _trail.size() - 1)]
		var b := _trail[mini(index + 1, _trail.size() - 1)]
		var part := clampf((wanted_distance - distance_along) / maxf(a.distance_to(b), 0.001), 0.0, 1.0)
		var pos := a.lerp(b, part)
		var thickness := lerpf(0.62, 0.18, float(i) / SEGMENTS)
		_segments[i].global_position = pos
		var along := (a - b)
		if along.length() > 0.01:
			_segments[i].look_at(pos + along, Vector3.UP if absf(along.normalized().y) < 0.95 else Vector3.FORWARD)
		_segments[i].scale = Vector3(thickness, thickness, thickness * 1.6)
	var up := state in [State.RISE, State.LUNGE]
	_eye_material.emission_energy_multiplier = lerpf(_eye_material.emission_energy_multiplier, 6.0 if up else 0.3, 1.0 - exp(-6.0 * delta))
	_bubbles.emitting = state == State.RISE
	_bubbles.global_position = Vector3(head_pos.x, Ocean.height(head_pos.x, head_pos.z) - 0.3, head_pos.z)


@rpc("authority", "call_local", "unreliable")
func _play_fx(sound: String) -> void:
	Sfx.play_at(global_position, sound, randf_range(0.85, 1.05), 0.0, 35.0)
