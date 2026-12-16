class_name Ship
extends Node3D
## A ship sailing past the island. It needs to SEE the lighthouse while it passes the reef:
##  - normally the lamp has to be lit,
##  - in fog the lamp doesn't help: someone has to sound the fog horn.
## If it can't find its way for a few seconds, it runs onto the reef, sinks and spills its cargo.
##
## The host moves it. Everyone else sees a smoothed copy.

## How far from the island the ship passes.
const PASS_DISTANCE := 38.0
const START_DISTANCE := 80.0
const SPEED := 4.5
## The part of the trip where the ship is close to the reef and needs the light.
const DANGER_HALF_LENGTH := 22.0
const LOST_TIME_TO_WRECK := 4.0
const SINK_TIME := 7.0

## Which side of the island it passes (radians) and which way it sails (+1 or -1).
var side_angle := 0.0
var heading_sign := 1.0
var hull_color := Color(0.35, 0.12, 0.1)

# Replicated from the host.
var sync_pos := Vector3.ZERO
var sync_yaw := 0.0
var sinking := 0.0  # 0 = afloat, 1 = gone
var lost := 0.0  # how lost it is (0..1), for the warning on the HUD

var travelled := -START_DISTANCE
var finished := false
var wrecked := false

var _lost_time := 0.0
var _lantern: OmniLight3D
var _warning_light: OmniLight3D
var _model: Node3D


func _ready() -> void:
	add_to_group("ships")
	_build_model()
	# Everyone can work out where a new ship starts. (Players who join later get
	# the real position from the host instead.)
	if multiplayer.is_server() or sync_pos == Vector3.ZERO:
		_move_along_path(0.0)
		sync_pos = global_position
		sync_yaw = rotation.y
	global_position = sync_pos
	rotation.y = sync_yaw


func closest_point() -> Vector3:
	return Vector3(sin(side_angle), 0, cos(side_angle)) * PASS_DISTANCE


func heading() -> Vector3:
	return Vector3(cos(side_angle), 0, -sin(side_angle)) * heading_sign


func in_danger_zone() -> bool:
	return not finished and absf(travelled) < DANGER_HALF_LENGTH


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_think(delta)
		sync_pos = global_position
		sync_yaw = rotation.y
	else:
		var t := 1.0 - exp(-6.0 * delta)
		global_position = global_position.lerp(sync_pos, t)
		rotation.y = lerp_angle(rotation.y, sync_yaw, t)
	_animate(delta)


# --- Host -------------------------------------------------------------------------------------------

func _think(delta: float) -> void:
	var game := _game()
	if wrecked:
		sinking = minf(1.0, sinking + delta / SINK_TIME)
		global_position.y = Ocean.height(global_position.x, global_position.z) - sinking * 5.0
		if sinking >= 1.0:
			queue_free()
		return

	_move_along_path(delta)
	if in_danger_zone() and game != null:
		if game.ship_can_see_light():
			_lost_time = maxf(0.0, _lost_time - delta * 0.5)
		else:
			_lost_time += delta
		lost = _lost_time / LOST_TIME_TO_WRECK
		if _lost_time >= LOST_TIME_TO_WRECK:
			_wreck(game)
			return
	elif absf(travelled) >= DANGER_HALF_LENGTH:
		lost = 0.0

	if not finished and travelled > DANGER_HALF_LENGTH:
		finished = true
		if game != null:
			game.ship_passed(self)
	if travelled > START_DISTANCE:
		queue_free()


func _move_along_path(delta: float) -> void:
	travelled += SPEED * delta
	var pos := closest_point() + heading() * travelled
	pos.y = Ocean.height(pos.x, pos.z)
	global_position = pos
	var direction := heading()
	rotation.y = atan2(-direction.x, -direction.z)


func _wreck(game: Node) -> void:
	wrecked = true
	finished = true
	lost = 1.0
	# Turn toward the rocks as it runs aground.
	rotation.y += 0.5 * heading_sign
	game.ship_wrecked(self)


# --- Everyone: looks ------------------------------------------------------------------------------------

func _animate(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	_model.rotation.z = sin(t * 0.9 + side_angle) * (0.06 + Ocean.storm * 0.08) + sinking * 0.5
	_model.rotation.x = sin(t * 0.7) * 0.04 + sinking * 0.35
	_lantern.light_energy = 0.0 if sinking > 0.3 else 2.0
	# A red light flashes while the ship is lost: it can't see the lighthouse!
	var flashing := lost > 0.05 and sinking == 0.0
	_warning_light.visible = flashing
	if flashing:
		_warning_light.light_energy = 4.0 if fmod(t * 4.0, 1.0) < 0.5 else 0.5
	_model.position.y = lerpf(_model.position.y, 0.0, 1.0 - exp(-4.0 * delta))


func _build_model() -> void:
	_model = Node3D.new()
	add_child(_model)
	var wood := hull_color
	var deck := Color(0.55, 0.42, 0.28)
	var white := Color(0.85, 0.83, 0.78)
	_part(BoxMesh, Vector3(3.2, 1.6, 9.0), Vector3(0, 0.3, 0), wood)  # hull
	_part(BoxMesh, Vector3(2.26, 1.6, 2.26), Vector3(0, 0.3, -4.5), wood, Vector3(0, 45, 0))  # bow
	_part(BoxMesh, Vector3(3.0, 0.1, 8.8), Vector3(0, 1.12, 0), deck)  # deck
	_part(BoxMesh, Vector3(2.2, 1.4, 2.4), Vector3(0, 1.85, 2.4), white)  # cabin
	_part(BoxMesh, Vector3(2.4, 0.15, 2.6), Vector3(0, 2.6, 2.4), wood)  # cabin roof
	_part(CylinderMesh, Vector3(0.18, 7.0, 0.18), Vector3(0, 4.6, -1.0), deck.darkened(0.3))  # mast
	_part(BoxMesh, Vector3(0.08, 4.0, 3.0), Vector3(0, 5.0, -2.4), white.darkened(0.1))  # sail
	_part(CylinderMesh, Vector3(0.5, 1.4, 0.5), Vector3(0, 2.9, 3.4), Color(0.15, 0.15, 0.15))  # funnel
	var window := _part(BoxMesh, Vector3(2.24, 0.35, 1.6), Vector3(0, 2.0, 2.4), Color(1.0, 0.85, 0.4))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.85, 0.4)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.75, 0.35)
	glow.emission_energy_multiplier = 2.5
	window.material_override = glow
	_lantern = OmniLight3D.new()
	_lantern.light_color = Color(1.0, 0.8, 0.45)
	_lantern.omni_range = 12.0
	_lantern.position = Vector3(0, 3.5, 0)
	_model.add_child(_lantern)
	_warning_light = OmniLight3D.new()
	_warning_light.light_color = Color(1.0, 0.15, 0.1)
	_warning_light.omni_range = 18.0
	_warning_light.position = Vector3(0, 8.4, -1.0)
	_warning_light.visible = false
	_model.add_child(_warning_light)


func _part(mesh_type: Variant, size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh: PrimitiveMesh = mesh_type.new()
	if mesh is BoxMesh:
		mesh.size = size
	elif mesh is CylinderMesh:
		mesh.top_radius = size.x * 0.5
		mesh.bottom_radius = size.x * 0.5
		mesh.height = size.y
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation_degrees = rot
	_model.add_child(instance)
	return instance


func _game() -> Node:
	return get_tree().get_first_node_in_group("game")
