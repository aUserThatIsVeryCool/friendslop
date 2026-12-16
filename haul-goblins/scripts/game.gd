class_name Game
extends Node3D
## The level and the rules of a "shift".
##
## The host runs the rules (timer, score, spawning). Everyone else receives the
## results. Loop: LOBBY -> SHIFT (load the truck before time runs out) -> RESULTS.
## Make quota and you go on to a harder day. Miss it and you're all fired.

enum Phase { LOBBY, SHIFT, RESULTS }

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const PROP_SCENE := preload("res://scenes/prop.tscn")
const SHIFT_LENGTH := 180.0
const PROP_RESCUE_POINT := Vector3(0, 2, -9)

var phase := Phase.LOBBY
var day := 1
var quota := 0
var time_left := 0.0
var loaded_value := 0

var _next_prop_id := 0
var _state_timer := 0.0

@onready var players_root: Node3D = $Players
@onready var props_root: Node3D = $Props
@onready var player_spawner: MultiplayerSpawner = $PlayerSpawner
@onready var prop_spawner: MultiplayerSpawner = $PropSpawner
@onready var cargo_area: Area3D = $Truck/CargoArea
@onready var truck_sign: Label3D = $Truck/ScoreSign
@onready var hud: Hud = $HUD


func _ready() -> void:
	add_to_group("game")
	# Spawners tell every computer how to build players/props from a small data packet.
	player_spawner.spawn_function = _build_player
	prop_spawner.spawn_function = _build_prop
	$SpectatorCamera.look_at_from_position(Vector3(-16, 12, 16), Vector3(0, 0, -4))

	if multiplayer.is_server():
		Network.player_registered.connect(_on_player_registered)
		Network.player_left.connect(_on_player_left)
		for id: int in Network.players:
			_on_player_registered(id)
		var total := _respawn_props()
		quota = _quota_for(day, total)
	_refresh_hud()


func get_player(id: int) -> Player:
	return players_root.get_node_or_null(str(id)) as Player


# --- Host: the rules -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if phase == Phase.SHIFT:
		time_left = maxf(0.0, time_left - delta)
		if time_left <= 0.0:
			_end_shift()
	_state_timer -= delta
	if _state_timer <= 0.0:
		_state_timer = 0.2
		loaded_value = _count_truck_value()
		_receive_state.rpc(phase, day, quota, time_left, loaded_value)
		_rescue_fallen_props()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("start_shift") and multiplayer.is_server() and phase != Phase.SHIFT:
		_start_shift()


func _start_shift() -> void:
	var total := _respawn_props()
	quota = _quota_for(day, total)
	time_left = SHIFT_LENGTH
	phase = Phase.SHIFT
	_announce.rpc("DAY %d: CLOCK IN!" % day, "Load $%d worth of stuff into the truck in %d minutes!" % [quota, SHIFT_LENGTH / 60], "bell")


func _end_shift() -> void:
	loaded_value = _count_truck_value()
	phase = Phase.RESULTS
	if loaded_value >= quota:
		_announce.rpc("SHIFT COMPLETE!", "$%d / $%d. The boss is pleased. Next up: Day %d." % [loaded_value, quota, day + 1], "win")
		day += 1
	else:
		_announce.rpc("YOU'RE ALL FIRED!", "$%d / $%d. Back to Day 1, rookies." % [loaded_value, quota], "lose")
		day = 1


## Harder every day, a bit harder with more goblins, never more than 80% of what's there.
func _quota_for(p_day: int, total_value: int) -> int:
	var crew := maxi(1, Network.players.size())
	var target := (250.0 + 150.0 * (p_day - 1)) * (0.7 + 0.15 * crew)
	return int(minf(target, total_value * 0.8) / 10.0) * 10


func _count_truck_value() -> int:
	var total := 0
	for body in cargo_area.get_overlapping_bodies():
		if body is Prop:
			total += body.value
	return total


func _rescue_fallen_props() -> void:
	for prop: Prop in props_root.get_children():
		if prop.global_position.y < -10.0:
			prop.teleport(PROP_RESCUE_POINT)


@rpc("authority", "call_local", "unreliable_ordered")
func _receive_state(p_phase: int, p_day: int, p_quota: int, p_time_left: float, p_loaded: int) -> void:
	phase = p_phase as Phase
	day = p_day
	quota = p_quota
	time_left = p_time_left
	loaded_value = p_loaded
	_refresh_hud()


@rpc("authority", "call_local", "reliable")
func _announce(title: String, subtitle: String, sound: String) -> void:
	hud.show_banner(title, subtitle)
	Sfx.play_ui(sound)


func _refresh_hud() -> void:
	hud.update_state(phase, day, quota, time_left, loaded_value, multiplayer.is_server())
	truck_sign.text = "$%d / $%d" % [loaded_value, quota]
	truck_sign.modulate = Color(0.5, 1.0, 0.5) if loaded_value >= quota and quota > 0 else Color.WHITE


# --- Host: spawning ----------------------------------------------------------------------

func _on_player_registered(id: int) -> void:
	if players_root.has_node(str(id)):
		return
	var info: Dictionary = Network.players[id]
	var index := players_root.get_child_count()
	var pos := Vector3(-3.0 + (index % 4) * 2.0, 1.0, -1.5 - floorf(index / 4.0) * 1.5)
	player_spawner.spawn({"id": id, "name": info["name"], "color": info["color"], "pos": pos})


func _on_player_left(id: int) -> void:
	for prop: Prop in props_root.get_children():
		prop.force_release(id)
	var player := get_player(id)
	if player != null:
		player.queue_free()


## Clears all props and puts fresh random ones on the spawn points. Returns their total value.
func _respawn_props() -> int:
	for prop in props_root.get_children():
		prop.queue_free()
	var total := 0
	var big_bag: Array = Items.BIG.duplicate()
	big_bag.shuffle()
	var i := 0
	for marker: Marker3D in $PropSpawns/Big.get_children():
		total += _spawn_prop_at(big_bag[i % big_bag.size()], marker, false)
		i += 1
	for marker: Marker3D in $PropSpawns/Small.get_children():
		total += _spawn_prop_at(Items.SMALL.pick_random(), marker, true)
	return total


func _spawn_prop_at(kind: String, marker: Marker3D, random_yaw: bool) -> int:
	_next_prop_id += 1
	var pos := marker.global_position + Vector3.UP * (Items.bottom_offset(kind) + 0.05)
	var yaw := randf() * TAU if random_yaw else marker.rotation.y
	prop_spawner.spawn({"n": _next_prop_id, "kind": kind, "pos": pos, "yaw": yaw})
	return Items.get_def(kind)["value"]


# --- Everyone: building spawned things from their data ---------------------------------------

func _build_player(data: Dictionary) -> Node:
	var player: Player = PLAYER_SCENE.instantiate()
	player.name = str(data["id"])
	player.peer_id = data["id"]
	player.player_name = data["name"]
	player.player_color = data["color"]
	player.sync_pos = data["pos"]
	return player


func _build_prop(data: Dictionary) -> Node:
	var prop: Prop = PROP_SCENE.instantiate()
	prop.name = "Prop%d" % data["n"]
	prop.setup(data["kind"])
	prop.sync_pos = data["pos"]
	prop.sync_rot = Quaternion(Vector3.UP, data["yaw"])
	return prop
