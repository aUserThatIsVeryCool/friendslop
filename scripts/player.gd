class_name Player
extends CharacterBody3D
## A lighthouse keeper (the Godot Plush character, tinted in the player's color).
##
## Every player controls their own keeper on their own computer (they are its
## "multiplayer authority"). The position is shared with everyone else through
## the MultiplayerSynchronizer in player.tscn, and smoothed on their screens.
## The animation state is shared too, so everyone sees the same walk, jump or swim.

enum Anim { IDLE, WALK, RUN, JUMP, FALL, CLIMB, SWIM }

const ANIM_STATES := {
	Anim.IDLE: "idle", Anim.WALK: "walk", Anim.RUN: "run", Anim.JUMP: "jump",
	Anim.FALL: "fall", Anim.CLIMB: "walk", Anim.SWIM: "fall",
}
const HAT_MODEL := "res://assets/models/fishermans_hat/fishermans_hat_1k.gltf"
const LANTERN_MODEL := "res://assets/models/wooden_lantern_01/wooden_lantern_01_1k.gltf"
const THIRD_PERSON_OFFSET := Vector3(0.55, 0.35, 3.3)
const RAGDOLL_TIME := 1.1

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
var sync_anim := Anim.IDLE

## First or third person view (V). Remembered while the game runs.
static var third_person := false

## What we are carrying (our own view of it; the host has the final say).
var held_prop: Prop = null

var _stun := 0.0
var _shove_cooldown := 0.0
var _yell_cooldown := 0.0
var _interact_cooldown := 0.0
var _push_cooldown := 0.0
var _ladder_cooldown := 0.0
var _ragdoll_left := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
var _shown_anim := -1
var _last_yaw := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _hud: Hud
var _game: Node
var _own_meshes: Array[GeometryInstance3D] = []

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var ray: RayCast3D = $Head/InteractRay
@onready var skin: GodotPlushSkin = $Visual/Skin
@onready var name_label: Label3D = $NameLabel
@onready var voice: AudioStreamPlayer3D = $Voice
@onready var footsteps: AudioStreamPlayer3D = $Footsteps
@onready var ladder_sensor: Area3D = $LadderSensor


func _enter_tree() -> void:
	set_multiplayer_authority(peer_id)


func _ready() -> void:
	add_to_group("players")
	_hud = get_tree().get_first_node_in_group("hud")
	_game = get_tree().get_first_node_in_group("game")
	skin.set_body_tint(player_color)
	skin.footstep.connect(_on_footstep)
	_dress_up()
	name_label.text = player_name
	name_label.modulate = player_color.lightened(0.3)
	voice.stream = Sfx.get_sound("yell")
	voice.pitch_scale = 0.6 + fposmod(peer_id * 0.618034, 1.0) * 0.6
	global_position = sync_pos
	rotation.y = sync_yaw
	_last_yaw = rotation.y
	for mesh: GeometryInstance3D in $Visual.find_children("*", "GeometryInstance3D", true, false):
		_own_meshes.append(mesh)

	if is_local():
		camera.current = true
		ray.add_exception(self)
		name_label.hide()
		_apply_view()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		ray.enabled = false
		ladder_sensor.monitoring = false


## A fisherman's hat on the head and a lantern in the right hand.
func _dress_up() -> void:
	var skeleton: Skeleton3D = skin.get_node("GodotPlushModel/Rig/Skeleton3D")
	var hat := _attach_to_bone(skeleton, "DEF-head", HAT_MODEL, Vector3(0.0, 1.5, -0.02), 1.9)
	hat.rotation_degrees.x = -8.0
	var lantern := _attach_to_bone(skeleton, "DEF-hand.R", LANTERN_MODEL, Vector3(-0.66, 0.36, 0.26), 0.55)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.78, 0.45)
	light.light_energy = 0.9
	light.omni_range = 6.0
	light.position = Vector3(0.0, 0.25, 0.0)
	lantern.add_child(light)
	var flame := OmniLight3D.new()  # a tiny bright core so the lantern glass itself glows
	flame.light_color = Color(1.0, 0.7, 0.35)
	flame.light_energy = 2.0
	flame.omni_range = 0.4
	flame.position = Vector3(0.0, 0.25, 0.0)
	lantern.add_child(flame)


## Places a model so it sits at `model_pos` (model space, rest pose), then follows the bone.
func _attach_to_bone(skeleton: Skeleton3D, bone: String, path: String, model_pos: Vector3, model_scale: float) -> Node3D:
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone
	skeleton.add_child(attachment)
	var holder := Node3D.new()
	attachment.add_child(holder)
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone(bone))
	holder.transform = rest.affine_inverse() * Transform3D(Basis.IDENTITY, model_pos)
	var model: Node3D = (load(path) as PackedScene).instantiate()
	model.scale = Vector3.ONE * model_scale
	holder.add_child(model)
	return model


func _apply_view() -> void:
	var shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if third_person \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for mesh in _own_meshes:
		mesh.cast_shadow = shadow
	if not third_person:
		camera.position = Vector3.ZERO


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
		var sensitivity := MOUSE_SENSITIVITY * Settings.mouse_sensitivity
		rotate_y(-event.relative.x * sensitivity)
		head.rotation.x = clampf(head.rotation.x - event.relative.y * sensitivity, -1.45, 1.45)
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
	elif event.is_action_pressed("toggle_view"):
		third_person = not third_person
		_apply_view()


func _can_act() -> bool:
	# (The headless check lets automated tests drive a keeper without a mouse.)
	var mouse_ok := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless"
	return mouse_ok and (_hud == null or not _hud.blocks_input())


# --- Movement --------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_ragdoll_left -= delta
	if skin.ragdoll and _ragdoll_left <= 0.0:
		skin.ragdoll = false
	if sync_anim != _shown_anim:
		_shown_anim = sync_anim
		skin.set_state(ANIM_STATES[sync_anim])
	# Lean into turns.
	var turn := angle_difference(_last_yaw, rotation.y) / maxf(delta, 0.001)
	_last_yaw = rotation.y
	skin.tilt = move_toward(skin.tilt, clampf(-turn * 0.12, -0.8, 0.8), 3.0 * delta)
	if is_local() and third_person:
		_place_third_person_camera()


## Behind the shoulder, pulled closer when a wall is in the way.
func _place_third_person_camera() -> void:
	var origin := head.global_position
	var wanted := head.global_transform * THIRD_PERSON_OFFSET
	var query := PhysicsRayQueryParameters3D.create(origin, wanted, 1)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		camera.global_position = wanted
	else:
		var hit_pos: Vector3 = hit["position"]
		camera.global_position = hit_pos + (origin - wanted).normalized() * 0.25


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
			_squash(1.2)
		var accel := 12.0 if is_on_floor() else 2.5
		if _stun > 0.0:
			accel = 1.0  # shoved: slide around helplessly
		_steer(wish, accel, delta)

	# Storm wind pushes you around outside (only a little when you're down in the water).
	if _game != null and not Layout.is_sheltered(global_position) and not climbing:
		var wind_factor := 0.15 if swimming else 1.0
		velocity += _game.wind_force() * (1.0 - wind_resistance) * wind_factor * delta

	_fall_speed = minf(velocity.y, 0.0)
	move_and_slide()
	if is_on_floor() and not _was_on_floor and _fall_speed < -4.0:
		_squash(0.75)  # landing thump
	_was_on_floor = is_on_floor()

	if wish.length_squared() > 0.1:
		_push_props()
	if global_position.y < -20.0 or Layout.flat_distance(global_position) > 90.0:
		global_position = Layout.RESCUE_POINT
		velocity = Vector3.ZERO

	sync_pos = global_position
	sync_yaw = rotation.y
	sync_pitch = head.rotation.x
	sync_climbing = climbing
	sync_anim = _pick_anim(climbing, swimming)
	_update_hint()


func _pick_anim(climbing: bool, swimming: bool) -> Anim:
	if climbing:
		return Anim.CLIMB if absf(velocity.y) > 0.2 else Anim.IDLE
	if swimming:
		return Anim.SWIM
	if not is_on_floor():
		return Anim.JUMP if velocity.y > 0.5 else Anim.FALL
	var flat_speed := Vector2(velocity.x, velocity.z).length()
	if flat_speed > (WALK_SPEED + SPRINT_SPEED) * 0.5:
		return Anim.RUN
	if flat_speed > 0.6:
		return Anim.WALK
	return Anim.IDLE


## Footsteps come from the walk/run animations, so everyone hears every keeper.
func _on_footstep(intensity: float) -> void:
	var surface := "step_ground"
	if global_position.y > Layout.GROUND_Y + 0.3 or Layout.flat_distance(global_position) < Layout.TOWER_RADIUS_BOTTOM:
		surface = "step_wood"
	elif Ocean.storm > 0.35:
		surface = "step_wet"
	if Sfx.quitting:
		return
	footsteps.stream = Sfx.get_variations(surface)
	footsteps.volume_db = linear_to_db(clampf(intensity, 0.2, 1.5)) - 6.0
	footsteps.play()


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
	# Flop over like a plush toy for a moment (only for looks).
	skin.linear_velocity = impulse * 0.6
	skin.ragdoll = true
	_ragdoll_left = RAGDOLL_TIME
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
	if not Sfx.quitting:
		voice.play()
	_squash(0.8)
	if not skin.ragdoll and not skin.is_waving():
		skin.wave()


func _squash(amount := 0.8) -> void:
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(skin, "squash_and_stretch", amount, 0.08)
	tween.tween_property(skin, "squash_and_stretch", 1.0, 0.16)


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
