class_name Player
extends CharacterBody3D
## A lighthouse keeper (the Godot Plush character, tinted in the player's color).
##
## Every player controls their own keeper on their own computer (they are its
## "multiplayer authority"). The position is shared with everyone else through
## the MultiplayerSynchronizer in player.tscn, and smoothed on their screens.
## The animation state is shared too, so everyone sees the same walk, jump or swim.
##
## Voice chat: your microphone (voice.gd) sends short packets through your keeper; everyone
## else hears them from your keeper's position: louder up close, muffled through walls.

enum Anim { IDLE, WALK, RUN, JUMP, FALL, SWIM }

const ANIM_STATES := {
	Anim.IDLE: "idle", Anim.WALK: "walk", Anim.RUN: "run", Anim.JUMP: "jump",
	Anim.FALL: "fall", Anim.SWIM: "fall",
}
const HAT_MODEL := "res://assets/models/fishermans_hat/fishermans_hat_1k.gltf"
const LANTERN_MODEL := "res://assets/models/wooden_lantern_01/wooden_lantern_01_1k.gltf"
const THIRD_PERSON_OFFSET := Vector3(0.45, 0.3, 2.8)
const RAGDOLL_TIME := 1.1

const WALK_SPEED := 4.5
const STEP_LENGTH := 0.8  # meters per footstep, for the head bob
const SPRINT_FOV_BOOST := 7.0
const SPRINT_SPEED := 7.0
const SWIM_SPEED := 2.4
## How much wind (m/s²) a keeper standing on the ground holds against without moving.
const WIND_GRIP := 12.0
## A swimming keeper floats with the feet this far under the surface (the head stays above it).
const SWIM_DEPTH := 0.9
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
## Radians per second at full stick.
const PAD_LOOK_SPEED := 3.2
const REPAIR_TICK := 0.2
const BOAT_INPUT_INTERVAL := 0.05
const VOICE_RANGE := 45.0

var peer_id := 1
var player_name := "Keeper"
var player_color := Color.GOLD
## Set by the game: how much the wind affects us (the "Sea Legs" upgrade lowers it).
var wind_resistance := 0.0

# Replicated from this keeper's owner to everyone else.
var sync_pos := Vector3.ZERO
var sync_yaw := 0.0
var sync_pitch := 0.0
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
## Items you are squeezing past (prop -> seconds left) and how long one has blocked you (see _squeeze_past()).
var _squeezing: Dictionary = {}
var _blocked := 0.0
var _ragdoll_left := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
## Camera life (first person): see _view_motion().
static var _trauma := 0.0
var _bob_phase := 0.0
var _bob_weight := 0.0
var _land_dip := 0.0
var _roll := 0.0
var _strafe := 0.0
var _sprint_view := false
var _base_fov := 80.0
var _shown_anim := -1
var _last_yaw := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _hud: Hud
var _game: Node
var _boat: Rowboat
var _own_meshes: Array[GeometryInstance3D] = []
var _repair_timer := 0.0
var _boat_input_timer := 0.0
## After climbing out of the boat, ignore the (slightly late) seat list for a moment.
var _left_boat_time := -10.0
var _was_in_boat := false
# Voice chat (other keepers' voices, played at their keeper).
var _voice_out: AudioStreamPlayer3D
var _voice_playback: AudioStreamGeneratorPlayback
var _speaking_left := 0.0
var _occlusion_timer := 0.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var ray: RayCast3D = $Head/InteractRay
@onready var skin: GodotPlushSkin = $Visual/Skin
@onready var name_label: Label3D = $NameLabel
@onready var voice: AudioStreamPlayer3D = $Voice
@onready var footsteps: AudioStreamPlayer3D = $Footsteps


func _enter_tree() -> void:
	set_multiplayer_authority(peer_id)


func _ready() -> void:
	add_to_group("players")
	_hud = get_tree().get_first_node_in_group("hud")
	_game = get_tree().get_first_node_in_group("game")
	_boat = get_tree().get_first_node_in_group("boat")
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
		_base_fov = camera.fov
		ray.add_exception(self)
		name_label.hide()
		_apply_view()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		ray.enabled = false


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
	return get_eye_position() + get_look_direction() * (0.9 + item_radius) + Vector3.DOWN * 0.3


# --- Input ---------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not is_local():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sensitivity := MOUSE_SENSITIVITY * Settings.mouse_sensitivity
		_look(event.relative.x * sensitivity, event.relative.y * sensitivity)
		return
	if event.is_action_released("grab"):
		_drop()
		return
	var wakes_up := (event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed()
	if wakes_up and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if _hud == null or not _hud.blocks_input():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		return
	if not _can_act():
		return
	if event.is_action_pressed("jump") and in_boat():
		leave_boat()
	elif event.is_action_pressed("grab"):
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


## Turn the view (mouse or right stick). Positive x = right, positive y = down.
func _look(x: float, y: float) -> void:
	if Settings.invert_y:
		y = -y
	rotate_y(-x)
	head.rotation.x = clampf(head.rotation.x - y, -1.45, 1.45)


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
	if is_local():
		if _can_act():
			var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
			if stick != Vector2.ZERO:
				stick *= stick.length()  # gentle near the middle, fast at the edge
				var speed := PAD_LOOK_SPEED * Settings.pad_look_speed * delta
				_look(stick.x * speed, stick.y * speed)
		_view_motion(delta)
		if third_person:
			_place_third_person_camera()
	else:
		_update_voice(delta)
	var speaking := is_speaking()
	name_label.outline_modulate = Color(0.15, 0.55, 0.25) if speaking else Color(0, 0, 0)
	_fade_name_label()


## Name tags fade out up close (where they would fill the screen) and far away.
func _fade_name_label() -> void:
	var viewer := get_viewport().get_camera_3d()
	if viewer == null or not name_label.visible:
		return
	var distance := viewer.global_position.distance_to(name_label.global_position)
	var alpha := clampf((distance - 1.5) / 2.0, 0.0, 1.0) * clampf((40.0 - distance) / 15.0, 0.0, 1.0)
	name_label.modulate.a = alpha
	name_label.outline_modulate.a = alpha


## Shakes the camera a little (thunder, explosions). 0 = nothing, 1 = a lot. Fades by itself.
static func add_shake(amount: float) -> void:
	_trauma = minf(_trauma + amount, 1.0)


## Makes the first-person view feel like a body: it bobs with your steps, dips when you land,
## widens a little when you sprint, leans into strafing, and shakes in storm gusts and thunder.
## Only the camera moves: aiming still follows the head. Off with the "Camera motion" setting.
func _view_motion(delta: float) -> void:
	var motion := 1.0 if Settings.camera_motion else 0.0
	_trauma = maxf(_trauma - delta * 1.2, 0.0)
	var on_ground := is_on_floor() and not in_boat()
	var speed := Vector2(velocity.x, velocity.z).length() if on_ground else 0.0
	_bob_phase = fmod(_bob_phase + delta * speed * PI / STEP_LENGTH, TAU)
	_bob_weight = move_toward(_bob_weight, clampf(speed / WALK_SPEED, 0.0, 1.4) * motion, delta * 4.0)
	_land_dip = lerpf(_land_dip, 0.0, 1.0 - exp(-7.0 * delta))
	_roll = lerpf(_roll, -_strafe * 0.018 * motion, 1.0 - exp(-6.0 * delta))
	var t := Time.get_ticks_msec() / 1000.0
	# Gusts outside, and the thunder and explosions from add_shake().
	var gust := 0.0
	if _game != null and not Layout.is_sheltered(head.global_position) and not in_boat():
		gust = clampf(_game.wind_force().length() / 20.0, 0.0, 1.0) * 0.006
	var jolt := _trauma * _trauma * 0.045
	var shake := Vector2(sin(t * 5.1) + 0.5 * sin(t * 13.7 + 1.1), sin(t * 4.3 + 0.6) + 0.5 * sin(t * 11.9 + 2.3)) * gust
	shake += Vector2(sin(t * 31.0) + 0.6 * sin(t * 47.0 + 0.4), sin(t * 37.0 + 1.7) + 0.6 * sin(t * 53.0 + 2.9)) * jolt
	shake *= motion
	camera.rotation = Vector3(shake.x, shake.y, _roll)
	var target_fov := _base_fov + (SPRINT_FOV_BOOST * motion if _sprint_view else 0.0)
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-6.0 * delta))
	if not third_person:
		var bob := Vector3(cos(_bob_phase) * 0.022, -absf(sin(_bob_phase)) * 0.045, 0.0) * _bob_weight
		camera.position = bob + Vector3.DOWN * _land_dip * motion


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
		if in_boat():
			global_position = _boat.seat_transform(_boat.seat_of(peer_id)).origin
		else:
			global_position = global_position.lerp(sync_pos, t)
		rotation.y = lerp_angle(rotation.y, sync_yaw, t)
		head.rotation.x = lerp_angle(head.rotation.x, sync_pitch, t)
		return

	_stun -= delta
	_shove_cooldown -= delta
	_yell_cooldown -= delta
	_interact_cooldown -= delta
	_push_cooldown -= delta
	if held_prop != null and not is_instance_valid(held_prop):
		held_prop = null

	if in_boat():
		_ride_boat(delta)
		return
	if _was_in_boat:
		_was_in_boat = false
		if _boat != null:
			ray.remove_exception(_boat.body)
	_hold_to_repair(delta)

	var input_dir := Vector2.ZERO
	var sprinting := false
	var jump := false
	if _can_act() and _stun <= 0.0:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		sprinting = Input.is_action_pressed("sprint")
		jump = Input.is_action_just_pressed("jump")

	var water_y := Ocean.surface(global_position)
	var swimming := global_position.y < water_y - SWIM_DEPTH + 0.18

	var speed := SPRINT_SPEED if sprinting else WALK_SPEED
	if swimming:
		speed = SWIM_SPEED
	elif water_y > global_position.y + 0.25:
		speed *= 0.6  # wading through the flooded ground floor
	if held_prop != null:
		speed *= CARRY_SPEED_FACTOR
	var wish := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized() * speed

	if swimming:
		# Float at the surface. You can only climb out where the ground slopes up (the cove).
		# The sea current helps carry you around the island toward the cove.
		velocity.y = lerpf(velocity.y, (water_y - SWIM_DEPTH - global_position.y) * 3.0, 1.0 - exp(-4.0 * delta))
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

	# Storm wind pushes you around outside. With your feet on the ground you hold your place:
	# standing still, only the strongest part of a gust makes you stagger, and walking you feel it
	# a little. In the air it blows you along, and in the water only a little.
	if _game != null and not Layout.is_sheltered(global_position):
		var push: Vector3 = _game.wind_force() * (1.0 - wind_resistance)
		if swimming:
			push *= 0.15
		elif is_on_floor():
			var grip := WIND_GRIP if input_dir == Vector2.ZERO else WIND_GRIP * 0.5
			push = push.normalized() * maxf(push.length() - grip, 0.0) * 0.5
		velocity += push * delta

	_fall_speed = minf(velocity.y, 0.0)
	move_and_slide()
	if is_on_floor() and not _was_on_floor and _fall_speed < -4.0:
		_squash(0.75)  # landing thump
	if is_on_floor() and not _was_on_floor and _fall_speed < -2.5:
		_land_dip = clampf(-_fall_speed * 0.012, 0.0, 0.16)
	_strafe = input_dir.x
	_sprint_view = sprinting and input_dir.length() > 0.1 and is_on_floor() and held_prop == null
	_was_on_floor = is_on_floor()

	if wish.length_squared() > 0.1:
		_push_props()
	_squeeze_past(wish, delta)
	if global_position.y < -20.0 or Layout.flat_distance(global_position) > 90.0:
		global_position = Layout.RESCUE_POINT
		velocity = Vector3.ZERO

	sync_pos = global_position
	sync_yaw = rotation.y
	sync_pitch = head.rotation.x
	sync_anim = _pick_anim(swimming)
	_update_hint()


# --- The rowboat --------------------------------------------------------------------------------------

func in_boat() -> bool:
	if _boat == null or _boat.seat_of(peer_id) < 0:
		return false
	return not is_local() or Time.get_ticks_msec() / 1000.0 - _left_boat_time > 0.6


## Sitting in the boat: ride along. The rower's keys steer it (the host moves the boat).
func _ride_boat(delta: float) -> void:
	if not _was_in_boat:
		_was_in_boat = true
		_drop()
		ray.add_exception(_boat.body)
	var seat := _boat.seat_of(peer_id)
	global_position = _boat.seat_transform(seat).origin
	velocity = Vector3.ZERO
	if seat == 0:
		_boat_input_timer -= delta
		if _boat_input_timer <= 0.0:
			_boat_input_timer = BOAT_INPUT_INTERVAL
			var input_dir := Vector2.ZERO
			if _can_act() and _stun <= 0.0:
				input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
			_boat.send_input.rpc_id(1, -input_dir.y, input_dir.x)
	sync_pos = global_position
	sync_yaw = rotation.y
	sync_pitch = head.rotation.x
	sync_anim = Anim.IDLE
	_update_hint()


## Climb out (onto the jetty or the cove ramp when the boat is close, else into the water).
func leave_boat(to_landing := true) -> void:
	if not in_boat():
		return
	_boat.request_leave.rpc_id(1)
	_left_boat_time = Time.get_ticks_msec() / 1000.0
	_was_in_boat = false
	ray.remove_exception(_boat.body)
	if to_landing:
		global_position = _boat.landing_point()
		velocity = Vector3.ZERO


## Holding [E] at the jammed clockwork frees it bit by bit (with friends it goes faster).
func _hold_to_repair(delta: float) -> void:
	_repair_timer -= delta
	if _repair_timer > 0.0 or _game == null or not _can_act():
		return
	if Input.is_action_pressed("interact") and _station_in_reach() == "clockwork" and not _game.hazards.clockwork_ok:
		_repair_timer = REPAIR_TICK
		_game.request_interact.rpc_id(1, "clockwork")


func _pick_anim(swimming: bool) -> Anim:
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
	if global_position.y > Layout.GROUND_Y + 0.3 or Layout.flat_distance(global_position) < Layout.TOWER_RADIUS_BOTTOM \
			or Layout.in_building(global_position + Vector3.UP * 0.3):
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


## Walking into an item that won't budge (say oil cans washed up on the cove ramp: too heavy to push
## uphill): after a moment you slip past it. It stops blocking you until you are clear of it.
func _squeeze_past(wish: Vector3, delta: float) -> void:
	for key: Variant in _squeezing.keys():
		if not is_instance_valid(key) or key == held_prop:
			_squeezing.erase(key)
			continue
		var prop := key as Prop
		_squeezing[prop] -= delta
		if _squeezing[prop] <= 0.0 and global_position.distance_to(prop.global_position) > prop.radius + 0.8:
			remove_collision_exception_with(prop)
			_squeezing.erase(prop)
	var blocker: Prop = null
	if wish.length_squared() > 0.1 and Vector2(velocity.x, velocity.z).length() < wish.length() * 0.3:
		for i in get_slide_collision_count():
			var prop := get_slide_collision(i).get_collider() as Prop
			if prop != null and prop != held_prop:
				blocker = prop
				break
	_blocked = _blocked + delta if blocker != null else 0.0
	if _blocked > 0.4:
		_blocked = 0.0
		add_collision_exception_with(blocker)
		_squeezing[blocker] = 0.5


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
	if in_boat():
		_interact_cooldown = INTERACT_COOLDOWN
		if _boat.nearest_haulable() != null:
			_boat.request_haul.rpc_id(1)
		else:
			leave_boat()
		return
	var station := _station_in_reach()
	if station.is_empty() or station == "clockwork":  # (the clockwork is held down, see _hold_to_repair)
		return
	_interact_cooldown = INTERACT_COOLDOWN
	if station == "boat":
		_boat.request_board.rpc_id(1)
	elif station == "logbook":
		_game.request_sign.rpc_id(1)
	else:
		_game.request_interact.rpc_id(1, station)


func _station_in_reach() -> String:
	if _holding_water() and _game.hazards.fire_near(global_position):
		return "douse"
	var target := ray.get_collider()
	if target != null and target.has_meta("station"):
		return target.get_meta("station")
	if global_position.distance_to(Layout.LAMP_POS) < 2.8:
		return "lamp"
	if global_position.distance_to(Layout.HORN_POS) < 2.2:
		return "horn"
	if global_position.distance_to(Layout.CLOCKWORK_POS) < 1.7:
		return "clockwork"
	return ""


func _holding_water() -> bool:
	return held_prop != null and is_instance_valid(held_prop) and held_prop.kind == "bucket" and held_prop.water \
		and _game != null


# --- Shoving keepers and whacking creatures -----------------------------------------------------------

func shove() -> void:
	if _shove_cooldown > 0.0:
		return
	var target := ray.get_collider()
	if target == null or ray.get_collision_point().distance_to(head.global_position) > SHOVE_RANGE + 0.4:
		return
	var direction := -head.global_basis.z
	direction.y = 0.0
	direction = direction.normalized()
	if target is Player:
		_shove_cooldown = SHOVE_COOLDOWN
		target.receive_shove.rpc(direction * SHOVE_FORCE + Vector3.UP * 3.5)
		if _game != null:
			_game.keeper_shoved.rpc_id(1)  # for the season results
	elif target.has_method("request_hit"):  # creatures (crabs, gulls, eels, the boss, hermit shells)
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
		if in_boat():
			leave_boat(false)  # knocked out of the boat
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
	if multiplayer.is_server() and _game != null:
		_game.on_keeper_yelled(self)  # scares seagulls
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


# --- Voice chat ----------------------------------------------------------------------------------------

## Called by the Voice autoload with a packet from our microphone.
func send_voice(data: PackedByteArray) -> void:
	if is_local() and Network.is_online():
		_voice_packet.rpc(data)
	_speaking_left = 0.25


## Everyone else: a packet of this keeper's voice (channel 2, so it never waits behind game data).
@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _voice_packet(data: PackedByteArray) -> void:
	if data.size() > Voice.PACKET_SAMPLES * 2:
		return
	# Talking shows in the crew list even when muted, or when a packet has to be skipped below.
	_speaking_left = 0.3
	if Voice.is_muted(peer_id):
		return
	if _voice_out == null:
		_make_voice_player()
	if not _voice_out.playing:
		_voice_out.play()
		_voice_playback = _voice_out.get_stream_playback()
	var samples := Voice.decode(data)
	if _voice_playback.get_frames_available() < samples.size():
		return  # falling behind: skip a packet rather than build up a delay
	var frames := PackedVector2Array()
	frames.resize(samples.size())
	for i in samples.size():
		frames[i] = Vector2(samples[i], samples[i])
	_voice_playback.push_buffer(frames)


func _make_voice_player() -> void:
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = Voice.RATE
	stream.buffer_length = 0.4
	_voice_out = AudioStreamPlayer3D.new()
	_voice_out.name = "VoiceChat"
	_voice_out.stream = stream
	_voice_out.bus = &"Voice"
	_voice_out.unit_size = 4.0
	_voice_out.max_distance = VOICE_RANGE
	_voice_out.attenuation_filter_cutoff_hz = 20500.0
	_voice_out.position = Vector3(0, 1.2, 0)
	add_child(_voice_out)


## Muffle the voice when a wall is between us and the listener.
func _update_voice(delta: float) -> void:
	_speaking_left -= delta
	if _voice_out == null:
		return
	_occlusion_timer -= delta
	if _occlusion_timer > 0.0:
		return
	_occlusion_timer = 0.15
	var listener := get_viewport().get_camera_3d()
	if listener == null:
		return
	var query := PhysicsRayQueryParameters3D.create(_voice_out.global_position, listener.global_position, 1)
	var blocked := not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	_voice_out.attenuation_filter_cutoff_hz = 1200.0 if blocked else 20500.0
	# Plus how loud this keeper is set in the crew list (pause menu).
	_voice_out.volume_db = (-6.0 if blocked else 0.0) + linear_to_db(maxf(Voice.volume_of(peer_id), 0.001))


## True while this keeper talks (for the speaking icons).
func is_speaking() -> bool:
	if is_local():
		return Voice.transmitting
	return _speaking_left > 0.0


# --- HUD hint ------------------------------------------------------------------------------------------

## What signing the keeper's logbook would do right now.
func _logbook_hint() -> String:
	var phase: int = _game.phase
	if not _game.signing_open():
		return "The keeper's logbook. Tonight's page gets signed at dawn."
	if multiplayer.is_server():
		if phase == Game.Phase.FIRED or phase == Game.Phase.WON:
			return "{interact} Sign the logbook: start a new season"
		var what := "start the night" if phase == Game.Phase.LOBBY else "start night %d" % _game.night
		var count := Network.ready_count()
		if count.y == 0:
			return "{interact} Sign the logbook: %s" % what
		return "{interact} Sign the logbook: %s   (%d of %d keepers ready)" % [what, count.x, count.y]
	if phase == Game.Phase.FIRED or phase == Game.Phase.WON:
		return "The keeper's logbook. The host signs it to start a new season."
	if Network.is_ready(peer_id):
		return "{interact} Cross out your name (not ready after all)"
	return "{interact} Sign the logbook: I'm ready for the night"


## The hint at the bottom of the screen. {action} tokens become the player's own keys (hud.gd).
func _update_hint() -> void:
	if _hud == null:
		return
	_hud.set_hint(_hint_text())


func _hint_text() -> String:
	if in_boat():
		var haul := _boat.nearest_haulable()
		var parts: PackedStringArray = []
		if _boat.seat_of(peer_id) == 0:
			parts.append("{move} Row")
		else:
			parts.append("Riding along")
		if haul != null:
			parts.append("{interact} Haul in the %s" % haul.display_name)
		parts.append("{jump} Get out")
		parts.append("Cargo %d/%d" % [_boat.cargo_count(), Rowboat.CARGO.size()])
		return "   ".join(parts)
	var station := _station_in_reach()
	match station:
		"douse":
			return "{interact} Throw the water on the fire!"
		"lamp":
			return _game.lamp_hint(held_prop) if _game != null else ""
		"horn":
			return "{interact} Sound the fog horn"
		"logbook":
			return _logbook_hint()
		"clockwork":
			if _game.hazards.clockwork_ok:
				return "The clockwork turns the lens. Its weight sinks slowly down the well."
			return "Hold {interact} to free the jammed clockwork and wind it up (%d%%)   more keepers = faster" \
				% roundi(_game.hazards.clockwork_fix * 100.0)
		"rain_barrel":
			if held_prop != null and is_instance_valid(held_prop) and held_prop.kind == "bucket" and not held_prop.water:
				return "{interact} Fill the bucket from the rain barrel"
			return "The rain barrel. Fill a bucket here to fight fires."
		"boat":
			if _boat.free_seats() == 0:
				return "The rowboat is full."
			var role := "row" if _boat.seats[0] == 0 else "ride along"
			return "{interact} Get in the rowboat and %s" % role
	if held_prop != null and is_instance_valid(held_prop):
		var carrying := "Carrying %s (%d/%d keepers)   {throw} Throw" % [
			held_prop.display_name, held_prop.holder_count, held_prop.keepers_needed()]
		if held_prop is Hermit:
			carrying += "   Throw it into the sea!"
		elif held_prop.kind == "bucket":
			carrying += "   Full of water: find the fire!" if held_prop.water else "   Dip it in the sea or fill it at the rain barrel."
		elif held_prop.fuel > 0.0:
			carrying += "   Bring it to the lamp!"
		elif held_prop.value > 0:
			carrying += "   Bring it to the salvage corner in the cottage!"
		return carrying
	var target := ray.get_collider()
	var close := target != null and ray.get_collision_point().distance_to(head.global_position) <= SHOVE_RANGE + 0.4
	var text := ""
	if target is Hermit:
		text = "{grab} Grab the hermit crab: it takes two keepers to pry it off!"
	elif target is Prop:
		var prop := target as Prop
		text = "{grab} Grab %s   %d kg" % [prop.display_name, roundi(prop.mass)]
		if prop.fuel > 0.0:
			text += "   (lamp oil +%d)" % roundi(prop.fuel)
		if prop.value > 0:
			text += "   (salvage $%d)" % prop.value
		if prop.keepers_needed() > 1:
			text += "   needs %d keepers" % prop.keepers_needed()
	elif target is Boss and close:
		var boss := target as Boss
		text = "{shove} Push the giant crab off! (%d%%)" % roundi(boss.push / boss.push_goal * 100.0) \
			if boss.state == Boss.State.ATTACK else "{shove} Whack it!"
	elif target is Player and close:
		text = "{shove} Shove %s" % target.player_name
	elif target != null and target.has_method("request_hit") and close:
		text = "{shove} Whack it!"
	return text
