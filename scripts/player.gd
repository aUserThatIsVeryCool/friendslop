class_name Player
extends CharacterBody3D
## A goblin mover.
##
## Every player controls their own goblin on their own computer (they are its
## "multiplayer authority"). The position is shared with everyone else through
## the MultiplayerSynchronizer in player.tscn, and smoothed on their screens.

const WALK_SPEED := 4.5
const SPRINT_SPEED := 7.5
const CARRY_SPEED_FACTOR := 0.8
const JUMP_VELOCITY := 5.0
const MOUSE_SENSITIVITY := 0.0025
const SHOVE_RANGE := 2.2
const SHOVE_FORCE := 9.0
const SHOVE_COOLDOWN := 0.8
const YELL_COOLDOWN := 0.6
const PUSH_INTERVAL := 0.1
const PUSH_IMPULSE := 6.0
const RESPAWN_POINT := Vector3(0, 1.5, -2)

var peer_id := 1
var player_name := "Goblin"
var player_color := Color.GREEN

# Replicated from this goblin's owner to everyone else.
var sync_pos := Vector3.ZERO
var sync_yaw := 0.0
var sync_pitch := 0.0

## What we are carrying (our own view of it; the host has the final say).
var held_prop: Prop = null

var _stun := 0.0
var _shove_cooldown := 0.0
var _yell_cooldown := 0.0
var _push_cooldown := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _hud: Hud

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var body_mesh: MeshInstance3D = $Body
@onready var name_label: Label3D = $NameLabel
@onready var voice: AudioStreamPlayer3D = $Voice


func _enter_tree() -> void:
	set_multiplayer_authority(peer_id)


func _ready() -> void:
	add_to_group("players")
	_hud = get_tree().get_first_node_in_group("hud")
	var material := StandardMaterial3D.new()
	material.albedo_color = player_color
	material.roughness = 0.6
	for part: MeshInstance3D in [$Body, $EarLeft, $EarRight]:
		part.material_override = material
	name_label.text = player_name
	name_label.modulate = player_color.lightened(0.3)
	voice.stream = Sfx.get_sound("yell")
	# Everyone gets their own voice pitch.
	voice.pitch_scale = 0.75 + fposmod(peer_id * 0.618034, 1.0) * 0.7
	global_position = sync_pos
	rotation.y = sync_yaw

	if is_local():
		camera.current = true
		ray.add_exception(self)
		name_label.hide()
		# Hide our own body from our camera, but keep its shadow.
		for mesh: MeshInstance3D in find_children("*", "MeshInstance3D"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		ray.enabled = false


func is_local() -> bool:
	return is_multiplayer_authority()


# --- Used by the host to place held props -----------------------------------------

## For other players' goblins we use the latest received data, not the smoothed
## copy, so held items react as fast as possible.
func get_eye_position() -> Vector3:
	if is_local():
		return head.global_position
	return sync_pos + Vector3.UP * head.position.y


func get_look_direction() -> Vector3:
	if is_local():
		return -head.global_basis.z
	return -(Basis(Vector3.UP, sync_yaw) * Basis(Vector3.RIGHT, sync_pitch)).z


func get_hold_point(item_radius: float) -> Vector3:
	return get_eye_position() + get_look_direction() * (0.9 + item_radius) + Vector3.DOWN * 0.3


# --- Input -----------------------------------------------------------------------------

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
	# Clicking into the window grabs the mouse again.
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
	elif event.is_action_pressed("shove"):
		_try_shove()
	elif event.is_action_pressed("yell"):
		_try_yell()
	elif event.is_action_pressed("rotate_left") and held_prop != null:
		held_prop.request_rotate.rpc_id(1, 1)
	elif event.is_action_pressed("rotate_right") and held_prop != null:
		held_prop.request_rotate.rpc_id(1, -1)


func _can_act() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and (_hud == null or not _hud.blocks_input())


# --- Movement --------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not is_local():
		# Someone else's goblin: glide toward where they say they are.
		var t := 1.0 - exp(-18.0 * delta)
		global_position = global_position.lerp(sync_pos, t)
		rotation.y = lerp_angle(rotation.y, sync_yaw, t)
		head.rotation.x = lerp_angle(head.rotation.x, sync_pitch, t)
		return

	_stun -= delta
	_shove_cooldown -= delta
	_yell_cooldown -= delta
	_push_cooldown -= delta
	if held_prop != null and not is_instance_valid(held_prop):
		held_prop = null

	if not is_on_floor():
		velocity.y -= _gravity * delta

	var input_dir := Vector2.ZERO
	var sprinting := false
	if _can_act() and _stun <= 0.0:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		sprinting = Input.is_action_pressed("sprint")
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = JUMP_VELOCITY

	var speed := SPRINT_SPEED if sprinting else WALK_SPEED
	if held_prop != null:
		speed *= CARRY_SPEED_FACTOR
	var wish := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized() * speed
	var accel := 12.0 if is_on_floor() else 2.5
	if _stun > 0.0:
		accel = 1.0  # shoved: slide around helplessly
	var weight := 1.0 - exp(-accel * delta)
	velocity.x = lerpf(velocity.x, wish.x, weight)
	velocity.z = lerpf(velocity.z, wish.z, weight)
	move_and_slide()

	if wish.length_squared() > 0.1:
		_push_props()
	if global_position.y < -20.0:
		global_position = RESPAWN_POINT
		velocity = Vector3.ZERO

	sync_pos = global_position
	sync_yaw = rotation.y
	sync_pitch = head.rotation.x
	_update_hint()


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
			continue  # standing on top of it
		prop.request_push.rpc_id(1, direction.normalized() * PUSH_IMPULSE)
		_push_cooldown = PUSH_INTERVAL
		return


# --- Grabbing & throwing -------------------------------------------------------------------

func _try_grab() -> void:
	var prop := ray.get_collider() as Prop
	if prop == null:
		return
	_drop()
	held_prop = prop
	add_collision_exception_with(prop)  # don't trip over what we're carrying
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


## Collide with the prop again once it has had a moment to move away from us.
func _forget_prop_later(prop: Prop) -> void:
	await get_tree().create_timer(0.6).timeout
	if is_instance_valid(prop) and prop != held_prop:
		remove_collision_exception_with(prop)


## The host tells us we lost our grip (too far away, item respawned, ...).
@rpc("any_peer", "call_local", "reliable")
func server_dropped_item() -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	if held_prop != null:
		var prop := held_prop
		held_prop = null
		if is_instance_valid(prop):
			_forget_prop_later(prop)


# --- Friendslop essentials: shoving and yelling ----------------------------------------------

func _try_shove() -> void:
	if _shove_cooldown > 0.0:
		return
	var target := ray.get_collider() as Player
	if target == null or target.global_position.distance_to(global_position) > SHOVE_RANGE:
		return
	_shove_cooldown = SHOVE_COOLDOWN
	var direction := -head.global_basis.z
	direction.y = 0.0
	target.receive_shove.rpc(direction.normalized() * SHOVE_FORCE + Vector3.UP * 3.5)


@rpc("any_peer", "call_local", "reliable")
func receive_shove(impulse: Vector3) -> void:
	Sfx.play_at(global_position + Vector3.UP, "oof", voice.pitch_scale)
	_squash()
	if is_local():
		velocity = impulse.limit_length(15.0)
		_stun = 0.5
		_drop()  # you drop whatever you were carrying. Sorry about the TV.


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


# --- HUD hint -----------------------------------------------------------------------------------

func _update_hint() -> void:
	if _hud == null:
		return
	var text := ""
	if held_prop != null:
		text = "Carrying %s (%d/%d goblins)   [RMB] Throw   [Wheel] Rotate" % [
			held_prop.display_name, held_prop.holder_count, held_prop.goblins_needed()]
	else:
		var target := ray.get_collider()
		if target is Prop:
			var prop := target as Prop
			text = "[LMB] Grab %s   $%d   %d kg" % [prop.display_name, prop.value, roundi(prop.mass)]
			if prop.goblins_needed() > 1:
				text += "   (needs %d goblins)" % prop.goblins_needed()
			if prop.is_broken():
				text += "   BROKEN"
			elif prop.fragile:
				text += "   FRAGILE"
		elif target is Player and target.global_position.distance_to(global_position) <= SHOVE_RANGE:
			text = "[F] Shove %s" % target.player_name
	_hud.set_hint(text)
