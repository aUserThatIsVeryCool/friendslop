class_name Gull
extends CharacterBody3D
## A seagull that steals oil cans left outside the tower and drops them far out at sea.
## (The sea current slowly brings them back... or someone rows out to get them.)
##
## Scare it off: yell near it, whack it or hit it with something you throw.
## Model: "Eagle" from Quaternius' Animal Pack Vol. 2 (CC0), repainted as a gull. See CREDITS.md.

enum State { ARRIVE, HUNT, SWOOP, ESCAPE, CIRCLE, LEAVE }

const MODEL := "res://assets/models/gull/gull.glb"
const FLY_SPEED := 9.0
const SWOOP_SPEED := 8.0
const CARRY_SPEED := 4.6
const DROP_DISTANCE := 40.0
const GONE_DISTANCE := 75.0
const SCARE_RANGE := 8.0
const HIT_RANGE := 3.4

# Replicated from the host.
var sync_pos := Vector3.ZERO
var sync_yaw := 0.0
var state := State.ARRIVE

# Host only.
var _target: Prop = null
var _carrying: Prop = null
var _timer := 0.0
var _circle_angle := 0.0
var _call_timer := 2.0
var _hit_cooldown := 0.0

var _anim: AnimationPlayer
var _model: Node3D


func _ready() -> void:
	add_to_group("creatures")
	add_to_group("gulls")
	global_position = sync_pos
	rotation.y = sync_yaw
	_model = build_model()
	$Model.add_child(_model)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	_anim.play("Flying")
	_anim.speed_scale = randf_range(0.9, 1.2)


## The gull's 3D model with a looping flap (also used by the harmless dawn gulls).
static func build_model() -> Node3D:
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	model.scale = Vector3.ONE * 0.13
	model.rotation_degrees.y = 180.0
	for player: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		for anim_name in player.get_animation_list():
			player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	return model


## Where a stolen can hangs (under its feet).
func carry_point() -> Vector3:
	return global_position + Vector3.DOWN * 0.55


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_think(delta)
		sync_pos = global_position
		sync_yaw = rotation.y
	else:
		var t := 1.0 - exp(-10.0 * delta)
		global_position = global_position.lerp(sync_pos, t)
		rotation.y = lerp_angle(rotation.y, sync_yaw, t)
	# Glide (slow flaps) when cruising, flap hard when climbing away with a can.
	var flap := 1.0
	match state:
		State.ESCAPE:
			flap = 1.8
		State.CIRCLE:
			flap = 0.6
	_anim.speed_scale = lerpf(_anim.speed_scale, flap, 1.0 - exp(-3.0 * delta))
	_model.rotation.z = lerp_angle(_model.rotation.z, sin(Time.get_ticks_msec() / 700.0 + sync_pos.x) * 0.25, 0.1)


# --- Host -------------------------------------------------------------------------------------

func _think(delta: float) -> void:
	_timer += delta
	_hit_cooldown -= delta
	_call_timer -= delta
	if _call_timer <= 0.0:
		_call_timer = randf_range(2.5, 6.0)
		_play_fx.rpc("gull")
	var pos := global_position
	match state:
		State.ARRIVE:
			var goal := Vector3(0, Layout.TOWER_TOP_Y + 10.0, 0)  # (above the lightning rod)
			_fly_toward(goal, FLY_SPEED, delta)
			if Layout.flat_distance(global_position) < 26.0:
				state = State.HUNT
		State.HUNT:
			_target = _pick_target()
			if _target != null:
				state = State.SWOOP
				_play_fx.rpc("gull")
			else:
				state = State.CIRCLE
				_timer = 0.0
		State.CIRCLE:
			_circle_angle += delta * 0.5
			var goal := Vector3(sin(_circle_angle) * 11.0, 15.0 + sin(_circle_angle * 2.0), cos(_circle_angle) * 11.0)
			_fly_toward(goal, FLY_SPEED * 0.8, delta)
			if fmod(_timer, 2.0) < delta:
				_target = _pick_target()
				if _target != null:
					state = State.SWOOP
			if _timer > 16.0:
				state = State.LEAVE
		State.SWOOP:
			if not _target_still_good(_target):
				_target = null
				state = State.HUNT
			else:
				_fly_toward(_target.global_position + Vector3.UP * 0.6, SWOOP_SPEED, delta)
				if global_position.distance_to(_target.global_position + Vector3.UP * 0.6) < 0.7:
					_grab(_target)
		State.ESCAPE:
			if _carrying == null or not is_instance_valid(_carrying):
				_carrying = null
				state = State.LEAVE
			else:
				var out := Vector3(pos.x, 0, pos.z).normalized()
				if out == Vector3.ZERO:
					out = Vector3.FORWARD
				_fly_toward(pos + out * 10.0 + Vector3.UP * (10.0 - pos.y) * 0.5, CARRY_SPEED, delta)
				if Layout.flat_distance(global_position) > DROP_DISTANCE:
					_drop()
					state = State.LEAVE
		State.LEAVE:
			var away := Vector3(pos.x, 0, pos.z).normalized()
			if away == Vector3.ZERO:
				away = Vector3.BACK
			_fly_toward(pos + away * 10.0 + Vector3.UP * 3.0, FLY_SPEED, delta)
			if Layout.flat_distance(global_position) > GONE_DISTANCE:
				queue_free()
	_check_thrown_props()


func _fly_toward(goal: Vector3, speed: float, delta: float) -> void:
	var offset := goal - global_position
	var step := offset.limit_length(speed * delta)
	global_position += step
	if Vector2(offset.x, offset.z).length() > 0.2:
		rotation.y = lerp_angle(rotation.y, atan2(-offset.x, -offset.z), 1.0 - exp(-4.0 * delta))


## Oil cans lying outside (or floating), not held, not already taken by another gull.
func _pick_target() -> Prop:
	var best: Prop = null
	var best_distance := INF
	var taken: Array = []
	for gull: Gull in get_tree().get_nodes_in_group("gulls"):
		if gull != self and gull._target != null:
			taken.append(gull._target)
	for prop: Prop in get_tree().get_nodes_in_group("props"):
		if prop in taken or not _target_still_good(prop):
			continue
		var distance := prop.global_position.distance_to(global_position)
		if distance < best_distance:
			best = prop
			best_distance = distance
	return best


func _target_still_good(prop: Prop) -> bool:
	return prop != null and is_instance_valid(prop) and not prop.is_queued_for_deletion() \
		and prop.fuel > 0.0 and prop.mass < 20.0 and prop.holder_count == 0 and prop.boat_slot < 0 \
		and prop.carrier == null and not Layout.is_sheltered(prop.global_position) \
		and Layout.flat_distance(prop.global_position) < 45.0


func _grab(prop: Prop) -> void:
	_carrying = prop
	_target = null
	prop.anchored = false
	prop.carrier = self
	state = State.ESCAPE
	_play_fx.rpc("gull")
	Network.system_message("A seagull grabbed an oil can!")


func _drop() -> void:
	if _carrying != null and is_instance_valid(_carrying):
		_carrying.carrier = null
	_carrying = null


## The prop tells us a keeper snatched it back.
func lose_prop() -> void:
	_carrying = null
	scare()


## Host: a yell, a whack or a thrown thing. Drops what it carries and flies off.
func scare() -> void:
	if state == State.LEAVE:
		return
	_drop()
	_target = null
	state = State.LEAVE
	_play_fx.rpc("gull_scared")


## [F] from a keeper.
@rpc("any_peer", "call_local", "reliable")
func request_hit(_direction: Vector3) -> void:
	if not multiplayer.is_server() or _hit_cooldown > 0.0:
		return
	var game := get_tree().get_first_node_in_group("game")
	var player: Player = game.get_player(Network.sender_id()) if game != null else null
	if player == null or player.global_position.distance_to(global_position) > HIT_RANGE:
		return
	_hit_cooldown = 0.3
	game.tally(player.peer_id, "whacks")
	scare()


func _check_thrown_props() -> void:
	for prop: Prop in get_tree().get_nodes_in_group("props"):
		if prop == _carrying or prop.holder_count > 0 or prop.linear_velocity.length() < 5.0:
			continue
		if prop.global_position.distance_to(global_position) < prop.radius + 0.8:
			scare()
			return


@rpc("authority", "call_local", "unreliable")
func _play_fx(sound: String) -> void:
	Sfx.play_at(global_position, sound, randf_range(0.9, 1.15), -2.0, 60.0)
