class_name Boss
extends CharacterBody3D
## THE GIANT CRAB: the boss of the last night of the season.
##
## It wades out of the sea, climbs the tower and hangs over the gallery railing, smashing the
## lamp glass with its claws and slamming keepers back. Whack it [F] together to fill the push
## meter: when it's full the crab is shoved off the tower and falls into the sea. It comes back
## (a bit faster) until it has been pushed off three times. One keeper can do it, but it takes
## the whole crew to do it quickly. Throwing heavy things at it helps too.

enum State { SWIM, CLIMB_ROCK, WALK, CLIMB_TOWER, ATTACK, FALL, BEATEN }

const KNOCKOFFS_TO_WIN := 3
const SWIM_SPEED := 2.4
const WALK_SPEED := 1.6
const CLIMB_SPEED := 1.15
const HIT_RANGE := 6.0
const PUSH_DECAY := 0.6
const SMASH_INTERVAL := 2.4
const SMASH_DAMAGE := 2.5
const SLAM_RANGE := 6.5
## How far from the tower it hangs while climbing and attacking (it's big).
const WALL_GAP := 1.3
## How fast it keeps rolling outward after hitting the island on the way down.
const TUMBLE_SPEED := 5.0
const ATTACK_RADIUS := Layout.GALLERY_RADIUS + 1.5

# Replicated from the host.
var sync_pos := Vector3.ZERO
var sync_yaw := 0.0
var state := State.SWIM
var push := 0.0
var push_goal := 4.0
var knockoffs := 0

## Which side it comes from (radians around the island, 0 = the cove side).
var approach_angle := 0.0

# Host only.
var _smash_timer := 3.0
var _smashes := 0
var _roar_timer := 0.0
var _hit_cooldown := 0.0
var _walk_slam_cooldown := 0.0
var _fall_velocity := Vector3.ZERO
var _bounce_cooldown := 0.0
var _sink := 0.0

var _anim: AnimationPlayer
@onready var body_mesh: Node3D = $Model


func _ready() -> void:
	add_to_group("creatures")
	add_to_group("boss")
	global_position = sync_pos
	rotation.y = sync_yaw
	_anim = Brineling.dress_crab($Model/Crab, Color(0.55, 0.06, 0.03), 1.2)
	_anim.play("walk")


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_think(delta)
		sync_pos = global_position
		sync_yaw = rotation.y
	else:
		var t := 1.0 - exp(-8.0 * delta)
		global_position = global_position.lerp(sync_pos, t)
		rotation.y = lerp_angle(rotation.y, sync_yaw, t)
	_animate(delta)


func speed_factor() -> float:
	return 1.0 + 0.2 * knockoffs


# --- Host ------------------------------------------------------------------------------------------

func _think(delta: float) -> void:
	_hit_cooldown -= delta
	_roar_timer -= delta
	_bounce_cooldown -= delta
	push = maxf(0.0, push - PUSH_DECAY * delta)
	push_goal = 4.0 + 1.5 * maxi(Network.players.size() - 1, 0)
	var pos := global_position
	var radius := Layout.flat_distance(pos)
	var outward := Vector3(sin(approach_angle), 0, cos(approach_angle))
	var speed := speed_factor()
	match state:
		State.SWIM:
			var target_radius := Layout.shore_radius(approach_angle) + 1.2
			var next := Layout.swim_step(pos, approach_angle, target_radius, SWIM_SPEED * speed * delta)
			_face(next - pos if next.distance_to(pos) > 0.001 else -outward)
			pos = next
			pos.y = Ocean.height(pos.x, pos.z) - 0.5
			if Layout.arrived_at_shore(pos, approach_angle, target_radius):
				_face(-outward)
				state = State.CLIMB_ROCK
		State.CLIMB_ROCK:
			pos.y += CLIMB_SPEED * 2.0 * speed * delta
			_face(-outward)
			var landing := Layout.shore_point(approach_angle, 1.0)
			if pos.y >= landing.y:
				pos = landing
				state = State.WALK
				_roar()
		State.WALK:
			var stop_radius := Layout.TOWER_RADIUS_BOTTOM + WALL_GAP
			pos -= outward * minf(WALK_SPEED * speed * delta, maxf(radius - stop_radius, 0.0))
			pos.y = maxf(Layout.ground_y(pos), Layout.cove_ramp_y(99.0))
			_face(-outward)
			_walk_slam_cooldown -= delta
			if _walk_slam_cooldown <= 0.0:
				_walk_slam_cooldown = 1.5
				_slam_nearby(3.2, 4.0)
			if radius <= stop_radius + 0.05:
				state = State.CLIMB_TOWER
		State.CLIMB_TOWER:
			pos.y += CLIMB_SPEED * speed * delta
			var wall_radius := Layout.tower_radius(pos.y) + WALL_GAP
			if pos.y > Layout.TOWER_TOP_Y - 2.5:
				wall_radius = ATTACK_RADIUS
			pos = _on_ring(move_toward(radius, wall_radius, 2.0 * delta), pos.y)
			_face(-outward)
			if pos.y >= Layout.TOWER_TOP_Y - 0.6:
				state = State.ATTACK
				push = 0.0
				_smash_timer = 2.0
				_roar()
				var game := _game()
				if game != null:
					game.boss_reached_top()
		State.ATTACK:
			pos = _on_ring(ATTACK_RADIUS, Layout.TOWER_TOP_Y - 0.6)
			_face(-outward)
			_smash_timer -= delta
			if _smash_timer <= 0.0:
				_smash_timer = SMASH_INTERVAL / speed
				_smashes += 1
				var game := _game()
				if game != null:
					game.damage_glass(SMASH_DAMAGE)
				_play_fx.rpc("boss_slam", 0.8)
				if _smashes % 3 == 0:
					_slam_nearby(SLAM_RANGE, 7.0)
					_roar()
			if _roar_timer <= 0.0:
				_roar()
		State.FALL:
			_fall_velocity.y -= 9.8 * delta
			pos += _fall_velocity * delta
			_face(-outward)
			var water := Ocean.height(pos.x, pos.z)
			var ground := Layout.ground_y(pos)
			if pos.y <= water - 0.5 and ground < water - 0.5:
				_splash_down(pos)
				pos = global_position
			elif pos.y <= ground:
				# It hit the island: it bounces and tumbles on, over the edge and into the sea.
				pos.y = ground
				var away := Vector3(pos.x, 0, pos.z).normalized()
				var flat := Vector3(_fall_velocity.x, 0, _fall_velocity.z)
				flat = away * maxf(flat.dot(away), TUMBLE_SPEED)
				_fall_velocity = flat + Vector3.UP * maxf(-_fall_velocity.y * 0.3, 1.2)
				if _bounce_cooldown <= 0.0:
					_bounce_cooldown = 0.35
					_play_fx.rpc("thud", 0.7)
		State.BEATEN:
			_sink += delta
			pos.y -= delta * 1.5
			if _sink > 4.0:
				queue_free()
				return
	global_position = pos
	_check_thrown_props()


func _on_ring(radius: float, y: float) -> Vector3:
	return Vector3(sin(approach_angle) * radius, y, cos(approach_angle) * radius)


func _face(direction: Vector3) -> void:
	rotation.y = atan2(-direction.x, -direction.z)


func _roar() -> void:
	_roar_timer = randf_range(8.0, 12.0)
	_play_fx.rpc("boss_roar", 0.55)


## Knocks keepers near it back (away from the crab).
func _slam_nearby(slam_range: float, strength: float) -> void:
	for player: Player in get_tree().get_nodes_in_group("players"):
		var offset := player.global_position - global_position
		offset.y = 0.0
		if offset.length() < slam_range:
			var away := offset.normalized() if offset.length() > 0.1 else -Vector3(sin(approach_angle), 0, cos(approach_angle))
			player.receive_shove.rpc(away * strength + Vector3.UP * 3.0)


## [F] from a keeper: fills the push meter while it hangs on the tower.
@rpc("any_peer", "call_local", "reliable")
func request_hit(_direction: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var game := _game()
	var player: Player = game.get_player(Network.sender_id()) if game != null else null
	if player == null or player.global_position.distance_to(global_position) > HIT_RANGE:
		return
	game.tally(player.peer_id, "whacks")
	_add_push(1.0)


func _add_push(amount: float) -> void:
	if state != State.ATTACK:
		return
	push += amount
	_play_fx.rpc("creature_hurt", 0.5)
	if push >= push_goal:
		_pushed_off()


func _pushed_off() -> void:
	push = 0.0
	knockoffs += 1
	state = State.FALL
	var outward := Vector3(sin(approach_angle), 0, cos(approach_angle))
	_fall_velocity = outward * 6.5 + Vector3.UP * 3.5
	_play_fx.rpc("boss_roar", 0.45)
	var game := _game()
	if game != null:
		game.boss_pushed_off(knockoffs, KNOCKOFFS_TO_WIN)


func _splash_down(pos: Vector3) -> void:
	global_position = Vector3(pos.x, Ocean.height(pos.x, pos.z) - 0.5, pos.z)
	_play_fx.rpc("big_splash", 0.6)
	if knockoffs >= KNOCKOFFS_TO_WIN:
		state = State.BEATEN
		var game := _game()
		if game != null:
			game.boss_defeated()
		return
	# Swim out a little and come back from wherever it landed (but not through a building).
	approach_angle = Layout.clear_approach(atan2(pos.x, pos.z))
	state = State.SWIM


## Thrown things: help push it off the top, or knock it down the wall while it climbs.
func _check_thrown_props() -> void:
	if _hit_cooldown > 0.0:
		return
	for prop: Prop in get_tree().get_nodes_in_group("props"):
		if prop.holder_count > 0 or prop.linear_velocity.length() < 5.0:
			continue
		if prop.global_position.distance_to(global_position + Vector3.UP * 0.6) < prop.radius + 2.0:
			_hit_cooldown = 0.5
			prop.linear_velocity *= -0.3
			if state == State.ATTACK:
				_add_push(clampf(prop.mass / 10.0, 1.0, 4.0))
			elif state == State.CLIMB_TOWER:
				global_position.y = maxf(Layout.GROUND_Y + 0.5, global_position.y - 1.5)
				_play_fx.rpc("creature_hurt", 0.5)
			return


# --- Everyone: looks ----------------------------------------------------------------------------------

func _animate(delta: float) -> void:
	var t := 1.0 - exp(-6.0 * delta)
	var pitch := 0.0
	var speed := 0.8
	match state:
		State.CLIMB_TOWER, State.CLIMB_ROCK:
			pitch = -1.3
			speed = 1.2
		State.ATTACK:
			pitch = -0.75
			speed = 2.2
		State.FALL:
			pitch = body_mesh.rotation.x + delta * 4.0
			speed = 3.0
		State.BEATEN:
			speed = 0.3
	body_mesh.rotation.x = lerp_angle(body_mesh.rotation.x, pitch, t) if state != State.FALL else pitch
	_anim.speed_scale = speed


@rpc("authority", "call_local", "unreliable")
func _play_fx(sound: String, pitch: float) -> void:
	Sfx.play_at(global_position, sound, pitch * randf_range(0.95, 1.05), 6.0, 90.0)


func _game() -> Node:
	return get_tree().get_first_node_in_group("game")
