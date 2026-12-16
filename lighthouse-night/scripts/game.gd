class_name Game
extends Node3D
## The lighthouse, the night and the rules.
##
## The host runs everything (fuel, ships, creatures, weather, money) and sends a
## short summary to everyone 5 times a second. The loop:
##   LOBBY -> NIGHT (keep the light on until dawn) -> DAWN (shop) -> NIGHT 2 -> ...
## Three shipwrecks in one night and the crew is FIRED: the run starts over.

enum Phase { LOBBY, NIGHT, DAWN, FIRED }

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const PROP_SCENE := preload("res://scenes/prop.tscn")
const CREATURE_SCENE := preload("res://scenes/creature.tscn")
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

@onready var players_root: Node3D = $Players
@onready var props_root: Node3D = $Props
@onready var creatures_root: Node3D = $Creatures
@onready var ships_root: Node3D = $Ships
@onready var player_spawner: MultiplayerSpawner = $PlayerSpawner
@onready var prop_spawner: MultiplayerSpawner = $PropSpawner
@onready var creature_spawner: MultiplayerSpawner = $CreatureSpawner
@onready var ship_spawner: MultiplayerSpawner = $ShipSpawner
@onready var storage: Area3D = $Tower/Storage
@onready var lamp: Node3D = $Tower/Lamp
@onready var weather: Node3D = $Weather
@onready var hud: Hud = $HUD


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
		_wind_angle = randf() * TAU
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


## Ships need the lamp normally, but in thick fog only the horn helps.
func ship_can_see_light() -> bool:
	if fog_is_thick():
		return horn_left > 0.0
	return lamp_lit()


## Is a point lit by one of the two sweeping beams?
func is_in_beam(pos: Vector3) -> bool:
	if not lamp_lit():
		return false
	var offset := pos - Layout.LAMP_POS
	var distance := Vector2(offset.x, offset.z).length()
	if distance < Layout.GLASS_RADIUS or distance > 48.0:
		return false
	var yaw := atan2(-offset.x, -offset.z)
	var half := BEAM_HALF_ANGLE * beam_width()
	return absf(angle_difference(yaw, beam_angle)) < half or absf(angle_difference(yaw, beam_angle + PI)) < half


## Text shown when a keeper stands at the lamp.
func lamp_hint(held: Prop) -> String:
	if held != null and is_instance_valid(held) and held.fuel > 0.0:
		return "[E] Pour the oil into the lamp (+%d)" % roundi(held.fuel)
	if glass < glass_max():
		return "[E] Repair the lamp glass (%d%%)" % roundi(glass / glass_max() * 100.0)
	return "The lamp: oil %d%%. Bring more oil cans up here!" % roundi(fuel / fuel_max() * 100.0)


# --- Host: things that happen ------------------------------------------------------------------------

func damage_glass(amount: float) -> void:
	if phase != Phase.NIGHT:
		return
	glass = maxf(0.0, glass - amount * (1.0 if level("thick_glass") == 0 else 0.85))
	if glass <= 0.0 and not _glass_was_broken:
		_glass_was_broken = true
		_announce.rpc("THE GLASS IS SMASHED!", "The wind blew the lamp out. Chase the creatures off and repair it [E].", "crash")


func creature_defeated(_creature: Node) -> void:
	pass  # (Room for a bounty later.)


func ship_passed(ship: Ship) -> void:
	ships_saved += 1
	money += SHIP_REWARD
	night_earned += SHIP_REWARD
	_play_at.rpc(ship.global_position, "ship_bell", 0.0)
	Network.system_message("A ship passed the reef safely. The Authority pays $%d." % SHIP_REWARD)


func ship_wrecked(ship: Ship) -> void:
	if phase != Phase.NIGHT:
		return
	wrecks += 1
	_play_at.rpc(ship.global_position, "wreck", 10.0)
	for i in randi_range(4, 6):
		var offset := Vector3(randf_range(-3, 3), 1.0 + i * 0.4, randf_range(-3, 3))
		_spawn_prop(Items.WRECK_LOOT.pick_random(), ship.global_position + offset, randf() * TAU)
	if wrecks >= MAX_WRECKS:
		_fire_crew()
	else:
		_announce.rpc("SHIPWRECK!  (%d/%d)" % [wrecks, MAX_WRECKS],
			"Its cargo is drifting toward the cove. Salvage it for money!", "lamp_out")


## Someone pressed [E] at the lamp or the horn.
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
				can.release_everyone()
				can.queue_free()
				_play_at.rpc(Layout.LAMP_POS, "glug", 0.0)
				_send_state()
			elif glass < glass_max():
				glass = minf(glass_max(), glass + GLASS_REPAIR)
				if glass >= glass_max() * 0.5:
					_glass_was_broken = false
				_play_at.rpc(Layout.LAMP_POS, "hammer", 0.0)
				_send_state()
		"horn":
			if player.global_position.distance_to(Layout.HORN_POS) > 3.6 or _horn_cooldown > 0.0:
				return
			_horn_cooldown = HORN_COOLDOWN
			horn_left = horn_duration()
			_play_at.rpc(Layout.HORN_POS, "horn", 8.0)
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
	_send_state()


# --- Host: the night -----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_horn_cooldown -= delta
	horn_left = maxf(0.0, horn_left - delta)
	if lamp_lit():
		beam_angle = wrapf(beam_angle + beam_speed() * delta, -PI, PI)

	if phase == Phase.NIGHT:
		_run_night(delta)
	_update_wind(delta)

	_housekeeping_timer -= delta
	if _housekeeping_timer <= 0.0:
		_housekeeping_timer = 0.5
		_collect_salvage()
		_rescue_lost_props()

	_state_timer -= delta
	if _state_timer <= 0.0:
		_send_state()


func _run_night(delta: float) -> void:
	night_time += delta
	var progress := night_time / NIGHT_LENGTH

	if lamp_lit():
		fuel = maxf(0.0, fuel - burn_rate() * delta)
		if fuel <= 0.0:
			_announce.rpc("THE LAMP IS OUT!", "No more oil. Bring oil cans up to the lamp room, quick!", "lamp_out")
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
		_announce.rpc("FOG IS ROLLING IN", "Ships can't see the lamp! Sound the fog horn on the middle floor [E].", "horn")
	elif not fog_now and _fog_active:
		Network.system_message("The fog is lifting.")
	_fog_active = fog_now
	fog = move_toward(fog, 1.0 if fog_now else 0.0, delta / 4.0)

	# Ships.
	_ship_timer -= delta
	if _ship_timer <= 0.0 and night_time < NIGHT_LENGTH - 30.0:
		_ship_timer = randf_range(34.0, 44.0)
		_spawn_ship()

	# Creatures. Darkness draws more of them.
	_creature_timer -= delta
	if _creature_timer <= 0.0 and night_time > 12.0 and night_time < NIGHT_LENGTH - 15.0:
		var interval := maxf(3.5, 11.0 - 1.5 * night) * randf_range(0.8, 1.2)
		_creature_timer = interval * (1.0 if lamp_lit() else 0.6)
		# More keepers = more creatures (a solo keeper faces fewer).
		var cap := mini(MAX_CREATURES, 2 + 2 * night + Network.players.size())
		if creatures_root.get_child_count() < cap:
			_spawn_creature()

	# Oil supply drops off the cove.
	_supply_timer -= delta
	if _supply_timer <= 0.0:
		_supply_timer = supply_interval()
		for i in 2:
			_spawn_prop("oil", SUPPLY_DROP_POINT + Vector3(randf_range(-4, 4), i * 0.5, randf_range(-1, 3)), randf() * TAU)
		_play_at.rpc(SUPPLY_DROP_POINT, "ship_bell", 4.0)
		Network.system_message("A supply boat dropped oil cans in the water. The current carries them into the cove.")

	# Lightning (just for show... for now).
	_lightning_timer -= delta
	if _lightning_timer <= 0.0 and storm > 0.45:
		_lightning_timer = randf_range(6.0, 18.0) * (1.5 - storm)
		_lightning.rpc()

	# The glass tells you when it's in trouble.
	alert = _make_alert()

	if night_time >= NIGHT_LENGTH:
		_end_night()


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
	return "   ".join(parts)


func _start_night() -> void:
	if phase == Phase.LOBBY:
		night = 1
	phase = Phase.NIGHT
	night_time = 0.0
	wrecks = 0
	ships_saved = 0
	night_earned = 0
	fog = 0.0
	_fog_active = false
	_glass_was_broken = false
	_fuel_warned = false
	_ship_timer = 12.0
	_creature_timer = 4.0
	_supply_timer = 25.0
	_lightning_timer = 10.0
	_gust_timer = 15.0
	_fog_events.clear()
	if night == 1:
		_fog_events.append(Vector2(0.55, 0.55) * NIGHT_LENGTH + Vector2(0, 35))
	else:
		for i in mini(1 + floori(night / 2.0), 3):
			var start := randf_range(0.15, 0.8) * NIGHT_LENGTH
			_fog_events.append(Vector2(start, start + randf_range(30.0, 45.0)))
	_announce.rpc("NIGHT %d" % night, "Keep the light burning until dawn. %d wrecks and you're fired." % MAX_WRECKS, "ship_bell")
	_send_state()


func _end_night() -> void:
	phase = Phase.DAWN
	nights_survived += 1
	dawn = 1.0
	storm = 0.1
	fog = 0.0
	_fog_active = false
	alert = ""
	_clear_creatures_and_ships()
	glass = glass_max()
	_restock_oil(3 + level("supply_contract"), false)
	offers = _roll_offers()
	_announce.rpc("DAWN: NIGHT %d SURVIVED!" % night,
		"Ships saved: %d   Wrecks: %d   Earned tonight: $%d" % [ships_saved, wrecks, night_earned], "win")
	night += 1
	_send_state()


func _fire_crew() -> void:
	phase = Phase.FIRED
	alert = ""
	dawn = 0.5
	_clear_creatures_and_ships()
	_announce.rpc("YOU'RE FIRED!", "Three ships wrecked in one night. You kept the light for %d night(s)." % nights_survived, "lose")
	_send_state()


## After being fired: a brand new run.
func _reset_run() -> void:
	phase = Phase.LOBBY
	night = 1
	nights_survived = 0
	money = 0
	owned.clear()
	offers.clear()
	fuel = fuel_max()
	glass = glass_max()
	storm = 0.15
	dawn = 0.35
	fog = 0.0
	for prop in props_root.get_children():
		prop.queue_free()
	_restock_oil(5, true)
	_announce.rpc("A NEW SEASON", "The Lighthouse Authority hired a new crew. (It's you again.)", "bell")
	_send_state()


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


## Salvage dropped in the storage room turns into money.
func _collect_salvage() -> void:
	for body in storage.get_overlapping_bodies():
		var prop := body as Prop
		if prop == null or prop.value <= 0 or prop.is_queued_for_deletion():
			continue
		money += prop.value
		night_earned += prop.value
		_play_at.rpc(prop.global_position, "cash", 0.0)
		Network.system_message("Salvaged %s: +$%d" % [prop.display_name, prop.value])
		prop.release_everyone()
		prop.queue_free()


## Things that drift far out to sea (or fall through the world) come back on the current.
func _rescue_lost_props() -> void:
	for prop: Prop in props_root.get_children():
		if Layout.flat_distance(prop.global_position) > 75.0 or prop.global_position.y < -15.0:
			prop.release_everyone()
			prop.teleport(SUPPLY_DROP_POINT + Vector3(randf_range(-5, 5), 1.0, randf_range(0, 4)))


func _held_fuel(id: int) -> Prop:
	for prop: Prop in props_root.get_children():
		if prop.fuel > 0.0 and prop.is_held_by(id) and not prop.is_queued_for_deletion():
			return prop
	return null


# --- Input (R to start, 1/2/3 to buy) ---------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if hud.blocks_input():
		return
	if event.is_action_pressed("start_shift") and multiplayer.is_server():
		match phase:
			Phase.LOBBY, Phase.DAWN:
				_start_night()
			Phase.FIRED:
				_reset_run()
	elif phase == Phase.DAWN:
		for slot in 3:
			if event.is_action_pressed("buy_%d" % (slot + 1)):
				request_buy.rpc_id(1, slot)


# --- Sharing the state ----------------------------------------------------------------------------------

func _send_state() -> void:
	_state_timer = STATE_INTERVAL
	_receive_state.rpc({
		"phase": phase, "night": night, "time": night_time, "fuel": fuel, "glass": glass,
		"money": money, "wrecks": wrecks, "saved": ships_saved, "earned": night_earned,
		"survived": nights_survived, "storm": storm, "fog": fog, "dawn": dawn, "wind": wind,
		"beam": beam_angle, "horn": horn_left, "owned": owned, "offers": offers, "alert": alert,
		"clock": Ocean.local_clock(),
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
		# Line up the waves with the host's.
		var offset: float = state["clock"] - Ocean.local_clock()
		if absf(offset - Ocean.clock_offset) > 0.5:
			Ocean.clock_offset = offset
		else:
			Ocean.clock_offset = lerpf(Ocean.clock_offset, offset, 0.2)
		lamp.apply_state(lamp_lit(), beam_angle, beam_speed(), beam_width(), false)
		weather.set_targets(storm, fog, dawn, wind)
	hud.update_state(self)


func _process(_delta: float) -> void:
	if multiplayer.is_server():
		lamp.apply_state(lamp_lit(), beam_angle, beam_speed(), beam_width(), true)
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
			var danger := not lamp_lit() or glass < glass_max() * 0.35 or creatures_root.get_child_count() >= 4
			if danger:
				Music.set_mix({"night": 0.25, "danger": 0.9})
			else:
				Music.set_mix({"night": 0.8 * (1.0 - dawn)})
		Phase.DAWN:
			Music.play("dawn", 0.75)
		Phase.FIRED:
			Music.stop()


@rpc("authority", "call_local", "reliable")
func _announce(title: String, subtitle: String, sound: String) -> void:
	hud.show_banner(title, subtitle)
	Sfx.play_ui(sound)


@rpc("authority", "call_local", "unreliable")
func _play_at(pos: Vector3, sound: String, volume_db: float) -> void:
	# Ships are far out at sea, so their sounds carry further.
	var reach := 120.0 if sound in ["wreck", "ship_bell"] else 45.0
	Sfx.play_at(pos, sound, randf_range(0.95, 1.05), volume_db, reach)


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
	var pos := Vector3(-1.2 + (index % 4) * 0.8, Layout.GROUND_Y + 0.1, 1.6 + floorf(index / 4.0) * 0.8)
	player_spawner.spawn({"id": id, "name": info["name"], "color": info["color"], "pos": pos})


func _on_player_left(id: int) -> void:
	for prop: Prop in props_root.get_children():
		prop.force_release(id)
	var player := get_player(id)
	if player != null:
		player.queue_free()


## Puts oil cans (and maybe a barrel) next to the lamp-oil shelf on the ground floor.
func _restock_oil(cans: int, with_barrel: bool) -> void:
	var markers := $OilSpawns.get_children()
	for i in cans:
		var marker: Marker3D = markers[i % markers.size()]
		var pos := marker.global_position + Vector3.UP * (Items.bottom_offset("oil") + 0.05 + floori(i / float(markers.size())) * 0.7)
		_spawn_prop("oil", pos, randf() * TAU)
	if with_barrel:
		var barrel_spot: Marker3D = $BarrelSpawn
		_spawn_prop("barrel", barrel_spot.global_position + Vector3.UP * (Items.bottom_offset("barrel") + 0.05), 0.0)


func _spawn_prop(kind: String, pos: Vector3, yaw: float) -> void:
	_make_room_for_props()
	_next_id += 1
	prop_spawner.spawn({"n": _next_id, "kind": kind, "pos": pos, "yaw": yaw})


## Too many things floating around? Remove the ones furthest out at sea.
func _make_room_for_props() -> void:
	var props := props_root.get_children().filter(func(p: Node) -> bool: return not p.is_queued_for_deletion())
	if props.size() < MAX_PROPS:
		return
	props.sort_custom(func(a: Prop, b: Prop) -> bool:
		return Layout.flat_distance(a.global_position) > Layout.flat_distance(b.global_position))
	var furthest: Prop = props[0]
	furthest.release_everyone()
	furthest.queue_free()


func _spawn_creature() -> void:
	var angle := randf_range(-PI, PI)
	if absf(angle) < 0.35:
		angle = 0.35 * signf(angle + 0.001) + angle  # not straight up the cove
	_next_id += 1
	var pos := Vector3(sin(angle), 0, cos(angle)) * 42.0
	creature_spawner.spawn({"n": _next_id, "angle": angle, "pos": pos})


func _spawn_ship() -> void:
	_next_id += 1
	var colors := [Color(0.35, 0.12, 0.1), Color(0.12, 0.2, 0.32), Color(0.15, 0.25, 0.15), Color(0.3, 0.3, 0.32)]
	ship_spawner.spawn({
		"n": _next_id, "angle": randf_range(-PI, PI), "dir": 1.0 if randf() < 0.5 else -1.0,
		"color": colors.pick_random(),
	})
	Network.system_message("A ship is approaching the reef. Keep the light on!")


# --- Everyone: building spawned things from their data -------------------------------------------------------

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


func _build_creature(data: Dictionary) -> Node:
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
