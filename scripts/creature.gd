class_name Brineling
extends CharacterBody3D
## A Brine Crab: climbs the rocks and the tower to smash the lamp glass.
## Model: "Crab - Low Poly Animated" from OpenGameArt (CC0), see CREDITS.md.
##
## The host decides everything it does (a simple "state machine", see State below).
## Everyone else only sees its position and state, smoothed.
##
## How to beat them:
##  - The lamp beam scares them while they swim or walk (they stop and back off).
##  - Whack them with [F] or hit them with a thrown item. 3 hits and they're gone.
##  - Knock them off the tower: they fall, take damage and have to start climbing again.

enum State { SWIM, CLIMB_ROCK, WALK, CLIMB_TOWER, ATTACK, FALL, FLINCH }

const SWIM_SPEED := 2.2
const WALK_SPEED := 2.0  # the island is big: keep the walk to the tower about as long as before
const CLIMB_SPEED := 2.2  # the tower is tall: same here
const MAX_HP := 3
const ATTACK_INTERVAL := 1.4
const SWIPE_RANGE := 1.4
const SWIPE_COOLDOWN := 2.0
const HIT_RANGE := 3.4
## How far from the tower wall it hangs while climbing.
const WALL_GAP := 0.35
const GALLERY_STAND_RADIUS := (Layout.GLASS_RADIUS + Layout.GALLERY_RADIUS) * 0.5

# Replicated from the host.
var sync_pos := Vector3.ZERO
var sync_yaw := 0.0
var state := State.SWIM

var hp := MAX_HP
## Which side of the island it comes from (radians around the island, 0 = the cove side).
var approach_angle := 0.0

# Host only.
var _timer := 0.0
var _attack_timer := 0.0
var _swipe_timer := 0.0
var _hit_cooldown := 0.0
var _beam_cooldown := 0.0
var _fall_velocity := Vector3.ZERO
var _after_flinch := State.SWIM
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var body_mesh: Node3D = $Model
@onready var _anim: AnimationPlayer = $Model/Crab/AnimationPlayer
var _shown_anim := ""


func _ready() -> void:
	add_to_group("creatures")
	add_to_group("crabs")
	global_position = sync_pos
	rotation.y = sync_yaw
	_dress_crab()


## Makes the crab readable at night (a little glow and a rim) and gives it glowing eyes.
func _dress_crab() -> void:
	dress_crab($Model/Crab, Color(0.35, 0.08, 0.05), 0.6)


## Also used for the giant crab (boss.gd) and the hermit crab.
static func dress_crab(crab: Node3D, glow: Color, glow_energy: float) -> AnimationPlayer:
	var anim: AnimationPlayer = crab.find_children("*", "AnimationPlayer", true, false)[0]
	for anim_name in anim.get_animation_list():
		anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	var mesh: MeshInstance3D = crab.find_children("*", "MeshInstance3D", true, false)[0]
	var skin := (mesh.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	skin.roughness = 0.35
	skin.rim_enabled = true
	skin.rim = 0.7
	skin.rim_tint = 0.6
	skin.emission_enabled = true
	skin.emission = glow
	skin.emission_energy_multiplier = glow_energy
	mesh.material_override = skin
	var eye_material := StandardMaterial3D.new()
	eye_material.albedo_color = Color(0.7, 1.0, 0.4)
	eye_material.emission_enabled = true
	eye_material.emission = Color(0.6, 1.0, 0.3)
	eye_material.emission_energy_multiplier = 5.0
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.1
	eye_mesh.height = 0.2
	eye_mesh.material = eye_material
	var skeleton: Skeleton3D = crab.find_children("*", "Skeleton3D", true, false)[0]
	for bone_name in ["left eye", "right eye"]:
		var attachment := BoneAttachment3D.new()
		attachment.bone_name = bone_name
		skeleton.add_child(attachment)
		var eye := MeshInstance3D.new()
		eye.mesh = eye_mesh
		eye.position = Vector3(0, 0.12, 0)
		attachment.add_child(eye)
	return anim


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_think(delta)
		sync_pos = global_position
		sync_yaw = rotation.y
	else:
		var t := 1.0 - exp(-12.0 * delta)
		global_position = global_position.lerp(sync_pos, t)
		rotation.y = lerp_angle(rotation.y, sync_yaw, t)
	_animate(delta)


# --- Host: behaviour -----------------------------------------------------------------------------

func _think(delta: float) -> void:
	_timer += delta
	_attack_timer -= delta
	_swipe_timer -= delta
	_hit_cooldown -= delta
	_beam_cooldown -= delta
	var game := _game()
	var pos := global_position
	var radius := Layout.flat_distance(pos)
	var outward := Vector3(sin(approach_angle), 0, cos(approach_angle))

	# The lamp beam scares creatures that are swimming or walking.
	if game != null and _beam_cooldown <= 0.0 and state in [State.SWIM, State.WALK] and game.is_in_beam(pos):
		_beam_cooldown = 2.5
		_flinch(1.6)
		_play_fx.rpc("screech")

	match state:
		State.SWIM:
			var target_radius := Layout.shore_radius(approach_angle) + 0.4
			var next := Layout.swim_step(pos, approach_angle, target_radius, SWIM_SPEED * delta)
			_face(next - pos if next.distance_to(pos) > 0.001 else -outward)
			pos = next
			pos.y = Ocean.height(pos.x, pos.z) - 0.25
			if Layout.arrived_at_shore(pos, approach_angle, target_radius):
				_face(-outward)
				state = State.CLIMB_ROCK
		State.CLIMB_ROCK:
			pos.y += CLIMB_SPEED * 1.3 * delta
			_face(-outward)
			var landing := Layout.shore_point(approach_angle, 0.4)
			if pos.y >= landing.y + 0.3:
				pos = landing + Vector3.UP * 0.3
				state = State.WALK
		State.WALK:
			var stop_radius := Layout.TOWER_RADIUS_BOTTOM + WALL_GAP
			pos -= outward * minf(WALK_SPEED * delta, maxf(radius - stop_radius, 0.0))
			pos.y = maxf(Layout.ground_y(pos), Layout.cove_ramp_y(99.0)) + 0.3 + absf(sin(_timer * 9.0)) * 0.08
			_face(-outward)
			_try_swipe()
			if radius <= stop_radius + 0.05:
				state = State.CLIMB_TOWER
		State.CLIMB_TOWER:
			pos.y += CLIMB_SPEED * delta
			# Swing out around the gallery floor near the top, then over the railing.
			var wall_radius := Layout.tower_radius(pos.y) + WALL_GAP
			if pos.y > Layout.TOWER_TOP_Y - 0.9:
				wall_radius = Layout.GALLERY_RADIUS + 0.35
			pos = _on_ring(move_toward(radius, wall_radius, 2.0 * delta), pos.y)
			_face(-outward)
			if pos.y >= Layout.TOWER_TOP_Y + 0.7:
				state = State.ATTACK
		State.ATTACK:
			pos = _on_ring(move_toward(radius, GALLERY_STAND_RADIUS, 1.5 * delta), Layout.TOWER_TOP_Y + 0.3)
			_face(-outward)
			_try_swipe()
			if _attack_timer <= 0.0 and radius <= GALLERY_STAND_RADIUS + 0.1:
				_attack_timer = ATTACK_INTERVAL
				if game != null:
					game.damage_glass(1.0)
				_play_fx.rpc("hammer")
		State.FALL:
			_fall_velocity.y -= _gravity * delta
			pos += _fall_velocity * delta
			var ground := Layout.ground_y(pos)
			var water := Ocean.height(pos.x, pos.z)
			if pos.y <= ground + 0.3:
				_land(pos)
				pos = global_position
			elif pos.y <= water - 0.25 and ground == -INF:
				_splash_down(pos)
				pos = global_position
		State.FLINCH:
			# Back off a little, then carry on.
			if Layout.ground_y(pos) == -INF:
				pos += outward * SWIM_SPEED * 0.8 * delta
				pos.y = Ocean.height(pos.x, pos.z) - 0.25
			else:
				var back := pos + outward * WALK_SPEED * 0.8 * delta
				if Layout.is_on_island(back) and Layout.flat_distance(back) < Layout.shore_radius(approach_angle) - 0.4:
					pos = back
			if _timer >= 0.0:
				state = _after_flinch
	if is_queued_for_deletion():
		return
	global_position = pos
	_check_thrown_props()


## Point at a given distance from the center, on our side of the island.
func _on_ring(radius: float, y: float) -> Vector3:
	return Vector3(sin(approach_angle) * radius, y, cos(approach_angle) * radius)


func _face(direction: Vector3) -> void:
	rotation.y = atan2(-direction.x, -direction.z)


func _flinch(duration: float) -> void:
	if state == State.FLINCH:
		return
	_after_flinch = State.SWIM if state == State.SWIM else State.WALK
	state = State.FLINCH
	_timer = -duration


func _knock_off(direction: Vector3) -> void:
	direction.y = 0.0
	var outward := Vector3(sin(approach_angle), 0, cos(approach_angle))
	if direction.dot(outward) < 0.2:
		direction = outward
	_fall_velocity = direction.normalized() * 4.5 + Vector3.UP * 3.0
	state = State.FALL


func _land(pos: Vector3) -> void:
	var start := Layout.clear_start(pos)  # (not through the cottage or the fog signal house)
	approach_angle = start[0]
	pos = start[1]
	global_position = Vector3(pos.x, Layout.ground_y(pos) + 0.3, pos.z)
	_play_fx.rpc("thud")
	if _fall_height_damage():
		return
	state = State.WALK
	_flinch(1.5)


func _splash_down(pos: Vector3) -> void:
	approach_angle = Layout.clear_approach(atan2(pos.x, pos.z))
	global_position = Vector3(pos.x, Ocean.height(pos.x, pos.z) - 0.25, pos.z)
	_play_fx.rpc("splash")
	state = State.SWIM
	_flinch(1.0)


## Falling off the tower hurts.
func _fall_height_damage() -> bool:
	return _take_damage(1)


func _try_swipe() -> void:
	if _swipe_timer > 0.0:
		return
	for player: Player in get_tree().get_nodes_in_group("players"):
		var offset := player.global_position - global_position
		if offset.length() < SWIPE_RANGE:
			_swipe_timer = SWIPE_COOLDOWN
			offset.y = 0.0
			var push := offset.normalized() * 6.0 + Vector3.UP * 3.0
			player.receive_shove.rpc(push)
			_play_fx.rpc("screech")
			return


## Thrown things hurt.
func _check_thrown_props() -> void:
	if _hit_cooldown > 0.0:
		return
	for prop: Prop in get_tree().get_nodes_in_group("props"):
		if prop.holder_count > 0 or prop.linear_velocity.length() < 5.0:
			continue
		if prop.global_position.distance_to(global_position + Vector3.UP * 0.3) < prop.radius + 0.6:
			_hit(prop.linear_velocity.normalized())
			prop.linear_velocity *= -0.3
			return


## [F] from a keeper.
@rpc("any_peer", "call_local", "reliable")
func request_hit(direction: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var game := _game()
	var player: Player = game.get_player(Network.sender_id()) if game != null else null
	if player == null or player.global_position.distance_to(global_position) > HIT_RANGE:
		return
	if _hit_cooldown <= 0.0 and state != State.FALL:
		game.tally(player.peer_id, "whacks")
	_hit(direction)


func _hit(direction: Vector3) -> void:
	if _hit_cooldown > 0.0 or state == State.FALL:
		return
	_hit_cooldown = 0.3
	_play_fx.rpc("creature_hurt")
	if _take_damage(1):
		return
	match state:
		State.CLIMB_TOWER, State.ATTACK, State.CLIMB_ROCK:
			_knock_off(direction)
		_:
			_flinch(1.2)


## Returns true when it died.
func _take_damage(amount: int) -> bool:
	hp -= amount
	if hp > 0:
		return false
	_play_fx.rpc("pop")
	var game := _game()
	if game != null:
		game.creature_defeated(self)
	queue_free()
	return true


# --- Everyone: looks -------------------------------------------------------------------------------

func _animate(delta: float) -> void:
	var wiggle := sin(Time.get_ticks_msec() / 1000.0 * 10.0)
	var anim_name := "walk"
	var speed := 1.0
	match state:
		State.CLIMB_TOWER, State.CLIMB_ROCK:
			body_mesh.rotation.x = lerpf(body_mesh.rotation.x, -1.2, 1.0 - exp(-8.0 * delta))
			body_mesh.position.y = 0.3 + wiggle * 0.04
			speed = 1.4
		State.FALL:
			body_mesh.rotation.x += delta * 9.0
			speed = 2.5
		State.SWIM:
			body_mesh.rotation.x = lerpf(body_mesh.rotation.x, 0.0, 1.0 - exp(-8.0 * delta))
			body_mesh.position.y = wiggle * 0.03
			speed = 0.7
		State.ATTACK:
			body_mesh.rotation.x = lerpf(body_mesh.rotation.x, 0.0, 1.0 - exp(-8.0 * delta))
			body_mesh.position.y = 0.0
			speed = 2.2
		State.FLINCH:
			anim_name = "idle"
			speed = 3.0
		_:
			body_mesh.rotation.x = lerpf(body_mesh.rotation.x, 0.0, 1.0 - exp(-8.0 * delta))
			body_mesh.position.y = 0.0
	if anim_name != _shown_anim:
		_shown_anim = anim_name
		_anim.play(anim_name, 0.15)
	_anim.speed_scale = speed
	var squish := wiggle * (0.08 if state == State.ATTACK else 0.03)
	body_mesh.scale = Vector3(1.0 + squish, 1.0 - squish, 1.0)


@rpc("authority", "call_local", "unreliable")
func _play_fx(sound: String) -> void:
	Sfx.play_at(global_position, sound, randf_range(0.9, 1.15))


func _game() -> Node:
	return get_tree().get_first_node_in_group("game")
