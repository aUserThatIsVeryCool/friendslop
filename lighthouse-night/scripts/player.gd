class_name Player
extends CharacterBody3D
## A lighthouse keeper.
##
## Every player controls their own keeper on their own computer (they are its
## "multiplayer authority"). The position is shared with everyone else through
## the MultiplayerSynchronizer in player.tscn, and smoothed on their screens.

const WALK_SPEED := 4.5
const SPRINT_SPEED := 7.0
const SWIM_SPEED := 2.4
const CLIMB_SPEED := 3.0
const CARRY_SPEED_FACTOR := 0.8
const JUMP_VELOCITY := 5.0
const MOUSE_SENSITIVITY := 0.0025
const SHOVE_RANGE := 2.6
const SHOVE_FORCE := 9.0
const SHOVE_COOLDOWN := 0.7
const YELL_COOLDOWN := 0.6
const INTERACT_COOLDOWN := 0.35
const PUSH_INTERVAL := 0.1
const PUSH_IMPULSE := 6.0

var peer_id := 1
var player_name := "Keeper"
var player_color := Color.GOLD
## Set by the game: how much the wind affects us (the "Sea Legs" upgrade lowers it).
var wind_resistance := 0.0

# Replicated from this keeper's owner to everyone else.
var sync_pos := Vector3.ZERO
var sync_yaw := 0.0
var sync_pitch := 0.0
var sync_climbing := false

## What we are carrying (our own view of it; the host has the final say).
var held_prop: Prop = null

var _stun := 0.0
var _shove_cooldown := 0.0
var _yell_cooldown := 0.0
var _interact_cooldown := 0.0
var _push_cooldown := 0.0
var _ladder_cooldown := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _hud: Hud
var _game: Node

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var body_mesh: MeshInstance3D = $Body
@onready var name_label: Label3D = $NameLabel
@onready var voice: AudioStreamPlayer3D = $Voice
@onready var ladder_sensor: Area3D = $LadderSensor


func _enter_tree() -> void:
	set_multiplayer_authority(peer_id)


func _ready() -> void:
	add_to_group("players")
	_hud = get_tree().get_first_node_in_group("hud")
	_game = get_tree().get_first_node_in_group("game")
	var coat := StandardMaterial3D.new()
	coat.albedo_color = player_color
	coat.roughness = 0.35  # shiny raincoat
	$Body.material_override = coat
	var hat := StandardMaterial3D.new()
	hat.albedo_color = player_color.darkened(0.25)
	hat.roughness = 0.4
	$HatBrim.material_override = hat
	$HatTop.material_override = hat
	name_label.text = player_name
	name_label.modulate = player_color.lightened(0.3)
	voice.stream = Sfx.get_sound("yell")
	voice.pitch_scale = 0.6 + fposmod(peer_id * 0.618034, 1.0) * 0.6
	global_position = sync_pos
	rotation.y = sync_yaw

	if is_local():
		camera.current = true
		ray.add_exception(self)
		name_label.hide()
		for mesh: MeshInstance3D in find_children("*", "MeshInstance3D"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		ray.enabled = false
		ladder_sensor.monitoring = false


func is_local() -> bool:
	return is_multiplayer_authority()


# --- Used by the host to place held props --------------------------------------------------

## For other players' keepers we use the latest received data (not the smoothed copy).
func get_eye_position() -> Vector3:
	if is_local():
		return head.global_position
	return sync_pos + Vector3.UP * head.position.y


func get_look_direction() -> Vector3:
	if is_local():
		return -head.global_basis.z
	return -(Basis(Vector3.UP, sync_yaw) * Basis(Vector3.RIGHT, sync_pitch)).z


func get_hold_point(item_radius: float) -> Vector3:
	var climbing := sync_climbing
	if climbing:
		# Carry things over your head on ladders, so they fit through the hatch.
		return get_eye_position() + Vector3.UP * (0.5 + item_radius)
	return get_eye_position() + get_look_direction() * (0.9 + item_radius) + Vector3.DOWN * 0.3


# --- Input ---------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not is_local():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		head.rotation.x = clampf(head.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -1.45, 1.45)
		return
	if event.is_action_released("grab"):
		_drop()
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if _hud == null or not _hud.blocks_input():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		return
	if not _can_act():
		return
	if event.is_action_pressed("grab"):
		_try_grab()
	elif event.is_action_pressed("throw"):
		_throw()
	elif event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("shove"):
		shove()
	elif event.is_action_pressed("yell"):
		_try_yell()
	elif event.is_action_pressed("rotate_left") and held_prop != null:
		held_prop.request_rotate.rpc_id(1, 1)
	elif event.is_action_pressed("rotate_right") and held_prop != null:
		held_prop.request_rotate.rpc_id(1, -1)


func _can_act() -> bool:
	# (The headless check lets automated tests drive a keeper without a mouse.)
	var mouse_ok := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless"
	return mouse_ok and (_hud == null or not _hud.blocks_input())


# --- Movement --------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not is_local():
		var t := 1.0 - exp(-18.0 * delta)
		global_position = global_position.lerp(sync_pos, t)
		rotation.y = lerp_angle(rotation.y, sync_yaw, t)
		head.rotation.x = lerp_angle(head.rotation.x, sync_pitch, t)
		return

	_stun -= delta
	_shove_cooldown -= delta
	_yell_cooldown -= delta
	_interact_cooldown -= delta
	_push_cooldown -= delta
	_ladder_cooldown -= delta
	if held_prop != null and not is_instance_valid(held_prop):
		held_prop = null

	var input_dir := Vector2.ZERO
	var sprinting := false
	var jump := false
	if _can_act() and _stun <= 0.0:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		sprinting = Input.is_action_pressed("sprint")
		jump = Input.is_action_just_pressed("jump")

	var ladder := _current_ladder()
	var water_y := Ocean.height(global_position.x, global_position.z)
	var swimming := global_position.y < water_y - 0.9
	var climbing := ladder != null and (input_dir.y != 0.0 or not is_on_floor())

	var speed := SPRINT_SPEED if sprinting else WALK_SPEED
	if swimming:
		speed = SWIM_SPEED
	if held_prop != null:
		speed *= CARRY_SPEED_FACTOR
	var wish := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized() * speed

	if climbing:
		_climb(ladder, input_dir)
		if jump:
			velocity = -transform.basis.z * -3.0 + Vector3.UP * 2.0
			_ladder_cooldown = 0.5
	elif swimming:
		# Float at the surface. You can only climb out where the ground slopes up (the cove).
		# The sea current helps carry you around the island toward the cove.
		velocity.y = lerpf(velocity.y, (water_y - 1.1 - global_position.y) * 3.0, 1.0 - exp(-4.0 * delta))
		var current := Vector3.ZERO
		if not Layout.in_cove(global_position):
			current = Layout.current_direction(global_position) * 0.7
		_steer(wish + current, 4.0, delta)
	else:
		if not is_on_floor():
			velocity.y -= _gravity * delta
		elif jump:
			velocity.y = JUMP_VELOCITY
		var accel := 12.0 if is_on_floor() else 2.5
		if _stun > 0.0:
			accel = 1.0  # shoved: slide around helplessly
		_steer(wish, accel, delta)

	# Storm wind pushes you around outside (only a little when you're down in the water).
	if _game != null and not Layout.is_sheltered(global_position) and not climbing:
		var wind_factor := 0.15 if swimming else 1.0
		velocity += _game.wind_force() * (1.0 - wind_resistance) * wind_factor * delta

	move_and_slide()

	if wish.length_squared() > 0.1:
		_push_props()
	if global_position.y < -20.0 or Layout.flat_distance(global_position) > 90.0:
		global_position = Layout.RESCUE_POINT
		velocity = Vector3.ZERO

	sync_pos = global_position
	sync_yaw = rotation.y
	sync_pitch = head.rotation.x
	sync_climbing = climbing
	_update_hint()


func _steer(wish: Vector3, accel: float, delta: float) -> void:
	var weight := 1.0 - exp(-accel * delta)
	velocity.x = lerpf(velocity.x, wish.x, weight)
	velocity.z = lerpf(velocity.z, wish.z, weight)


func _current_ladder() -> Area3D:
	if _ladder_cooldown > 0.0:
		return null
	for area in ladder_sensor.get_overlapping_areas():
		if area.is_in_group("ladders"):
			return area
	return null


## W climbs up, S climbs down, nothing = hang on. At the top you step off toward the floor.
func _climb(ladder: Area3D, input_dir: Vector2) -> void:
	velocity.y = -input_dir.y * CLIMB_SPEED
	var exit_point: Vector3 = ladder.get_meta("exit_point")
	var to_exit := exit_point - global_position
	to_exit.y = 0.0
	if global_position.y > exit_point.y + 0.05 and input_dir.y < 0.0:
		velocity.x = to_exit.normalized().x * 2.5
		velocity.z = to_exit.normalized().z * 2.5
	else:
		# Stay centered on the ladder so you fit through the hatch.
		var to_center := ladder.global_position - global_position
		velocity.x = clampf(to_center.x * 4.0, -2.0, 2.0)
		velocity.z = clampf(to_center.z * 4.0, -2.0, 2.0)


func _push_props() -> void:
	if _push_cooldown > 0.0:
		return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var prop := collision.get_collider() as Prop
		if prop == null or prop == held_prop:
			continue
		var direction := -collision.get_normal()
		direction.y = 0.0
		if direction.length_squared() < 0.1:
			continue
		prop.request_push.rpc_id(1, direction.normalized() * PUSH_IMPULSE)
		_push_cooldown = PUSH_INTERVAL
		return


# --- Grabbing, using, throwing ----------------------------------------------------------------------

func _try_grab() -> void:
	var prop := ray.get_collider() as Prop
	if prop == null:
		return
	_drop()
	held_prop = prop
	add_collision_exception_with(prop)
	prop.request_grab.rpc_id(1)


func _drop() -> void:
	if held_prop == null:
		return
	var prop := held_prop
	held_prop = null
	if is_instance_valid(prop):
		prop.request_release.rpc_id(1)
		_forget_prop_later(prop)


func _throw() -> void:
	if held_prop == null:
		return
	var prop := held_prop
	held_prop = null
	if is_instance_valid(prop):
		prop.request_throw.rpc_id(1)
		_forget_prop_later(prop)


func _forget_prop_later(prop: Prop) -> void:
	await get_tree().create_timer(0.6).timeout
	if is_instance_valid(prop) and prop != held_prop:
		remove_collision_exception_with(prop)


## The host tells us we lost our grip (walked away, item poured into the lamp, ...).
@rpc("any_peer", "call_local", "reliable")
func server_dropped_item() -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	if held_prop != null:
		var prop := held_prop
		held_prop = null
		if is_instance_valid(prop):
			_forget_prop_later(prop)


## E: use whatever station we're looking at (or standing next to).
func interact() -> void:
	if _interact_cooldown > 0.0 or _game == null:
		return
	var station := _station_in_reach()
	if station.is_empty():
		return
	_interact_cooldown = INTERACT_COOLDOWN
	_game.request_interact.rpc_id(1, station)


func _station_in_reach() -> String:
	var target := ray.get_collider()
	if target != null and target.has_meta("station"):
		return target.get_meta("station")
	if global_position.distance_to(Layout.LAMP_POS) < 2.6:
		return "lamp"
	if global_position.distance_to(Layout.HORN_POS) < 2.2:
		return "horn"
	return ""


# --- Shoving keepers and whacking creatures -----------------------------------------------------------

func shove() -> void:
	if _shove_cooldown > 0.0:
		return
	var target := ray.get_collider()
	if target == null or target.global_position.distance_to(global_position) > SHOVE_RANGE:
		return
	var direction := -head.global_basis.z
	direction.y = 0.0
	direction = direction.normalized()
	if target is Player:
		_shove_cooldown = SHOVE_COOLDOWN
		target.receive_shove.rpc(direction * SHOVE_FORCE + Vector3.UP * 3.5)
	elif target is Brineling:
		_shove_cooldown = SHOVE_COOLDOWN
		target.request_hit.rpc_id(1, direction)


@rpc("any_peer", "call_local", "reliable")
func receive_shove(impulse: Vector3) -> void:
	Sfx.play_at(global_position + Vector3.UP, "oof", voice.pitch_scale)
	_squash()
	if is_local():
		velocity = impulse.limit_length(15.0)
		_stun = 0.5
		_drop()


func _try_yell() -> void:
	if _yell_cooldown > 0.0:
		return
	_yell_cooldown = YELL_COOLDOWN
	yell.rpc()


@rpc("authority", "call_local", "unreliable")
func yell() -> void:
	voice.play()
	_squash()


func _squash() -> void:
	var tween := create_tween()
	tween.tween_property(body_mesh, "scale", Vector3(1.15, 0.85, 1.15), 0.07)
	tween.tween_property(body_mesh, "scale", Vector3.ONE, 0.18)


# --- HUD hint ------------------------------------------------------------------------------------------

func _update_hint() -> void:
	if _hud == null:
		return
	var text := ""
	var station := _station_in_reach()
	if station == "lamp" and _game != null:
		text = _game.lamp_hint(held_prop)
	elif station == "horn":
		text = "[E] Sound the fog horn"
	elif held_prop != null:
		text = "Carrying %s (%d/%d keepers)   [RMB] Throw" % [
			held_prop.display_name, held_prop.holder_count, held_prop.keepers_needed()]
		if held_prop.fuel > 0.0:
			text += "   Bring it to the lamp!"
		elif held_prop.value > 0:
			text += "   Bring it to the storage room!"
	else:
		var target := ray.get_collider()
		if target is Prop:
			var prop := target as Prop
			text = "[LMB] Grab %s   %d kg" % [prop.display_name, roundi(prop.mass)]
			if prop.fuel > 0.0:
				text += "   (lamp oil +%d)" % roundi(prop.fuel)
			if prop.value > 0:
				text += "   (salvage $%d)" % prop.value
			if prop.keepers_needed() > 1:
				text += "   needs %d keepers" % prop.keepers_needed()
		elif target is Brineling and target.global_position.distance_to(global_position) <= SHOVE_RANGE:
			text = "[F] Whack it!"
		elif target is Player and target.global_position.distance_to(global_position) <= SHOVE_RANGE:
			text = "[F] Shove %s" % target.player_name
	if _current_ladder() != null:
		text = "[W/S] Climb the ladder" if text.is_empty() else text
	_hud.set_hint(text)
