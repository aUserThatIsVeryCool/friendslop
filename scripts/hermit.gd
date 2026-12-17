class_name Hermit
extends Prop
## A heavy hermit crab. It walks up out of the sea, climbs the tower and clings to the lamp glass,
## scraping at it. Its shell is too hard to whack: two keepers have to grab it together to pry it
## loose (it weighs 70 kg), then throw it back into the sea. Drop it anywhere else and after a few
## seconds it heads straight back to the glass.
##
## While it walks or clings, the host moves it like a creature (the physics are frozen).
## Once it's pried loose it is a normal heavy item.
## Models: the crab (OpenGameArt, CC0) wearing a Lambis shell (Poly Haven, CC0).

enum Brain { SWIM, CLIMB_ROCK, WALK, CLIMB_TOWER, TO_GLASS, LATCHED, LOOSE, SINKING }

const SHELL_MODEL := "res://assets/models/lambis_shell/lambis_shell_1k.gltf"
const SWIM_SPEED := 1.8
const WALK_SPEED := 1.4
const CLIMB_SPEED := 1.5
const WALL_GAP := 0.45
const GLASS_DAMAGE := 0.5  # per second while it clings to the glass
const RELATCH_TIME := 5.0

# Replicated from the host.
var brain := Brain.SWIM

# Host only.
var approach_angle := 0.0
var _loose_time := 0.0
var _scrape_timer := 0.0
var _sink_time := 0.0

var _anim: AnimationPlayer
var _last_pos := Vector3.ZERO


func _ready() -> void:
	super._ready()
	add_to_group("hermits")
	approach_angle = atan2(sync_pos.x, sync_pos.z)
	var crab: Node3D = $Model
	for player: AnimationPlayer in crab.find_children("*", "AnimationPlayer", true, false):
		_anim = player
		for anim_name in player.get_animation_list():
			player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
		player.play("walk")
	var shell: Node3D = (load(SHELL_MODEL) as PackedScene).instantiate()
	shell.scale = Vector3.ONE * 7.5
	shell.position = Vector3(0.05, -0.08, 0.0)
	shell.rotation_degrees = Vector3(0, 90, -8)
	add_child(shell)
	if multiplayer.is_server():
		freeze = true
	_last_pos = global_position


func _physics_process(delta: float) -> void:
	if multiplayer.is_server() and brain != Brain.LOOSE:
		_think(delta)
		sync_pos = position
		sync_rot = quaternion
	else:
		super._physics_process(delta)
		if multiplayer.is_server():
			_loose(delta)
	_animate(delta)


# --- Host: the creature part ---------------------------------------------------------------------

func _think(delta: float) -> void:
	freeze = true
	var pos := global_position
	var dist := Layout.flat_distance(pos)
	var outward := Vector3(sin(approach_angle), 0, cos(approach_angle))
	match brain:
		Brain.SWIM:
			var target_radius := Layout.shore_radius(approach_angle) + 0.4
			pos -= outward * minf(SWIM_SPEED * delta, maxf(dist - target_radius, 0.0))
			pos.y = Ocean.height(pos.x, pos.z) - 0.1
			if dist <= target_radius + 0.05:
				brain = Brain.CLIMB_ROCK
		Brain.CLIMB_ROCK:
			pos.y += CLIMB_SPEED * 1.4 * delta
			var landing := Layout.shore_point(approach_angle, 0.4)
			if pos.y >= landing.y + 0.3:
				pos = landing + Vector3.UP * 0.3
				brain = Brain.WALK
		Brain.WALK:
			var stop_radius := Layout.TOWER_RADIUS_BOTTOM + WALL_GAP
			pos -= outward * minf(WALK_SPEED * delta, maxf(dist - stop_radius, 0.0))
			pos.y = maxf(Layout.ground_y(pos), -1.0) + 0.3
			if dist <= stop_radius + 0.05:
				brain = Brain.CLIMB_TOWER
		Brain.CLIMB_TOWER:
			pos.y += CLIMB_SPEED * delta
			var wall_radius := Layout.tower_radius(pos.y) + WALL_GAP
			if pos.y > Layout.TOWER_TOP_Y - 0.9:
				wall_radius = Layout.GALLERY_RADIUS + 0.45
			pos = _on_ring(move_toward(dist, wall_radius, 2.0 * delta), pos.y)
			if pos.y >= Layout.TOWER_TOP_Y + 0.7:
				brain = Brain.TO_GLASS
		Brain.TO_GLASS:
			var goal_radius := Layout.GLASS_RADIUS + 0.45
			pos = _on_ring(move_toward(dist, goal_radius, WALK_SPEED * delta), move_toward(pos.y, Layout.TOWER_TOP_Y + 0.3, delta))
			if absf(dist - goal_radius) < 0.05:
				brain = Brain.LATCHED
				_play_fx.rpc("clang")
		Brain.LATCHED:
			pos = _on_ring(Layout.GLASS_RADIUS + 0.45, Layout.TOWER_TOP_Y + 0.3)
			var game := _game()
			if game != null:
				game.damage_glass(GLASS_DAMAGE * delta)
			_scrape_timer -= delta
			if _scrape_timer <= 0.0:
				_scrape_timer = 1.6
				_play_fx.rpc("scrape")
		Brain.SINKING:
			_sink_time += delta
			pos.y -= delta * 1.2
			if _sink_time > 1.5:
				queue_free()
				return
	global_position = pos
	# Face the tower (or, in the water, the island).
	rotation = Vector3(0, atan2(outward.x, outward.z), 0)


func _on_ring(ring_radius: float, y: float) -> Vector3:
	return Vector3(sin(approach_angle) * ring_radius, y, cos(approach_angle) * ring_radius)


## Host: two keepers holding it pry it loose.
func _on_holders_changed() -> void:
	if brain == Brain.LOOSE or brain == Brain.SINKING:
		_loose_time = 0.0
		return
	if holder_count >= keepers_needed():
		brain = Brain.LOOSE
		freeze = false
		_loose_time = 0.0
		_play_fx.rpc("creature_hurt")
		Network.system_message("You pried the hermit crab loose! Now throw it into the sea.")


## Host: loose on the ground for a while = it goes back to the glass. In the deep sea = gone.
func _loose(delta: float) -> void:
	var pos := global_position
	var deep_water := Layout.ground_y(pos) == -INF and pos.y < Ocean.height(pos.x, pos.z) + 0.2
	if deep_water and holder_count == 0:
		brain = Brain.SINKING
		_sink_time = 0.0
		freeze = true
		_play_fx.rpc("big_splash")
		var game := _game()
		if game != null:
			game.creature_defeated(self)
		return
	if holder_count > 0:
		_loose_time = 0.0
		return
	_loose_time += delta
	if _loose_time < RELATCH_TIME or linear_velocity.length() > 1.0 or Layout.ground_y(pos) == -INF:
		return
	var start := Layout.clear_start(pos)  # (not through the cottage or the fog signal house)
	approach_angle = start[0]
	rotation = Vector3.ZERO
	if pos.y > Layout.TOWER_TOP_Y - 0.8 and Layout.flat_distance(pos) < Layout.GALLERY_RADIUS + 0.3:
		brain = Brain.TO_GLASS
	elif pos.y > Layout.GROUND_Y + 1.0:
		# Somewhere inside the tower: it climbs out and up again (simplest: from the wall outside).
		global_position = _on_ring(Layout.TOWER_RADIUS_BOTTOM + WALL_GAP, Layout.GROUND_Y + 0.3)
		brain = Brain.CLIMB_TOWER
	else:
		global_position = start[1] + Vector3.UP * 0.3
		brain = Brain.WALK
	freeze = true
	_play_fx.rpc("clang")


## [F]: the shell is too hard.
@rpc("any_peer", "call_local", "reliable")
func request_hit(_direction: Vector3) -> void:
	if multiplayer.is_server():
		_play_fx.rpc("clang")


# --- Everyone: looks -------------------------------------------------------------------------------

func _animate(delta: float) -> void:
	if _anim == null:
		return
	var moved := global_position.distance_to(_last_pos) / maxf(delta, 0.001)
	_last_pos = global_position
	var busy := brain == Brain.LATCHED
	_anim.speed_scale = 2.4 if busy else clampf(moved * 1.5, 0.0, 2.0)
