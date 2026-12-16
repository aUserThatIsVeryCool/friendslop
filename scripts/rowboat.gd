class_name Rowboat
extends Node3D
## The rowboat: one keeper rows, up to two ride along, and it carries up to 4 items.
##
## Row out to supply buoys and wrecks while the others keep the lamp running.
##  - [E] next to the boat: get in. The first keeper in rows (W/S forward/back, A/D turn).
##  - Drop or throw things into the boat to load them. Seated keepers haul floating things
##    aboard with [E]. Grab cargo to take it out again.
##  - [E] or [Space] in the boat: get out (onto the jetty or the cove ramp if you're close).
##
## The host moves the boat (the rower sends their keys). Every computer places the keepers
## and the cargo in the boat itself, so nothing lags behind the boat.

const SEATS := [Vector3(0, -0.15, 0.2), Vector3(0, -0.15, -1.15), Vector3(0, -0.15, 1.3)]
const CARGO := [Vector3(-0.32, -0.02, -0.4), Vector3(0.32, -0.02, -0.4), Vector3(-0.32, -0.02, 0.78), Vector3(0.32, -0.02, 0.78)]
const MAX_SPEED := 5.5
const ACCEL := 3.2
const TURN_RATE := 1.35
const BOARD_RANGE := 3.6
const HAUL_RANGE := 3.6
const MAX_DISTANCE := 70.0
const MOORED_YAW := PI  # bow pointing out to sea (+Z)

# Replicated from the host.
var sync_pos := Layout.MOORING
var sync_yaw := MOORED_YAW
## Who sits where: [rower, bow passenger, stern passenger] (0 = empty).
var seats := PackedInt32Array([0, 0, 0])
## How hard the rower is pulling (-1..1), for the oars.
var stroke := 0.0

# Host only.
var _velocity := Vector3.ZERO
var _yaw_speed := 0.0
var _input := Vector2.ZERO  # x = forward, y = turn
var _input_time := 0.0
var _empty_time := 0.0
var _cargo_timer := 0.0

var body: AnimatableBody3D
var _model: Node3D
var _oars: Array[Node3D] = []
var _oar_phase := 0.0
var _last_splash := 0.0
var _lantern: OmniLight3D


func _ready() -> void:
	add_to_group("boat")
	body = $Body
	body.set_meta("station", "boat")
	_model = Node3D.new()
	add_child(_model)
	BoatModel.build(_model, _oars)
	_lantern = _model.get_node("Lantern/Light")
	global_position = sync_pos
	rotation.y = sync_yaw


func seat_of(peer_id: int) -> int:
	for i in seats.size():
		if seats[i] == peer_id:
			return i
	return -1


func free_seats() -> int:
	return seats.count(0)


func cargo_count() -> int:
	var count := 0
	for prop: Prop in get_tree().get_nodes_in_group("props"):
		if prop.boat_slot >= 0:
			count += 1
	return count


## Where a keeper in a seat stands (on every computer, from the boat as it is drawn here).
func seat_transform(seat: int) -> Transform3D:
	return _model.global_transform * Transform3D(Basis.IDENTITY, SEATS[seat])


func slot_transform(slot: int) -> Transform3D:
	return _model.global_transform * Transform3D(Basis(Vector3.UP, 0.15 * (slot % 2 * 2 - 1)), CARGO[slot])


func heading() -> Vector3:
	return -global_basis.z


## Where you end up when you climb out: ashore if the boat is by the jetty or the cove, else in the water.
func landing_point() -> Vector3:
	var flat := Vector2(global_position.x, global_position.z)
	if flat.distance_to(Vector2(Layout.JETTY_LANDING.x, Layout.JETTY_LANDING.z)) < 4.5:
		return Layout.JETTY_LANDING
	if flat.distance_to(Vector2(0.0, 18.0)) < 4.5:  # the mouth of the cove
		return Layout.COVE_LANDING
	var side := global_basis.x * 1.7
	return global_position + side + Vector3.DOWN * 0.6


# --- Requests from keepers (run on the host) --------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_board() -> void:
	if not multiplayer.is_server():
		return
	var id := Network.sender_id()
	var player := _player(id)
	if player == null or seat_of(id) >= 0 or player.global_position.distance_to(global_position) > BOARD_RANGE + 1.0:
		return
	for i in seats.size():
		if seats[i] == 0:
			_set_seat(i, id)
			_play_fx.rpc("thud")
			return


@rpc("any_peer", "call_local", "reliable")
func request_leave() -> void:
	if multiplayer.is_server():
		free_seat(Network.sender_id())


## The rower's keys, many times a second.
@rpc("any_peer", "call_local", "unreliable_ordered")
func send_input(forward: float, turn: float) -> void:
	if multiplayer.is_server() and seats[0] == Network.sender_id():
		_input = Vector2(clampf(forward, -1.0, 1.0), clampf(turn, -1.0, 1.0))
		_input_time = 0.3


## [E] from a keeper in the boat: pull the nearest floating thing aboard.
@rpc("any_peer", "call_local", "reliable")
func request_haul() -> void:
	if not multiplayer.is_server() or seat_of(Network.sender_id()) < 0:
		return
	var prop := nearest_haulable()
	if prop != null:
		_load(prop)


func nearest_haulable() -> Prop:
	var best: Prop = null
	var best_distance := HAUL_RANGE
	for prop: Prop in get_tree().get_nodes_in_group("props"):
		if prop.boat_slot >= 0 or prop.is_queued_for_deletion() or prop is Hermit:
			continue
		var distance := prop.global_position.distance_to(global_position)
		if distance < best_distance:
			best = prop
			best_distance = distance
	return best


## Host: someone left the boat (or got knocked out of it).
func free_seat(peer_id: int) -> void:
	var seat := seat_of(peer_id)
	if seat < 0:
		return
	_set_seat(seat, 0)
	if seat == 0:
		_input = Vector2.ZERO
		# A passenger takes over the oars.
		for i in range(1, seats.size()):
			if seats[i] != 0:
				_set_seat(0, seats[i])
				_set_seat(i, 0)
				break


## (A new array each time, so the change is noticed and sent to everyone.)
func _set_seat(seat: int, peer_id: int) -> void:
	var changed := seats.duplicate()
	changed[seat] = peer_id
	seats = changed


## Host: an eel or a wave knocked a keeper out.
func kick_out(peer_id: int) -> void:
	free_seat(peer_id)


## Host: a rogue wave shoves the boat.
func push(impulse: Vector3) -> void:
	_velocity += Vector3(impulse.x, 0, impulse.z)


## Host: back to the mooring (new season).
func reset() -> void:
	seats = PackedInt32Array([0, 0, 0])
	_velocity = Vector3.ZERO
	_yaw_speed = 0.0
	global_position = Layout.MOORING
	rotation.y = MOORED_YAW


# --- Host: moving ---------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_drive(delta)
		sync_pos = global_position
		sync_yaw = rotation.y
	else:
		var t := 1.0 - exp(-10.0 * delta)
		global_position = global_position.lerp(sync_pos, t)
		rotation.y = lerp_angle(rotation.y, sync_yaw, t)
	_animate(delta)


func _drive(delta: float) -> void:
	for i in seats.size():
		if seats[i] != 0 and _player(seats[i]) == null:
			free_seat(seats[i])
	_input_time -= delta
	if _input_time <= 0.0 or seats[0] == 0:
		_input = Vector2.ZERO
	stroke = _input.x if absf(_input.x) > 0.05 else absf(_input.y) * 0.6
	var game := get_tree().get_first_node_in_group("game")
	var speed_bonus: float = 1.0 + 0.25 * (game.level("fast_oars") if game != null else 0)

	var forward := heading()
	_velocity += forward * _input.x * ACCEL * speed_bonus * delta
	_yaw_speed = lerpf(_yaw_speed, -_input.y * TURN_RATE, 1.0 - exp(-4.0 * delta))
	# Water drag; a keel stops the boat from sliding sideways.
	var along := forward * _velocity.dot(forward)
	var sideways := _velocity - along
	_velocity = along * exp(-0.45 * delta) + sideways * exp(-2.5 * delta)
	_velocity = _velocity.limit_length(MAX_SPEED * speed_bonus)

	# Nobody in it for a while: the current brings it back to the cove.
	if seats.count(0) == seats.size():
		_empty_time += delta
	else:
		_empty_time = 0.0
	var to_mooring := Layout.MOORING - global_position
	to_mooring.y = 0.0
	if _empty_time > 30.0 and to_mooring.length() > 3.0:
		var drift := Layout.current_direction(global_position) if to_mooring.length() > 25.0 else to_mooring.normalized()
		_velocity = _velocity.lerp(drift * 1.6, 1.0 - exp(-0.5 * delta))
		_yaw_speed = angle_difference(rotation.y, atan2(-drift.x, -drift.z)) * 0.6
	elif _empty_time > 30.0:
		_velocity = _velocity.lerp(Vector3.ZERO, 1.0 - exp(-1.0 * delta))
		_yaw_speed = angle_difference(rotation.y, MOORED_YAW) * 0.5

	rotation.y = wrapf(rotation.y + _yaw_speed * delta, -PI, PI)
	var pos := global_position + _velocity * delta
	pos = _keep_off_land(pos)
	pos.y = Ocean.height(pos.x, pos.z)
	global_position = pos

	_cargo_timer -= delta
	if _cargo_timer <= 0.0:
		_cargo_timer = 0.25
		_pick_up_dropped_cargo()


## The boat can't go onto the island (only into the cove channel) or through the jetty.
func _keep_off_land(pos: Vector3) -> Vector3:
	var flat := Vector2(pos.x, pos.z)
	var in_channel := absf(pos.x) < 1.75 and pos.z > 17.6
	var keep_out := maxf(Layout.shore_radius(atan2(pos.x, pos.z)) + 1.5, 16.0)
	if flat.length() < keep_out and not in_channel:
		if pos.z > 13.0 and absf(pos.x) < 3.2:
			pos.x = clampf(pos.x, -1.75, 1.75)
			pos.z = maxf(pos.z, 17.6)
		else:
			flat = flat.normalized() * keep_out
			pos.x = flat.x
			pos.z = flat.y
		_velocity *= 0.3
	if absf(pos.x - Layout.JETTY_CENTER.x) < 1.6 and pos.z < Layout.JETTY_CENTER.z + Layout.JETTY_HALF_SIZE.y + 1.4:
		pos.x = Layout.JETTY_CENTER.x + signf(pos.x - Layout.JETTY_CENTER.x + 0.001) * 1.6
		_velocity.x = 0.0
	flat = Vector2(pos.x, pos.z)
	if flat.length() > MAX_DISTANCE:
		flat = flat.normalized() * MAX_DISTANCE
		pos.x = flat.x
		pos.z = flat.y
	return pos


## Things dropped or thrown into the boat become cargo.
func _pick_up_dropped_cargo() -> void:
	for prop: Prop in get_tree().get_nodes_in_group("props"):
		if prop.boat_slot >= 0 or prop.holder_count > 0 or prop is Hermit or prop.is_queued_for_deletion():
			continue
		var local := global_transform.affine_inverse() * prop.global_position
		if absf(local.x) < 0.75 and absf(local.z) < 1.9 and local.y > -0.4 and local.y < 1.2:
			_load(prop)


func _load(prop: Prop) -> void:
	var used: Array[int] = []
	for other: Prop in get_tree().get_nodes_in_group("props"):
		if other.boat_slot >= 0:
			used.append(other.boat_slot)
	for slot in CARGO.size():
		if slot not in used:
			prop.load_into_boat(slot)
			_play_fx.rpc("thud")
			return


# --- Everyone: looks ----------------------------------------------------------------------------

func _animate(delta: float) -> void:
	# Ride the waves: tilt with the water under the bow, stern and sides.
	var p := global_position
	var forward := heading()
	var right := global_basis.x
	var bow := Ocean.height(p.x + forward.x * 1.6, p.z + forward.z * 1.6)
	var stern := Ocean.height(p.x - forward.x * 1.6, p.z - forward.z * 1.6)
	var port := Ocean.height(p.x - right.x * 0.7, p.z - right.z * 0.7)
	var starboard := Ocean.height(p.x + right.x * 0.7, p.z + right.z * 0.7)
	var t := 1.0 - exp(-5.0 * delta)
	_model.rotation.x = lerp_angle(_model.rotation.x, clampf(atan2(bow - stern, 3.2), -0.35, 0.35), t)
	_model.rotation.z = lerp_angle(_model.rotation.z, clampf(atan2(port - starboard, 1.4), -0.3, 0.3), t)
	body.global_transform = _model.global_transform
	# Oars: a rowing stroke while the rower pulls, resting otherwise.
	var rowing := absf(stroke) > 0.05
	if rowing:
		_oar_phase += delta * 5.0 * signf(stroke if stroke != 0.0 else 1.0)
		var dip := cos(_oar_phase)
		if dip < -0.95 and Time.get_ticks_msec() / 1000.0 - _last_splash > 0.6:
			_last_splash = Time.get_ticks_msec() / 1000.0
			Sfx.play_at(global_position, "row", randf_range(0.9, 1.1), -4.0, 25.0)
	for i in _oars.size():
		var oar := _oars[i]
		var side := -1.0 if i == 0 else 1.0
		var swing := sin(_oar_phase) * 0.55 if rowing else 0.0
		var lift := cos(_oar_phase) * 0.18 if rowing else 0.12
		oar.rotation = Vector3(0, side * swing, side * (-0.25 - lift))
	_lantern.light_energy = 1.8 + sin(Time.get_ticks_msec() * 0.011) * 0.15


@rpc("authority", "call_local", "unreliable")
func _play_fx(sound: String) -> void:
	Sfx.play_at(global_position, sound, randf_range(0.9, 1.1), -2.0, 30.0)


func _player(id: int) -> Player:
	var game := get_tree().get_first_node_in_group("game")
	return game.get_player(id) if game != null else null
