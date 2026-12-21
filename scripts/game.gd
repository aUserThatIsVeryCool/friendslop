class_name Game
extends Node3D
## The lighthouse, the night and the rules.
##
## The host runs everything (fuel, ships, creatures, weather, money) and sends a
## short summary to everyone 5 times a second. The loop:
##   LOBBY -> NIGHT (keep the light on until dawn) -> DAWN (shop) -> NIGHT 2 -> ...
## A season has 7 nights (see season.gd); each night adds something new, and on the last
## night the giant crab comes. Survive it and the season is WON.
## Three shipwrecks in one night and the crew is FIRED: the season starts over.

enum Phase { LOBBY, NIGHT, DAWN, FIRED, WON }

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const PROP_SCENE := preload("res://scenes/prop.tscn")
const HERMIT_SCENE := preload("res://scenes/hermit.tscn")
const CREATURE_SCENE := preload("res://scenes/creature.tscn")
const BOSS_SCENE := preload("res://scenes/boss.tscn")
const GULL_SCENE := preload("res://scenes/gull.tscn")
const EEL_SCENE := preload("res://scenes/eel.tscn")
const SHIP_SCENE := preload("res://scenes/ship.tscn")

const NIGHT_LENGTH := 240.0
const MAX_WRECKS := 3
const SHIP_REWARD := 100
const BASE_FUEL_MAX := 100.0
const BASE_GLASS_MAX := 60.0
## Lamp oil burned per second on night 1 (a little more every night).
const BASE_BURN := 1.0
const BASE_BEAM_SPEED := 0.55
const BEAM_HALF_ANGLE := 0.16
const HORN_COOLDOWN := 2.5
const GLASS_REPAIR := 8.0
const MAX_PROPS := 70
const MAX_CREATURES := 14
const STATE_INTERVAL := 0.2
const SUPPLY_DROP_POINT := Vector3(0, 1.0, 31.0)
const BOSS_REWARD := 400
## Where eels lurk: by the jetty and on the other side of the cove.
const EEL_HOMES := [Vector3(6.0, -1.4, 16.5), Vector3(-4.2, -1.4, 18.5)]
const MAX_HERMITS := 3
const BUCKETS := 2
## The night can't end while the giant crab is still around (the clock waits here).
const BOSS_HOLD_TIME := NIGHT_LENGTH - 21.0

## The dawn shop. Each upgrade can be bought up to "max" times; the price goes up each time.
const UPGRADES := {
	"big_tank": {"name": "Big Tank", "text": "The lamp holds 50 more oil.", "cost": 150, "max": 2},
	"clean_wick": {"name": "Clean Wick", "text": "The lamp burns 25% less oil.", "cost": 200, "max": 2},
	"wide_lens": {"name": "Wide Lens", "text": "Wider beams scare more creatures.", "cost": 175, "max": 2},
	"thick_glass": {"name": "Thick Glass", "text": "The lamp glass takes 40 more hits.", "cost": 150, "max": 2},
	"supply_contract": {"name": "Supply Contract", "text": "Oil supply drops come more often.", "cost": 175, "max": 2},
	"fast_motor": {"name": "Fast Lens Motor", "text": "The beams sweep around 30% faster.", "cost": 125, "max": 2},
	"sea_legs": {"name": "Sea Legs", "text": "Keepers get blown around much less.", "cost": 100, "max": 1},
	"big_horn": {"name": "Big Horn", "text": "One horn blast guides ships 4 s longer.", "cost": 125, "max": 1},
	"toolbox": {"name": "Toolbox", "text": "Freeing the jammed clockwork goes 75% faster.", "cost": 125, "max": 1},
	"fast_oars": {"name": "Long Oars", "text": "The rowboat goes 25% faster.", "cost": 100, "max": 2},
}

# --- Shared state: the host's copy is the real one, everyone else gets updates. ---
var phase := Phase.LOBBY
var night := 1
var night_time := 0.0
var fuel := BASE_FUEL_MAX
var glass := BASE_GLASS_MAX
var money := 0
var wrecks := 0
var ships_saved := 0
var night_earned := 0
var nights_survived := 0
## This season so far.
var season_saved := 0
var season_wrecks := 0
var season_earned := 0
var boss_beaten := false
var storm := 0.15
var fog := 0.0
var dawn := 0.35
var wind := Vector3.ZERO
var beam_angle := 0.0
## Seconds left on the last fog horn blast.
var horn_left := 0.0
## Upgrade id -> how many times it was bought.
var owned: Dictionary = {}
## The 3 upgrades on sale at dawn ("" = sold).
var offers: Array = []
## Short warning for the HUD ("Ship in danger!").
var alert := ""
## Host: this season's id in the save file (see season_save.gd), and whether it was continued from a save
## and no night has been played since (the host's invite card then shows at dawn too).
var season_id := ""
var continued := false
## What each keeper did this season, by name (crew_stats.gd). Clients get it when the season ends.
var crew_stats: Dictionary = {}

# --- Host only ---
var _state_timer := 0.0
var _next_id := 0
var _horn_cooldown := 0.0
var _fog_events: Array[Vector2] = []
var _fog_active := false
var _ship_timer := 0.0
var _creature_timer := 0.0
var _supply_timer := 0.0
var _lightning_timer := 0.0
var _gust_timer := 0.0
var _gust_left := 0.0
var _wind_angle := 0.0
var _housekeeping_timer := 0.0
var _glass_was_broken := false
var _fuel_warned := false
## Tonight's events from the season plan: [time, kind], sorted by time.
var _events: Array = []
var _boss_spawned := false
var _boss_hold_told := false
var _last_swim: Dictionary = {}  # peer id -> when they were last seen swimming (to count falls into the sea)

@onready var players_root: Node3D = $Players
@onready var props_root: Node3D = $Props
@onready var creatures_root: Node3D = $Creatures
@onready var ships_root: Node3D = $Ships
@onready var player_spawner: MultiplayerSpawner = $PlayerSpawner
@onready var prop_spawner: MultiplayerSpawner = $PropSpawner
@onready var creature_spawner: MultiplayerSpawner = $CreatureSpawner
@onready var ship_spawner: MultiplayerSpawner = $ShipSpawner
@onready var storage: Area3D = $Cottage/Storage
@onready var lamp: Node3D = $Tower/Lamp
@onready var weather: Node3D = $Weather
@onready var hud: Hud = $HUD
@onready var hazards: Hazards = $Hazards
@onready var sites: Sites = $Sites
@onready var boat: Rowboat = $Rowboat


func _ready() -> void:
	add_to_group("game")
	# Spawners tell every computer how to build things from a small data packet.
	player_spawner.spawn_function = _build_player
	prop_spawner.spawn_function = _build_prop
	creature_spawner.spawn_function = _build_creature
	ship_spawner.spawn_function = _build_ship
	$SpectatorCamera.look_at_from_position(Vector3(22, 16, 26), Vector3(0, 7, 0))

	if multiplayer.is_server():
		Network.player_registered.connect(_on_player_registered)
		Network.player_left.connect(_on_player_left)
		for id: int in Network.players:
			_on_player_registered(id)
		_restock_oil(5, true)
		_restock_buckets()
		_wind_angle = randf() * TAU
		season_id = SeasonSave.new_id()
		if not Network.season_to_continue.is_empty():
			_continue_season(Network.season_to_continue)
			Network.season_to_continue = {}
	hud.update_state(self)


func get_player(id: int) -> Player:
	return players_root.get_node_or_null(str(id)) as Player


# --- Numbers that depend on upgrades (everyone can work these out) ------------------------------

func level(upgrade: String) -> int:
	return owned.get(upgrade, 0)


func fuel_max() -> float:
	return BASE_FUEL_MAX + 50.0 * level("big_tank")


func glass_max() -> float:
	return BASE_GLASS_MAX + 40.0 * level("thick_glass")


func burn_rate() -> float:
	return BASE_BURN * (1.0 + 0.08 * (night - 1)) * pow(0.75, level("clean_wick"))


func beam_speed() -> float:
	return BASE_BEAM_SPEED * (1.0 + 0.3 * level("fast_motor"))


func beam_width() -> float:
	return 1.0 + 0.35 * level("wide_lens")


func supply_interval() -> float:
	return 45.0 * pow(0.7, level("supply_contract"))


func horn_duration() -> float:
	return 6.0 + 4.0 * level("big_horn")


func upgrade_cost(upgrade: String) -> int:
	return UPGRADES[upgrade]["cost"] * (level(upgrade) + 1)


# --- Questions other scripts ask -----------------------------------------------------------------

func wind_force() -> Vector3:
	return wind


func lamp_lit() -> bool:
	return fuel > 0.0 and glass > 0.0


func fog_is_thick() -> bool:
	return fog > 0.5


## How fast the lens turns right now (it stops when the clockwork is jammed).
func lens_speed() -> float:
	return beam_speed() if hazards.clockwork_ok else 0.0


## Ships need the lamp normally, but in thick fog only the horn helps.
## When the clockwork is jammed the lens is stuck: only ships the beams point at see the light.
func ship_can_see_light(pos: Vector3) -> bool:
	if fog_is_thick():
		return horn_left > 0.0
	if not lamp_lit():
		return false
	if hazards.clockwork_ok:
		return true
	var offset := pos - Layout.LAMP_POS
	var yaw := atan2(-offset.x, -offset.z)
	return absf(angle_difference(yaw, beam_angle)) < 0.5 or absf(angle_difference(yaw, beam_angle + PI)) < 0.5


## Is a point lit by one of the two sweeping beams?
func is_in_beam(pos: Vector3) -> bool:
	if not lamp_lit():
		return false
	var offset := pos - Layout.LAMP_POS
	var distance := Vector2(offset.x, offset.z).length()
	if distance < Layout.GLASS_RADIUS or distance > 56.0:
		return false
	var yaw := atan2(-offset.x, -offset.z)
	var half := BEAM_HALF_ANGLE * beam_width()
	return absf(angle_difference(yaw, beam_angle)) < half or absf(angle_difference(yaw, beam_angle + PI)) < half


## Text shown when a keeper stands at the lamp.
func lamp_hint(held: Prop) -> String:
	if held != null and is_instance_valid(held) and held.fuel > 0.0:
		return "{interact} Pour the oil into the lamp (+%d)" % roundi(held.fuel)
	if glass < glass_max():
		return "{interact} Repair the lamp glass (%d%%)" % roundi(glass / glass_max() * 100.0)
	return "The lamp: oil %d%%. Bring more oil cans up here!" % roundi(fuel / fuel_max() * 100.0)


# --- Host: things that happen ------------------------------------------------------------------------

func damage_glass(amount: float) -> void:
	if phase != Phase.NIGHT:
		return
	glass = maxf(0.0, glass - amount * (1.0 if level("thick_glass") == 0 else 0.85))
	if glass <= 0.0 and not _glass_was_broken:
		_glass_was_broken = true
		_announce.rpc("THE GLASS IS SMASHED!", "The wind blew the lamp out. Chase the creatures off and repair it {interact}.", "crash")


func creature_defeated(creature: Node) -> void:
	if creature is Hermit:
		Network.system_message("The hermit crab sank back into the deep.")


func boss_reached_top() -> void:
	_announce.rpc("THE GIANT CRAB IS ON THE GALLERY!",
		"Everyone up to the lamp! Whack it {shove} together (or throw heavy things) to push it off!", "lamp_out")


func boss_pushed_off(count: int, total: int) -> void:
	if count < total:
		_announce.rpc("PUSHED OFF!  (%d/%d)" % [count, total], "It fell into the sea... and it's coming back, angrier.", "crash")


func boss_defeated() -> void:
	boss_beaten = true
	money += BOSS_REWARD
	night_earned += BOSS_REWARD
	season_earned += BOSS_REWARD
	_announce.rpc("THE GIANT CRAB IS BEATEN!", "It sinks into the deep. The Lighthouse Authority pays a $%d bonus!" % BOSS_REWARD, "win")
	_send_state()


## Host: a keeper yelled. Seagulls nearby get scared and drop what they carry.
func on_keeper_yelled(player: Node3D) -> void:
	for gull: Gull in get_tree().get_nodes_in_group("gulls"):
		if gull.global_position.distance_to(player.global_position) < Gull.SCARE_RANGE:
			gull.scare()


## Everyone: a rogue wave hits the island.
@rpc("authority", "call_local", "reliable")
func rogue_wave_hit(travel: Vector3) -> void:
	Sfx.play_ui("wave_crash", 2.0)
	var me := get_player(multiplayer.get_unique_id())
	if me != null and not Layout.is_sheltered(me.global_position + Vector3.UP * 0.5) and boat.seat_of(me.peer_id) < 0:
		me.receive_shove(travel * 9.0 + Vector3.UP * 4.5)


func ship_passed(ship: Ship) -> void:
	ships_saved += 1
	season_saved += 1
	money += SHIP_REWARD
	night_earned += SHIP_REWARD
	season_earned += SHIP_REWARD
	_play_at.rpc(ship.global_position, "ship_bell", 0.0)
	Network.system_message("A ship passed safely: +$%d" % SHIP_REWARD)


func ship_wrecked(ship: Ship) -> void:
	if phase != Phase.NIGHT:
		return
	wrecks += 1
	season_wrecks += 1
	_play_at.rpc(ship.global_position, "wreck", 10.0)
	# Light things drift toward the cove; the valuables stay at the wreck.
	for i in randi_range(2, 4):
		var offset := Vector3(randf_range(-3, 3), 1.0 + i * 0.4, randf_range(-3, 3))
		spawn_prop(["crate", "crate", "oil", "bottle", "lifebuoy"].pick_random(), ship.global_position + offset, randf() * TAU)
	sites.add_wreck(ship.global_position)
	if wrecks >= MAX_WRECKS:
		_fire_crew()
	else:
		_announce.rpc("SHIPWRECK!  (%d/%d)" % [wrecks, MAX_WRECKS],
			"Some cargo drifts toward the cove. The treasure lies at the wreck to the %s: row out for it!" \
			% Layout.compass(ship.global_position), "lamp_out")


# --- Host: what each keeper did (for the results at the end of the season) -------------------------------

## Host: counts something a keeper did (see crew_stats.gd). Frozen once the season is over.
func tally(peer_id: int, stat: String, amount := 1) -> void:
	if multiplayer.is_server() and not season_over() and Network.players.has(peer_id):
		CrewStats.add(crew_stats, Network.get_player_name(peer_id), stat, amount)


## A keeper shoved another keeper (they tell the host, since the shove goes straight to the other keeper).
@rpc("any_peer", "call_local", "reliable")
func keeper_shoved() -> void:
	tally(Network.sender_id(), "shoves")


## Host: counts each fall into the sea (a swim counts again after a few seconds on dry land).
func _count_swims() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for player: Player in players_root.get_children():
		if player.sync_anim != Player.Anim.SWIM:
			continue
		if now - float(_last_swim.get(player.peer_id, -100.0)) > 4.0:
			tally(player.peer_id, "swims")
		_last_swim[player.peer_id] = now


## The season is won, or the crew is fired: the results screen shows.
func season_over() -> bool:
	return phase == Phase.FIRED or phase == Phase.WON


## Signing the keeper's logbook in the cottage (or pressing R): the host starts the night (or a
## new season); everyone else marks themselves ready on the crew board, or takes it back.
@rpc("any_peer", "call_local", "reliable")
func request_sign() -> void:
	if not multiplayer.is_server():
		return
	var id := Network.sender_id()
	if id == 1:
		match phase:
			Phase.LOBBY, Phase.DAWN:
				_start_night()
			Phase.FIRED, Phase.WON:
				_reset_run()
			_:
				return
	elif phase == Phase.LOBBY or phase == Phase.DAWN:
		Network.set_ready(id, not Network.is_ready(id))
	else:
		return
	_play_at.rpc(Layout.LOGBOOK_POS, "scribble", 0.0)


## Can people sign the logbook right now (between nights)?
func signing_open() -> bool:
	return phase != Phase.NIGHT


## Someone pressed [E] at a station: the lamp, the horn, the clockwork, the rain barrel, or near a fire.
@rpc("any_peer", "call_local", "reliable")
func request_interact(station: String) -> void:
	if not multiplayer.is_server():
		return
	var id := Network.sender_id()
	var player := get_player(id)
	if player == null:
		return
	match station:
		"lamp":
			if player.global_position.distance_to(Layout.LAMP_POS) > 3.6:
				return
			var can := _held_fuel(id)
			if can != null:
				fuel = minf(fuel_max(), fuel + can.fuel)
				_fuel_warned = false
				tally(id, "oil")
				can.release_everyone()
				can.queue_free()
				_play_at.rpc(Layout.LAMP_POS, "glug", 0.0)
				_send_state()
			elif glass < glass_max():
				glass = minf(glass_max(), glass + GLASS_REPAIR)
				tally(id, "glass")
				if glass >= glass_max() * 0.5:
					_glass_was_broken = false
				_play_at.rpc(Layout.LAMP_POS, "hammer", 0.0)
				_send_state()
		"horn":
			if player.global_position.distance_to(Layout.HORN_POS) > 3.6 or _horn_cooldown > 0.0:
				return
			_horn_cooldown = HORN_COOLDOWN
			horn_left = horn_duration()
			tally(id, "horn")
			_play_at.rpc(Layout.HORN_POS, "horn", 8.0)
			_send_state()
		"clockwork":
			if player.global_position.distance_to(Layout.CLOCKWORK_POS) < 3.0:
				hazards.repair(id)
		"rain_barrel":
			var bucket := _held_prop(id, "bucket")
			if bucket != null and not bucket.water and player.global_position.distance_to(Layout.RAIN_BARREL_POS) < 3.0:
				bucket.water = true
				_play_at.rpc(bucket.global_position, "fill", 0.0)
		"douse":
			var bucket := _held_prop(id, "bucket")
			if bucket != null and bucket.water and hazards.douse(player):
				bucket.water = false
				tally(id, "fires")
				_send_state()


## Someone pressed 1, 2 or 3 in the dawn shop.
@rpc("any_peer", "call_local", "reliable")
func request_buy(slot: int) -> void:
	if not multiplayer.is_server() or phase != Phase.DAWN or slot < 0 or slot >= offers.size():
		return
	var upgrade: String = offers[slot]
	if upgrade.is_empty():
		return
	var cost := upgrade_cost(upgrade)
	if money < cost:
		Network.system_message("Not enough money for %s ($%d)." % [UPGRADES[upgrade]["name"], cost])
		return
	money -= cost
	owned[upgrade] = level(upgrade) + 1
	offers[slot] = ""
	fuel = minf(fuel, fuel_max())
	glass = glass_max()
	Network.system_message("%s bought %s!" % [Network.get_player_name(Network.sender_id()), UPGRADES[upgrade]["name"]])
	_play_at.rpc(Layout.LAMP_POS, "cash", 0.0)
	_save_season()
	_send_state()


# --- Host: the night -----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_horn_cooldown -= delta
	horn_left = maxf(0.0, horn_left - delta)
	if lamp_lit():
		beam_angle = wrapf(beam_angle + lens_speed() * delta, -PI, PI)

	if phase == Phase.NIGHT:
		_run_night(delta)
	_update_wind(delta)

	_housekeeping_timer -= delta
	if _housekeeping_timer <= 0.0:
		_housekeeping_timer = 0.5
		_collect_salvage()
		_rescue_lost_props()
		_count_swims()

	_state_timer -= delta
	if _state_timer <= 0.0:
		_send_state()


func _run_night(delta: float) -> void:
	night_time += delta
	# On the boss night, dawn waits until the giant crab is gone.
	if _boss_spawned and not boss_beaten and night_time > BOSS_HOLD_TIME \
			and get_tree().get_first_node_in_group("boss") != null:
		night_time = BOSS_HOLD_TIME
		if not _boss_hold_told:
			_boss_hold_told = true
			Network.system_message("The sun won't rise while the giant crab is on the tower!")
	var progress := night_time / NIGHT_LENGTH
	var plan := Season.night_plan(night)

	if lamp_lit():
		fuel = maxf(0.0, fuel - burn_rate() * delta)
		if fuel <= 0.0:
			_announce.rpc("THE LAMP IS OUT!", "No more oil. Bring oil cans from the cottage up to the lamp, quick!", "lamp_out")
	if fuel < fuel_max() * 0.2 and fuel > 0.0 and not _fuel_warned:
		_fuel_warned = true
		Network.system_message("The lamp is running low on oil!")

	# The storm builds up during the night, then calms down as dawn comes.
	var calm := clampf((night_time - (NIGHT_LENGTH - 20.0)) / 20.0, 0.0, 1.0)
	var storm_start := minf(0.25 + 0.1 * night, 0.7)
	var storm_peak := minf(0.6 + 0.12 * night, 1.0)
	storm = lerpf(lerpf(storm_start, storm_peak, progress), 0.2, calm)
	dawn = calm * 0.7

	# Fog banks.
	var fog_now := false
	for event in _fog_events:
		if night_time >= event.x and night_time < event.y:
			fog_now = true
	if fog_now and not _fog_active:
		_announce.rpc("FOG IS ROLLING IN", "Ships can't see the lamp! Sound the fog horn in the fog signal house {interact}.", "horn")
	elif not fog_now and _fog_active:
		Network.system_message("The fog is lifting.")
	_fog_active = fog_now
	fog = move_toward(fog, 1.0 if fog_now else 0.0, delta / 4.0)

	# Tonight's events (buoys, gulls, breakdowns, fires, waves, the boss...).
	while not _events.is_empty() and night_time >= float(_events[0][0]):
		var event: Array = _events.pop_front()
		_start_event(event[1])

	# Ships.
	_ship_timer -= delta
	if _ship_timer <= 0.0 and night_time < NIGHT_LENGTH - 30.0:
		_ship_timer = randf_range(34.0, 44.0)
		_spawn_ship()

	# Brine crabs. Darkness draws more of them.
	var swarm: int = plan["crabs"]
	_creature_timer -= delta
	if _creature_timer <= 0.0 and night_time > 12.0 and night_time < NIGHT_LENGTH - 15.0:
		var interval := maxf(3.5, 11.0 - 1.5 * swarm) * randf_range(0.8, 1.2)
		_creature_timer = interval * (1.0 if lamp_lit() else 0.6)
		# More keepers = more creatures (a solo keeper faces fewer).
		var cap := mini(MAX_CREATURES, 2 + 2 * swarm + Network.players.size())
		if get_tree().get_nodes_in_group("crabs").size() < cap:
			_spawn_crab()

	# Oil supply drops off the cove.
	_supply_timer -= delta
	if _supply_timer <= 0.0:
		_supply_timer = supply_interval()
		for i in 2:
			spawn_prop("oil", SUPPLY_DROP_POINT + Vector3(randf_range(-4, 4), i * 0.5, randf_range(-1, 3)), randf() * TAU)
		_play_at.rpc(SUPPLY_DROP_POINT, "ship_bell", 4.0)
		Network.system_message("Oil cans are drifting into the cove.")

	# Lightning flashes (the ones that start fires are events).
	_lightning_timer -= delta
	if _lightning_timer <= 0.0 and storm > 0.45:
		_lightning_timer = randf_range(6.0, 18.0) * (1.5 - storm)
		_lightning.rpc()

	alert = _make_alert()

	if night_time >= NIGHT_LENGTH:
		_end_night()


## Plans tonight's events from the season plan, spread over the night (never two at once).
func _plan_events() -> void:
	_events.clear()
	var plan := Season.night_plan(night)
	_schedule("buoy", plan["buoys"], 0.12, 0.7)
	_schedule("gulls", plan["gulls"], 0.1, 0.85)
	_schedule("clockwork", plan["clockwork"], 0.25, 0.8)
	_schedule("hermit", plan["hermits"], 0.15, 0.8)
	_schedule("fire", plan["fires"], 0.2, 0.85)
	_schedule("wave", plan["waves"], 0.35, 0.8)
	if plan["boss"]:
		_events.append([0.18 * NIGHT_LENGTH, "boss"])
	_events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in range(1, _events.size()):
		_events[i][0] = maxf(_events[i][0], _events[i - 1][0] + 8.0)


func _schedule(kind: String, count: int, from: float, to: float) -> void:
	for i in count:
		var t := lerpf(from, to, (i + randf_range(0.15, 0.85)) / count)
		_events.append([t * NIGHT_LENGTH, kind])


func _start_event(kind: String) -> void:
	match kind:
		"buoy":
			sites.add_buoy()
		"gulls":
			var flock := 2 if night >= 5 else 1
			var angle := randf_range(-PI, PI)
			for i in flock:
				var a := angle + i * 0.4
				_spawn_creature("gull", Vector3(sin(a) * 60.0, 14.0 + i, cos(a) * 60.0), a)
			_announce.rpc("SEAGULLS!", "They steal oil cans left outside. Yell {yell} near them or whack them {shove}!", "pop")
		"clockwork":
			hazards.jam_clockwork("THE CLOCKWORK JAMMED!")
		"hermit":
			if get_tree().get_nodes_in_group("hermits").size() < MAX_HERMITS:
				var angle := _sea_angle()
				spawn_prop("hermit", Vector3(sin(angle), 0, cos(angle)) * 30.0, 0.0)
				Network.system_message("A heavy hermit crab is crawling out of the sea to the %s. It takes two keepers to pry it off the glass!" \
					% Layout.compass(Vector3(sin(angle), 0, cos(angle))))
		"fire":
			hazards.lightning_fire()
		"wave":
			hazards.start_wave()
		"boss":
			_boss_spawned = true
			var angle := _sea_angle()
			_spawn_creature("boss", Vector3(sin(angle), 0, cos(angle)) * 46.0, angle)
			_announce.rpc("THE GIANT CRAB!", "Something huge is wading out of the sea to the %s..." \
				% Layout.compass(Vector3(sin(angle), 0, cos(angle))), "lamp_out")


## A direction around the island, not straight up the cove, and not through the buildings.
func _sea_angle() -> float:
	var angle := randf_range(-PI, PI)
	if absf(angle) < 0.35:
		angle = 0.35 * signf(angle + 0.001) + angle
	return Layout.clear_approach(angle)


func _update_wind(delta: float) -> void:
	_wind_angle += delta * 0.03
	_gust_timer -= delta
	_gust_left -= delta
	if phase == Phase.NIGHT and _gust_timer <= 0.0 and storm > 0.35:
		_gust_timer = randf_range(9.0, 18.0)
		_gust_left = 2.5
		_play_ui.rpc("gust")
	var strength := storm * 5.0
	if _gust_left > 0.0:
		strength += 8.0 + storm * 10.0
	var target := Vector3(sin(_wind_angle), 0, cos(_wind_angle)) * strength
	wind = wind.lerp(target, 1.0 - exp(-3.0 * delta))


func _make_alert() -> String:
	var parts: PackedStringArray = []
	var boss: Boss = get_tree().get_first_node_in_group("boss")
	if boss != null and boss.state == Boss.State.ATTACK:
		parts.append("THE GIANT CRAB IS SMASHING THE GLASS!")
	if fog_is_thick():
		parts.append("FOG: ships need the fog horn!" if horn_left <= 0.0 else "FOG: horn blast %ds" % ceili(horn_left))
	for ship: Ship in ships_root.get_children():
		if ship.in_danger_zone() and ship.lost > 0.05:
			parts.append("A SHIP IS LOST NEAR THE REEF!")
			break
	if not lamp_lit():
		parts.append("THE LAMP IS OUT!")
	elif fuel < fuel_max() * 0.2:
		parts.append("Lamp oil low!")
	if glass < glass_max() * 0.35:
		parts.append("The glass is cracking!" if glass > 0.0 else "The glass is smashed!")
	if not hazards.clockwork_ok:
		parts.append("CLOCKWORK JAMMED: the lens is stuck!")
	if not hazards.fires.is_empty():
		parts.append("FIRE!")
	if hazards.wave_left > 0.0:
		parts.append("ROGUE WAVE IN %ds: GET INSIDE!" % ceili(hazards.wave_left))
	for hermit: Hermit in get_tree().get_nodes_in_group("hermits"):
		if hermit.brain == Hermit.Brain.LATCHED:
			parts.append("A hermit crab is on the glass!")
			break
	return "   ".join(parts)


func _start_night() -> void:
	phase = Phase.NIGHT
	continued = false
	Network.clear_ready()
	night_time = 0.0
	wrecks = 0
	ships_saved = 0
	night_earned = 0
	fog = 0.0
	_fog_active = false
	_glass_was_broken = false
	_fuel_warned = false
	_boss_spawned = false
	_boss_hold_told = false
	_ship_timer = 12.0
	_creature_timer = 4.0
	_supply_timer = 25.0
	_lightning_timer = 10.0
	_gust_timer = 15.0
	hazards.reset()
	var plan := Season.night_plan(night)
	_fog_events.clear()
	if night == 1:
		_fog_events.append(Vector2(0.55, 0.55) * NIGHT_LENGTH + Vector2(0, 35))
	else:
		for i in int(plan["fog"]):
			var start := randf_range(0.15, 0.8) * NIGHT_LENGTH
			_fog_events.append(Vector2(start, start + randf_range(30.0, 45.0)))
	_plan_events()
	for i in mini(int(plan["eels"]), EEL_HOMES.size()):
		var home: Vector3 = EEL_HOMES[i]
		_spawn_creature("eel", home, 0.0, {"home": home})
	var title := "NIGHT %d / %d" % [night, Season.NIGHTS]
	if Season.is_boss_night(night):
		title = "THE LAST NIGHT"
	_announce.rpc(title, "%s  (%d wrecks and you're fired.)" % [plan["new"], MAX_WRECKS], "ship_bell")
	_send_state()


func _end_night() -> void:
	nights_survived += 1
	_clear_creatures_and_ships()
	hazards.reset()
	alert = ""
	fog = 0.0
	_fog_active = false
	_events.clear()
	if night >= Season.NIGHTS:
		_win_season()
		return
	phase = Phase.DAWN
	dawn = 1.0
	storm = 0.1
	glass = glass_max()
	_restock_oil(3 + level("supply_contract"), false)
	_restock_buckets()
	offers = _roll_offers()
	_announce.rpc("DAWN: NIGHT %d SURVIVED!" % night,
		"Ships saved: %d   Wrecks: %d   Earned tonight: $%d" % [ships_saved, wrecks, night_earned], "win")
	night += 1
	_save_season()
	_send_state()


## The last night is over: the season is won.
func _win_season() -> void:
	phase = Phase.WON
	SeasonSave.delete(season_id)
	dawn = 1.0
	storm = 0.05
	glass = glass_max()
	_announce.rpc("THE SEASON IS OVER: YOU DID IT!",
		"%d nights, %d ships saved, $%d earned%s." % [Season.NIGHTS, season_saved, season_earned,
			", and the giant crab is gone" if boss_beaten else ""], "win")
	_send_state()


func _fire_crew() -> void:
	phase = Phase.FIRED
	SeasonSave.delete(season_id)
	alert = ""
	dawn = 0.5
	_events.clear()
	_clear_creatures_and_ships()
	hazards.reset()
	_announce.rpc("YOU'RE FIRED!", "Three ships wrecked in one night. You kept the light for %d night(s)." % nights_survived, "lose")
	_send_state()


## After being fired (or after winning): a brand new season.
func _reset_run() -> void:
	phase = Phase.LOBBY
	Network.clear_ready()
	season_id = SeasonSave.new_id()
	continued = false
	night = 1
	nights_survived = 0
	season_saved = 0
	season_wrecks = 0
	season_earned = 0
	boss_beaten = false
	crew_stats.clear()
	_last_swim.clear()
	money = 0
	owned.clear()
	offers.clear()
	fuel = fuel_max()
	glass = glass_max()
	storm = 0.15
	dawn = 0.35
	fog = 0.0
	hazards.reset()
	sites.reset()
	boat.reset()
	_clear_creatures_and_ships()
	for prop in props_root.get_children():
		prop.queue_free()
	_restock_oil(5, true)
	_restock_buckets()
	_announce.rpc("A NEW SEASON", "The Lighthouse Authority hired a new crew. (It's you again.)", "bell")
	_send_state()


# --- Host: saving and continuing the season (season_save.gd) --------------------------------------------

## Saves where the season stands (at dawn and after each purchase).
func _save_season() -> void:
	if phase != Phase.DAWN:
		return
	var crew: Array[String] = []
	for id: int in Network.players:
		if id != multiplayer.get_unique_id():
			crew.append(Network.get_player_name(id))
	SeasonSave.write({
		"id": season_id, "night": night, "money": money, "owned": owned, "offers": offers, "fuel": fuel,
		"nights_survived": nights_survived, "season_saved": season_saved, "season_wrecks": season_wrecks,
		"season_earned": season_earned, "boss_beaten": boss_beaten, "crew": crew, "stats": crew_stats,
	})


## Picks a saved season back up: the morning before its next night, with the dawn shop open.
func _continue_season(save: Dictionary) -> void:
	season_id = save["id"]
	continued = true
	night = save["night"]
	money = save["money"]
	owned = save["owned"]
	offers = save["offers"]
	nights_survived = save["nights_survived"]
	season_saved = save["season_saved"]
	season_wrecks = save["season_wrecks"]
	season_earned = save["season_earned"]
	boss_beaten = save["boss_beaten"]
	crew_stats = save.get("stats", {})
	fuel = clampf(save["fuel"], fuel_max() * 0.25, fuel_max())
	glass = glass_max()
	phase = Phase.DAWN
	dawn = 1.0
	storm = 0.1
	_announce.rpc("THE SEASON GOES ON", "%s is next. Spend your $%d at the dawn shop, then sign the logbook." \
		% [SeasonSave.night_name(night), money], "bell")


func _roll_offers() -> Array:
	var choices: Array = []
	for upgrade: String in UPGRADES:
		if level(upgrade) < UPGRADES[upgrade]["max"]:
			choices.append(upgrade)
	choices.shuffle()
	var result: Array = choices.slice(0, 3)
	while result.size() < 3:
		result.append("")
	return result


func _clear_creatures_and_ships() -> void:
	for creature in creatures_root.get_children():
		creature.queue_free()
	for ship in ships_root.get_children():
		ship.queue_free()
	for hermit: Hermit in get_tree().get_nodes_in_group("hermits"):
		hermit.release_everyone()
		hermit.queue_free()


## Salvage dropped in the storage room turns into money.
func _collect_salvage() -> void:
	for body in storage.get_overlapping_bodies():
		var prop := body as Prop
		if prop == null or prop.value <= 0 or prop.is_queued_for_deletion():
			continue
		money += prop.value
		night_earned += prop.value
		season_earned += prop.value
		tally(prop.last_holder, "salvage", prop.value)
		_play_at.rpc(prop.global_position, "cash", 0.0)
		Network.system_message("Salvaged %s: +$%d" % [prop.display_name, prop.value])
		prop.release_everyone()
		prop.queue_free()


## Things that drift far out to sea (or fall through the world) come back on the current.
func _rescue_lost_props() -> void:
	for prop: Prop in props_root.get_children():
		if prop is Hermit or prop.boat_slot >= 0 or prop.carrier != null:
			continue
		if Layout.flat_distance(prop.global_position) > 75.0 or prop.global_position.y < -15.0:
			prop.release_everyone()
			prop.teleport(SUPPLY_DROP_POINT + Vector3(randf_range(-5, 5), 1.0, randf_range(0, 4)))


func _held_fuel(id: int) -> Prop:
	for prop: Prop in props_root.get_children():
		if prop.fuel > 0.0 and prop.is_held_by(id) and not prop.is_queued_for_deletion():
			return prop
	return null


func _held_prop(id: int, kind: String) -> Prop:
	for prop: Prop in props_root.get_children():
		if prop.kind == kind and prop.is_held_by(id) and not prop.is_queued_for_deletion():
			return prop
	return null


# --- Input (R to sign the logbook from anywhere, 1/2/3 to buy) --------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if hud.blocks_input():
		return
	if event.is_action_pressed("start_shift"):
		request_sign.rpc_id(1)
	elif phase == Phase.DAWN:
		for slot in 3:
			if event.is_action_pressed("buy_%d" % (slot + 1)):
				request_buy.rpc_id(1, slot)


# --- Sharing the state ----------------------------------------------------------------------------------

## A short line about the game ("Night 3 of 7"), for the list of games on the local network.
func status_line() -> String:
	match phase:
		Phase.LOBBY:
			return "In the lobby"
		Phase.NIGHT:
			return "Night %d of %d" % [night, Season.NIGHTS]
		Phase.DAWN:
			return "Dawn, before night %d" % night
		Phase.FIRED:
			return "Just got fired"
	return "Season won"


func _send_state() -> void:
	_state_timer = STATE_INTERVAL
	Network.status_text = status_line()
	_receive_state.rpc({
		"phase": phase, "night": night, "time": night_time, "fuel": fuel, "glass": glass,
		"money": money, "wrecks": wrecks, "saved": ships_saved, "earned": night_earned,
		"survived": nights_survived, "storm": storm, "fog": fog, "dawn": dawn, "wind": wind,
		"beam": beam_angle, "horn": horn_left, "owned": owned, "offers": offers, "alert": alert,
		"season": [season_saved, season_wrecks, season_earned], "boss_beaten": boss_beaten,
		"hazards": hazards.get_state(), "sites": sites.get_state(), "clock": Ocean.local_clock(),
		"stats": crew_stats if season_over() else {},
	})


@rpc("authority", "call_local", "unreliable_ordered")
func _receive_state(state: Dictionary) -> void:
	if not multiplayer.is_server():
		phase = state["phase"]
		night = state["night"]
		night_time = state["time"]
		fuel = state["fuel"]
		glass = state["glass"]
		money = state["money"]
		wrecks = state["wrecks"]
		ships_saved = state["saved"]
		night_earned = state["earned"]
		nights_survived = state["survived"]
		storm = state["storm"]
		fog = state["fog"]
		dawn = state["dawn"]
		wind = state["wind"]
		beam_angle = state["beam"]
		horn_left = state["horn"]
		owned = state["owned"]
		offers = state["offers"]
		alert = state["alert"]
		var season: Array = state["season"]
		season_saved = season[0]
		season_wrecks = season[1]
		season_earned = season[2]
		boss_beaten = state["boss_beaten"]
		crew_stats = CrewStats.cleaned(state["stats"], SeasonSave.MAX_STATS_KEEPERS)
		hazards.set_state(state["hazards"])
		sites.set_state(state["sites"])
		# Line up the waves with the host's.
		var offset: float = state["clock"] - Ocean.local_clock()
		if absf(offset - Ocean.clock_offset) > 0.5:
			Ocean.clock_offset = offset
		else:
			Ocean.clock_offset = lerpf(Ocean.clock_offset, offset, 0.2)
		lamp.apply_state(lamp_lit(), beam_angle, lens_speed(), beam_width(), false)
		weather.set_targets(storm, fog, dawn, wind)
	hud.update_state(self)


func _process(_delta: float) -> void:
	if multiplayer.is_server():
		lamp.apply_state(lamp_lit(), beam_angle, lens_speed(), beam_width(), true)
		weather.set_targets(storm, fog, dawn, wind)
	_update_music()
	var resistance := 0.6 * level("sea_legs")
	for player: Player in players_root.get_children():
		player.wind_resistance = resistance


## Calm music at night, switching to the danger track when things go wrong.
func _update_music() -> void:
	match phase:
		Phase.LOBBY:
			Music.play("menu", 0.7)
		Phase.NIGHT:
			var danger := not lamp_lit() or glass < glass_max() * 0.35 or creatures_root.get_child_count() >= 6 \
				or get_tree().get_first_node_in_group("boss") != null or hazards.wave_left > 0.0 or hazards.fires.size() >= 2
			if danger:
				Music.set_mix({"night": 0.25, "danger": 0.9})
			else:
				Music.set_mix({"night": 0.8 * (1.0 - dawn)})
		Phase.DAWN, Phase.WON:
			Music.play("dawn", 0.75)
		Phase.FIRED:
			Music.stop()


@rpc("authority", "call_local", "reliable")
func _announce(title: String, subtitle: String, sound: String) -> void:
	hud.show_banner(title, subtitle)
	Sfx.play_ui(sound)


@rpc("authority", "call_local", "unreliable")
func _play_at(pos: Vector3, sound: String, volume_db: float) -> void:
	# Things far out at sea carry further.
	var reach := 120.0 if sound in ["wreck", "ship_bell", "explosion"] else 45.0
	Sfx.play_at(pos, sound, randf_range(0.95, 1.05), volume_db, reach)
	if sound in ["explosion", "crash"]:
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			Player.add_shake(clampf(1.0 - camera.global_position.distance_to(pos) / 25.0, 0.0, 0.8))


@rpc("authority", "call_local", "unreliable")
func _play_ui(sound: String) -> void:
	Sfx.play_ui(sound, -8.0)


@rpc("authority", "call_local", "unreliable")
func _lightning() -> void:
	weather.lightning()


# --- Host: spawning ---------------------------------------------------------------------------------------

func _on_player_registered(id: int) -> void:
	if players_root.has_node(str(id)):
		return
	var info: Dictionary = Network.players[id]
	var index := players_root.get_child_count()
	var pos := Layout.SPAWN_POS + Vector3((index % 2) * 0.7, 0.1, floorf(index / 2.0) * 0.7)  # in the cottage
	# Between nights everyone starts facing the crew board and the logbook; during a night, the door.
	var yaw := PI / 2.0 if signing_open() else -PI / 2.0
	player_spawner.spawn({"id": id, "name": info["name"], "color": info["color"], "pos": pos, "yaw": yaw})


func _on_player_left(id: int) -> void:
	for prop: Prop in props_root.get_children():
		prop.force_release(id)
	boat.free_seat(id)
	var player := get_player(id)
	if player != null:
		player.queue_free()


## Puts oil cans (and maybe a barrel) next to the lamp-oil rack in the cottage.
func _restock_oil(cans: int, with_barrel: bool) -> void:
	var markers := $OilSpawns.get_children()
	for i in cans:
		var marker: Marker3D = markers[i % markers.size()]
		var pos := marker.global_position + Vector3.UP * (Items.bottom_offset("oil") + 0.05 + floori(i / float(markers.size())) * 0.7)
		spawn_prop("oil", pos, randf() * TAU)
	if with_barrel:
		var barrel_spot: Marker3D = $BarrelSpawn
		spawn_prop("barrel", barrel_spot.global_position + Vector3.UP * (Items.bottom_offset("barrel") + 0.05), 0.0)


## Makes sure there are two fire buckets in the tower.
func _restock_buckets() -> void:
	var have := 0
	for prop: Prop in props_root.get_children():
		if prop.kind == "bucket" and not prop.is_queued_for_deletion():
			have += 1
	var markers := $BucketSpawns.get_children()
	for i in range(have, BUCKETS):
		var marker: Marker3D = markers[i % markers.size()]
		spawn_prop("bucket", marker.global_position + Vector3.UP * (Items.bottom_offset("bucket") + 0.05), randf() * TAU)


## Host: puts a new item into the world (on every computer). Returns it.
func spawn_prop(kind: String, pos: Vector3, yaw: float) -> Prop:
	_make_room_for_props()
	_next_id += 1
	return prop_spawner.spawn({"n": _next_id, "kind": kind, "pos": pos, "yaw": yaw}) as Prop


## Too many things floating around? Remove the ones furthest out at sea
## (but not the things waiting at buoys and wrecks, the buckets or the hermit crabs).
func _make_room_for_props() -> void:
	var props := props_root.get_children().filter(func(p: Prop) -> bool:
		return not p.is_queued_for_deletion() and not p.anchored and p.kind != "bucket" and not p is Hermit and p.boat_slot < 0)
	if props_root.get_child_count() < MAX_PROPS or props.is_empty():
		return
	props.sort_custom(func(a: Prop, b: Prop) -> bool:
		return Layout.flat_distance(a.global_position) > Layout.flat_distance(b.global_position))
	var furthest: Prop = props[0]
	furthest.release_everyone()
	furthest.queue_free()


func _spawn_crab() -> void:
	var angle := _sea_angle()
	_spawn_creature("crab", Vector3(sin(angle), 0, cos(angle)) * 42.0, angle)


func _spawn_creature(type: String, pos: Vector3, angle: float, extra := {}) -> void:
	_next_id += 1
	var data := {"n": _next_id, "type": type, "pos": pos, "angle": angle}
	data.merge(extra)
	creature_spawner.spawn(data)


func _spawn_ship() -> void:
	_next_id += 1
	var colors := [Color(0.35, 0.12, 0.1), Color(0.12, 0.2, 0.32), Color(0.15, 0.25, 0.15), Color(0.3, 0.3, 0.32)]
	ship_spawner.spawn({
		"n": _next_id, "angle": randf_range(-PI, PI), "dir": 1.0 if randf() < 0.5 else -1.0,
		"color": colors.pick_random(),
	})


# --- Everyone: building spawned things from their data -------------------------------------------------------

func _build_player(data: Dictionary) -> Node:
	var player: Player = PLAYER_SCENE.instantiate()
	player.name = str(data["id"])
	player.peer_id = data["id"]
	player.player_name = data["name"]
	player.player_color = data["color"]
	player.sync_pos = data["pos"]
	player.sync_yaw = data.get("yaw", 0.0)
	return player


func _build_prop(data: Dictionary) -> Node:
	var scene := HERMIT_SCENE if data["kind"] == "hermit" else PROP_SCENE
	var prop: Prop = scene.instantiate()
	prop.name = "Prop%d" % data["n"]
	prop.setup(data["kind"])
	prop.sync_pos = data["pos"]
	prop.sync_rot = Quaternion(Vector3.UP, data["yaw"])
	return prop


func _build_creature(data: Dictionary) -> Node:
	match data["type"]:
		"boss":
			var boss: Boss = BOSS_SCENE.instantiate()
			boss.name = "Boss%d" % data["n"]
			boss.approach_angle = data["angle"]
			boss.sync_pos = data["pos"]
			boss.sync_yaw = data["angle"]
			return boss
		"gull":
			var gull: Gull = GULL_SCENE.instantiate()
			gull.name = "Gull%d" % data["n"]
			gull.sync_pos = data["pos"]
			gull.sync_yaw = data["angle"]
			return gull
		"eel":
			var eel: Eel = EEL_SCENE.instantiate()
			eel.name = "Eel%d" % data["n"]
			eel.home = data["home"]
			eel.sync_pos = data["pos"]
			return eel
	var creature: Brineling = CREATURE_SCENE.instantiate()
	creature.name = "Brineling%d" % data["n"]
	creature.approach_angle = data["angle"]
	creature.sync_pos = data["pos"]
	creature.sync_yaw = data["angle"]
	return creature


func _build_ship(data: Dictionary) -> Node:
	var ship: Ship = SHIP_SCENE.instantiate()
	ship.name = "Ship%d" % data["n"]
	ship.side_angle = data["angle"]
	ship.heading_sign = data["dir"]
	return ship
