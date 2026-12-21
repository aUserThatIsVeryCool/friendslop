class_name Hazards
extends Node3D
## Things that go wrong at the lighthouse:
##  - The CLOCKWORK jams: the lens stops turning, so the beams point one way only.
##    Hold [E] at the clockwork in the watch room to free it and wind it up (faster with two keepers).
##  - LIGHTNING starts FIRES on the gallery, in the watch room, in the keeper's cottage or on the jetty. Fires grow,
##    spread, burn salvage, blow up oil cans and burn keepers who walk into them. Fill a bucket
##    (dip it in the sea or use the rain barrel by the door) and press [E] near the fire.
##    Rain slowly puts out fires outside.
##  - A ROGUE WAVE: an alarm rings, a wall of water rolls in, knocks over everyone outside and
##    floods the tower's ground floor and the houses for a while (things float, fires go out),
##    and the blow shakes the clockwork loose.
##
## The host decides everything; the state is sent to everyone with the game state (game.gd),
## and every computer draws the fires, the flood and the wave from it.

const MAX_FIRES := 8
const FIRE_GROWTH := 0.035
const CLOCKWORK_REPAIR_TIME := 7.0  # seconds for one keeper
const WAVE_WARNING := 8.0
const WAVE_SPEED := 7.0
const FLOOD_DEPTH := 0.85
const FLOOD_TIME := 20.0
const KEEPER_BURN_COOLDOWN := 1.2

# Shared state (the host's copy is the real one).
var clockwork_ok := true
var clockwork_fix := 0.0
## Each fire: Vector4(x, y, z, size 0..1).
var fires: Array[Vector4] = []
var flood := 0.0
## Seconds until a rogue wave hits (-1 = no wave coming).
var wave_left := -1.0
var wave_angle := 0.0

# Host only.
var _repairers: Dictionary = {}  # peer id -> time of their last repair tick
var _heat: Dictionary = {}  # prop instance id -> seconds it has been in a fire
var _burn_cooldown: Dictionary = {}  # peer id -> seconds
var _flood_hold := 0.0
var _spread_timer := 0.0

# Looks.
var _fire_nodes: Array[Node3D] = []
var _flood_mesh: Node3D
var _wave_mesh: MeshInstance3D
var _wave_break := 0.0
var _alarm: AudioStreamPlayer
var _clockwork_tick: AudioStreamPlayer3D
var _was_waving := false

static var _fire_material: StandardMaterial3D
static var _smoke_material: StandardMaterial3D

@onready var game: Node = get_parent()


func _ready() -> void:
	_build_flood()
	_build_wave()
	_alarm = AudioStreamPlayer.new()
	_alarm.stream = Sfx.get_loop("alarm_loop")
	_alarm.volume_db = -9.0
	_alarm.bus = Sfx.BUS
	add_child(_alarm)
	_clockwork_tick = AudioStreamPlayer3D.new()
	_clockwork_tick.stream = Sfx.get_loop("clockwork_loop")
	_clockwork_tick.volume_db = -10.0
	_clockwork_tick.max_distance = 12.0
	_clockwork_tick.bus = Sfx.BUS
	add_child(_clockwork_tick)
	_clockwork_tick.global_position = Layout.CLOCKWORK_POS + Vector3.UP * 0.7


# --- State sharing -------------------------------------------------------------------------------

func get_state() -> Dictionary:
	return {"cw_ok": clockwork_ok, "cw_fix": clockwork_fix, "fires": fires.duplicate(),
		"flood": flood, "wave": wave_left, "wave_angle": wave_angle}


func set_state(state: Dictionary) -> void:
	clockwork_ok = state["cw_ok"]
	clockwork_fix = state["cw_fix"]
	fires.assign(state["fires"])
	flood = state["flood"]
	wave_left = state["wave"]
	wave_angle = state["wave_angle"]


## Host: a new season (or the end of a night): everything back to normal.
func reset() -> void:
	clockwork_ok = true
	clockwork_fix = 0.0
	fires.clear()
	wave_left = -1.0
	_flood_hold = 0.0
	_heat.clear()


# --- Host: the clockwork ----------------------------------------------------------------------------

func jam_clockwork(title: String) -> void:
	if not clockwork_ok:
		return
	clockwork_ok = false
	clockwork_fix = 0.0
	game._announce.rpc(title, "The lens stopped turning! Hold {interact} at the clockwork in the watch room, at the top of the stairs.", "lamp_out")
	game._play_at.rpc(Layout.CLOCKWORK_POS, "clockwork_jam", 6.0)


## A keeper holding [E] at the jammed clockwork (sent a few times a second).
func repair(peer_id: int) -> void:
	if not clockwork_ok:
		_repairers[peer_id] = Time.get_ticks_msec() / 1000.0


func repairers() -> int:
	var now := Time.get_ticks_msec() / 1000.0
	var count := 0
	for id: int in _repairers:
		if now - float(_repairers[id]) < 0.4:
			count += 1
	return count


func _run_clockwork(delta: float) -> void:
	if clockwork_ok:
		_repairers.clear()
		return
	var speed: float = 1.0 + 0.75 * game.level("toolbox")
	clockwork_fix += repairers() * speed * delta / CLOCKWORK_REPAIR_TIME
	if clockwork_fix >= 1.0:
		var now := Time.get_ticks_msec() / 1000.0
		for id: int in _repairers:
			if now - float(_repairers[id]) < 0.4:
				game.tally(id, "clockwork")
		clockwork_ok = true
		clockwork_fix = 0.0
		Network.system_message("The clockwork is wound up and running again. The lens turns!")
		game._play_at.rpc(Layout.CLOCKWORK_POS, "hammer", 0.0)


# --- Host: fires -------------------------------------------------------------------------------------

## Lightning hits the tower and sets something on fire.
func lightning_fire() -> void:
	game._lightning.rpc()
	var spot := _random_fire_spot()
	add_fire(spot, 0.35)
	game._announce.rpc("LIGHTNING STRIKE!", "Something is burning %s! Fill a bucket with water and press {interact} near the fire." \
		% _place_name(spot), "crash")


func add_fire(pos: Vector3, size: float) -> void:
	if fires.size() >= MAX_FIRES:
		return
	for fire in fires:
		if Vector3(fire.x, fire.y, fire.z).distance_to(pos) < 0.8:
			return
	fires.append(Vector4(pos.x, pos.y, pos.z, size))
	game._play_at.rpc(pos, "ignite", 2.0)


## [E] with a full bucket: the nearest fire in reach gets much smaller. Returns true if it hit one.
func douse(player: Node3D) -> bool:
	var best := -1
	var best_distance := 3.6
	for i in fires.size():
		var fire := fires[i]
		var distance := Vector3(fire.x, fire.y, fire.z).distance_to(player.global_position + Vector3.UP * 0.5)
		if distance < best_distance:
			best = i
			best_distance = distance
	if best < 0:
		return false
	var hit := fires[best]
	hit.w -= 0.9
	game._play_at.rpc(Vector3(hit.x, hit.y, hit.z), "douse", 2.0)
	if hit.w <= 0.08:
		fires.remove_at(best)
	else:
		fires[best] = hit
	return true


## Is a fire close enough to douse from here? (Used for the hint.)
func fire_near(pos: Vector3, reach := 3.6) -> bool:
	for fire in fires:
		if Vector3(fire.x, fire.y, fire.z).distance_to(pos + Vector3.UP * 0.5) < reach:
			return true
	return false


func _run_fires(delta: float) -> void:
	for id: int in _burn_cooldown.keys():
		_burn_cooldown[id] = float(_burn_cooldown[id]) - delta
	var survivors: Array[Vector4] = []
	for fire in fires:
		var pos := Vector3(fire.x, fire.y, fire.z)
		var growth := FIRE_GROWTH
		if not Layout.is_sheltered(pos + Vector3.UP * 0.3):
			growth -= game.storm * 0.05  # rain
		fire.w = clampf(fire.w + growth * delta, 0.0, 1.0)
		var flooded := flood > 0.2 and pos.y < Layout.GROUND_Y + 1.0 and Layout.floods(pos)
		if fire.w <= 0.02 or flooded:
			continue
		# Fire on the gallery cracks the hot glass.
		if pos.y > Layout.TOWER_TOP_Y - 0.5 and Layout.flat_distance(pos) < Layout.GLASS_RADIUS + 0.9:
			game.damage_glass(0.35 * fire.w * delta)
		_burn_keepers(pos, fire.w)
		_burn_props(pos, fire.w, delta)
		survivors.append(fire)
	fires = survivors
	# Big fires spread.
	_spread_timer -= delta
	if _spread_timer <= 0.0:
		_spread_timer = 5.0
		for fire in fires.duplicate():
			if fire.w > 0.7 and randf() < 0.45:
				var spot := _next_to(Vector3(fire.x, fire.y, fire.z))
				if spot != Vector3.INF:
					add_fire(spot, 0.3)


func _burn_keepers(pos: Vector3, size: float) -> void:
	for player: Player in get_tree().get_nodes_in_group("players"):
		var offset := player.global_position + Vector3.UP * 0.4 - pos
		if offset.length() > 0.45 + size * 0.7 or float(_burn_cooldown.get(player.peer_id, 0.0)) > 0.0:
			continue
		_burn_cooldown[player.peer_id] = KEEPER_BURN_COOLDOWN
		offset.y = 0.0
		var away := offset.normalized() if offset.length() > 0.05 else Vector3.BACK
		player.receive_shove.rpc(away * 5.0 + Vector3.UP * 2.5)


func _burn_props(pos: Vector3, size: float, delta: float) -> void:
	for prop: Prop in get_tree().get_nodes_in_group("props"):
		if prop.is_queued_for_deletion() or prop.kind == "bucket" or prop is Hermit:
			continue
		if prop.global_position.distance_to(pos) > 0.5 + size * 0.8:
			continue
		if prop.fuel <= 0.0 and prop.value <= 0:
			continue
		var key := prop.get_instance_id()
		_heat[key] = float(_heat.get(key, 0.0)) + delta
		if prop.fuel > 0.0 and _heat[key] > 1.5:
			explode(prop)
		elif prop.value > 0 and _heat[key] > 3.0:
			Network.system_message("The %s burned up!" % prop.display_name)
			prop.release_everyone()
			prop.queue_free()


## An oil can (or barrel) in a fire blows up.
func explode(prop: Prop) -> void:
	var pos := prop.global_position
	var power := 1.6 if prop.mass > 20.0 else 1.0
	prop.release_everyone()
	prop.queue_free()
	game._play_at.rpc(pos, "explosion", 8.0)
	game._lightning.rpc()  # a bright flash
	Network.system_message("BOOM! An oil can exploded in the fire!")
	for player: Player in get_tree().get_nodes_in_group("players"):
		var offset := player.global_position - pos
		if offset.length() < 4.0 * power:
			offset.y = 0.0
			var away := offset.normalized() if offset.length() > 0.05 else Vector3.BACK
			player.receive_shove.rpc(away * 9.0 * power + Vector3.UP * 4.0)
	for other: Prop in get_tree().get_nodes_in_group("props"):
		if other != prop and other.global_position.distance_to(pos) < 4.0 * power and other.boat_slot < 0:
			other.apply_central_impulse((other.global_position - pos).normalized() * 6.0 * other.mass)
	if pos.y > Layout.TOWER_TOP_Y - 0.5 and Layout.flat_distance(pos) < Layout.GLASS_RADIUS + 1.3:
		game.damage_glass(6.0)
	if _valid_floor(pos) != Vector3.INF:
		add_fire(_valid_floor(pos), 0.6)


func _random_fire_spot() -> Vector3:
	var roll := randf()
	if roll < 0.45:  # the gallery
		return Layout.polar(randf() * 360.0, (Layout.GLASS_RADIUS + Layout.GALLERY_RADIUS) * 0.5, Layout.TOWER_TOP_Y)
	if roll < 0.7:  # the watch room
		for attempt in 20:
			var spot := Layout.polar(randf() * 360.0, randf_range(0.8, 2.2), Layout.WATCH_ROOM_Y)
			if Layout.is_open_floor(spot, Layout.WATCH_ROOM_Y):
				return spot
	if roll < 0.88:  # down the chimney into the keeper's cottage
		var half := Layout.COTTAGE_HALF - Vector2.ONE * (Layout.BUILDING_WALL + 0.6)
		return Vector3(Layout.COTTAGE_CENTER.x + randf_range(-half.x, half.x), Layout.GROUND_Y,
			Layout.COTTAGE_CENTER.y + randf_range(-half.y, half.y))
	return Vector3(Layout.JETTY_CENTER.x, Layout.JETTY_Y, randf_range(13.5, 18.5))


func _place_name(pos: Vector3) -> String:
	if pos.y > Layout.TOWER_TOP_Y - 0.5:
		return "on the gallery"
	if pos.y > Layout.WATCH_ROOM_Y - 1.5:
		return "in the watch room"
	if Layout.in_building(pos + Vector3.UP * 0.3):
		return "in the keeper's cottage" if pos.x < 0.0 else "in the fog signal house"
	if Layout.on_jetty(pos):
		return "on the jetty"
	return "on the ground floor of the tower"


## A spot next to a fire on the same floor (or INF if there's no floor there).
func _next_to(pos: Vector3) -> Vector3:
	var a := randf() * TAU
	return _valid_floor(pos + Vector3(sin(a), 0, cos(a)) * randf_range(1.1, 1.8))


## Snaps a point to a floor that can burn, or INF.
func _valid_floor(pos: Vector3) -> Vector3:
	var r := Layout.flat_distance(pos)
	if pos.y > Layout.TOWER_TOP_Y - 1.0:
		if r < Layout.GLASS_RADIUS + 0.3:
			return Vector3.INF
		var flat := Vector2(pos.x, pos.z).normalized() * clampf(r, Layout.GLASS_RADIUS + 0.3, Layout.GALLERY_RADIUS - 0.3)
		return Vector3(flat.x, Layout.TOWER_TOP_Y, flat.y)
	if pos.y > Layout.WATCH_ROOM_Y - 2.0:
		if not Layout.is_open_floor(pos, Layout.WATCH_ROOM_Y):  # walls, the clockwork, stairs and the stairwell
			return Vector3.INF
		return Vector3(pos.x, Layout.WATCH_ROOM_Y, pos.z)
	if pos.y < Layout.GROUND_Y + 1.5 and Layout.in_building(Vector3(pos.x, Layout.GROUND_Y + 0.3, pos.z), -0.3):
		return Vector3(pos.x, Layout.GROUND_Y, pos.z)
	if Layout.on_jetty(pos + Vector3.UP * 0.2):
		return Vector3(clampf(pos.x, 2.8, 4.0), Layout.JETTY_Y, clampf(pos.z, 12.8, 19.2))
	if pos.y < Layout.GROUND_Y + 1.5 and Layout.is_open_floor(pos, Layout.GROUND_Y):
		return Vector3(pos.x, Layout.GROUND_Y, pos.z)
	return Vector3.INF


# --- Host: rogue waves ---------------------------------------------------------------------------------

func start_wave() -> void:
	if wave_left > 0.0 or flood > 0.05:
		return
	wave_angle = randf_range(-PI, PI)
	if absf(wave_angle) < 0.6:
		wave_angle += 1.2  # not straight up the cove (it would wash the boat away every time)
	wave_left = WAVE_WARNING
	game._announce.rpc("ROGUE WAVE!", "A giant wave is coming from the %s! Get indoors and hold on!" \
		% Layout.compass(Vector3(sin(wave_angle), 0, cos(wave_angle))), "lamp_out")


func _run_wave(delta: float) -> void:
	if wave_left > 0.0:
		wave_left -= delta
		if wave_left <= 0.0:
			wave_left = -1.0
			_wave_hits()
	if _flood_hold > 0.0:
		_flood_hold -= delta
		flood = move_toward(flood, FLOOD_DEPTH, delta * 0.5)
	else:
		flood = move_toward(flood, 0.0, delta * 0.06)


func _wave_hits() -> void:
	var travel := -Vector3(sin(wave_angle), 0, cos(wave_angle))
	game.rogue_wave_hit.rpc(travel)
	for prop: Prop in get_tree().get_nodes_in_group("props"):
		if prop.holder_count == 0 and prop.boat_slot < 0 and not prop.freeze and not Layout.is_sheltered(prop.global_position):
			prop.apply_central_impulse((travel * 6.0 + Vector3.UP * 2.5) * prop.mass)
	var boat: Rowboat = get_tree().get_first_node_in_group("boat")
	if boat != null:
		boat.push(travel * 5.0)
	_flood_hold = FLOOD_TIME
	if game.night >= 3:
		jam_clockwork("THE WAVE JAMMED THE CLOCKWORK!")
	Network.system_message("The water got in down below! It drains in a little while.")


# --- Host: every frame ---------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		if game.phase == Game.Phase.NIGHT:
			_run_clockwork(delta)
			_run_fires(delta)
		_run_wave(delta)
	Ocean.flood = flood


# --- Everyone: looks ------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_draw_fires(delta)
	# The flood.
	_flood_mesh.visible = flood > 0.01
	_flood_mesh.position.y = Layout.GROUND_Y + flood
	# The wave rolling in.
	if wave_left > 0.0:
		_was_waving = true
		_wave_break = 0.0
		var direction := Vector3(sin(wave_angle), 0, cos(wave_angle))
		var distance := Layout.ISLAND_RADIUS + wave_left * WAVE_SPEED
		_wave_mesh.visible = true
		_wave_mesh.global_position = direction * distance + Vector3.DOWN * 0.5
		_wave_mesh.rotation.y = wave_angle
		_wave_mesh.scale = Vector3(1.0, clampf(1.6 - wave_left / WAVE_WARNING, 0.4, 1.3), 1.0)
		if not _alarm.playing and not Sfx.quitting:
			_alarm.play()
	else:
		if _was_waving:
			_was_waving = false
			_wave_break = 1.0
		_wave_break = maxf(0.0, _wave_break - delta * 1.2)
		_wave_mesh.visible = _wave_break > 0.0
		_wave_mesh.scale = Vector3(1.0, 1.3 * _wave_break, 1.0 + (1.0 - _wave_break) * 0.3)
		if _alarm.playing:
			_alarm.stop()
	# The clockwork ticks while it runs.
	if clockwork_ok and not _clockwork_tick.playing and not Sfx.quitting:
		_clockwork_tick.play()
	elif not clockwork_ok and _clockwork_tick.playing:
		_clockwork_tick.stop()


func _draw_fires(delta: float) -> void:
	while _fire_nodes.size() < fires.size():
		var node := _make_fire()
		add_child(node)
		_fire_nodes.append(node)
	while _fire_nodes.size() > fires.size():
		_fire_nodes.pop_back().queue_free()
	var flicker := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.031) + 0.1 * sin(Time.get_ticks_msec() * 0.017)
	for i in fires.size():
		var fire := fires[i]
		var node := _fire_nodes[i]
		node.global_position = Vector3(fire.x, fire.y, fire.z)
		var size := lerpf(node.get_meta("shown", fire.w), fire.w, 1.0 - exp(-3.0 * delta))
		node.set_meta("shown", size)
		var flames: CPUParticles3D = node.get_node("Flames")
		flames.scale = Vector3.ONE * (0.5 + size * 1.0)
		var light: OmniLight3D = node.get_node("Light")
		light.light_energy = (1.0 + size * 2.5) * flicker
		light.omni_range = 3.0 + size * 4.0
		var sound: AudioStreamPlayer3D = node.get_node("Sound")
		sound.volume_db = linear_to_db(0.25 + size * 0.75) - 2.0
		if not sound.playing and not Sfx.quitting:
			sound.play()


func _make_fire() -> Node3D:
	var root := Node3D.new()
	var flames := CPUParticles3D.new()
	flames.name = "Flames"
	flames.amount = 28
	flames.lifetime = 0.7
	flames.local_coords = true
	flames.mesh = _quad(_fire_material_get(), 0.5)
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius = 0.3
	flames.direction = Vector3.UP
	flames.spread = 12.0
	flames.initial_velocity_min = 1.0
	flames.initial_velocity_max = 2.2
	flames.gravity = Vector3(0, 1.5, 0)
	flames.scale_amount_min = 0.6
	flames.scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0.2))
	flames.scale_amount_curve = shrink
	var colors := Gradient.new()
	# Yellow at the base, orange, then dark red as the flame tongues rise and fade.
	colors.set_color(0, Color(1.0, 0.62, 0.16, 0.9))
	colors.set_color(1, Color(0.4, 0.04, 0.01, 0.0))
	colors.add_point(0.35, Color(0.92, 0.28, 0.03, 0.8))
	flames.color_ramp = colors
	root.add_child(flames)
	var smoke := _smoke_particles(14, 2.5)
	smoke.position = Vector3.UP * 0.8
	root.add_child(smoke)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1.0, 0.55, 0.2)
	light.position = Vector3.UP * 0.5
	root.add_child(light)
	var sound := AudioStreamPlayer3D.new()
	sound.name = "Sound"
	sound.stream = Sfx.get_loop("fire_loop")
	sound.max_distance = 22.0
	sound.unit_size = 3.0
	sound.bus = Sfx.BUS
	root.add_child(sound)
	return root


func _smoke_particles(amount: int, lifetime: float) -> CPUParticles3D:
	var smoke := CPUParticles3D.new()
	smoke.amount = amount
	smoke.lifetime = lifetime
	smoke.mesh = _quad(_smoke_material_get(), 0.9)
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.3
	smoke.direction = Vector3.UP
	smoke.spread = 20.0
	smoke.initial_velocity_min = 0.8
	smoke.initial_velocity_max = 1.4
	smoke.gravity = Vector3(0.3, 0.6, 0)
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 1.6
	var fade := Gradient.new()
	fade.set_color(0, Color(0.2, 0.2, 0.22, 0.55))
	fade.set_color(1, Color(0.3, 0.3, 0.32, 0.0))
	smoke.color_ramp = fade
	return smoke


static func _quad(material: Material, size: float) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = material
	return quad


static func _soft_dot() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	return texture


static func _fire_material_get() -> StandardMaterial3D:
	if _fire_material == null:
		_fire_material = StandardMaterial3D.new()
		_fire_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		# Normal blending (not additive): overlapping flames stay orange instead of turning white.
		_fire_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fire_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_fire_material.vertex_color_use_as_albedo = true
		_fire_material.albedo_texture = _soft_dot()
		_fire_material.disable_fog = true
	return _fire_material


static func _smoke_material_get() -> StandardMaterial3D:
	if _smoke_material == null:
		_smoke_material = StandardMaterial3D.new()
		_smoke_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_smoke_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_smoke_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_smoke_material.vertex_color_use_as_albedo = true
		_smoke_material.albedo_texture = _soft_dot()
	return _smoke_material


func _build_flood() -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.12, 0.26, 0.32, 0.82)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.05
	water.metallic_specular = 0.9
	# Water on the tower's ground floor and in the houses (moved up and down as a whole).
	_flood_mesh = Node3D.new()
	_flood_mesh.visible = false
	add_child(_flood_mesh)
	var disc := CylinderMesh.new()
	disc.top_radius = Layout.inner_radius(Layout.GROUND_Y) - 0.02
	disc.bottom_radius = Layout.inner_radius(Layout.GROUND_Y) - 0.02
	disc.height = 0.04
	disc.radial_segments = 32
	disc.material = water
	var tower := MeshInstance3D.new()
	tower.mesh = disc
	_flood_mesh.add_child(tower)
	for building: Array in Layout.BUILDINGS:
		var center: Vector2 = building[0]
		var half: Vector2 = building[1] - Vector2.ONE * Layout.BUILDING_WALL
		var sheet := BoxMesh.new()
		sheet.size = Vector3(half.x * 2.0 - 0.02, 0.04, half.y * 2.0 - 0.02)
		sheet.material = water
		var pool := MeshInstance3D.new()
		pool.mesh = sheet
		pool.position = Vector3(center.x, 0.0, center.y)
		_flood_mesh.add_child(pool)


## The rogue wave: a long wall of water with a curling, foamy top (built from a side profile).
func _build_wave() -> void:
	var profile := [Vector2(-9, -1), Vector2(-5, 2.5), Vector2(-1.5, 5.5), Vector2(0.5, 6.6), Vector2(1.8, 6.2),
		Vector2(2.2, 5.0), Vector2(1.6, 3.6), Vector2(2.8, 1.5), Vector2(4.0, -1)]
	var width := 130.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var foam_a := clampf((a.y - 4.5) / 2.0, 0.0, 1.0)
		var foam_b := clampf((b.y - 4.5) / 2.0, 0.0, 1.0)
		var color_a := Color(0.07, 0.17, 0.22).lerp(Color(0.85, 0.92, 0.95), foam_a)
		var color_b := Color(0.07, 0.17, 0.22).lerp(Color(0.85, 0.92, 0.95), foam_b)
		# Profile x = toward the island (-Z of the mesh), y = up. Width along X.
		var p0 := Vector3(-width / 2, a.y, -a.x)
		var p1 := Vector3(width / 2, a.y, -a.x)
		var p2 := Vector3(width / 2, b.y, -b.x)
		var p3 := Vector3(-width / 2, b.y, -b.x)
		for vertex: Array in [[p0, color_a], [p1, color_a], [p2, color_b], [p0, color_a], [p2, color_b], [p3, color_b]]:
			tool.set_color(vertex[1])
			tool.add_vertex(vertex[0])
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.08
	material.metallic_specular = 0.9
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.emission_enabled = true
	material.emission = Color(0.02, 0.05, 0.07)
	tool.set_material(material)
	_wave_mesh = MeshInstance3D.new()
	_wave_mesh.mesh = tool.commit()
	_wave_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wave_mesh.visible = false
	add_child(_wave_mesh)
