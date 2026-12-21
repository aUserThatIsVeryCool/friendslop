extends Node
## Autoload "Network": hosting, joining, the shared player list, chat and invites.
##
## Uses Godot's built-in ENet networking: free, no accounts, no servers to rent.
## One player hosts, everyone else joins the host's address.
##
## Joining starts with a short handshake, before the joiner gets the island (Godot calls it
## "authentication"): the joiner sends its game version, name, color and install id. The host
## says yes (with the name made unique, "Keeper 2") or no, with a reason the joiner can read:
## a different game version, a full crew, removed by the host, or a solo game.
##
## Hosts also answer "who's there?" on the local network (discovery.gd) and ask the router to
## forward the port (port_opener.gd), so friends over the internet can join too.

signal player_list_changed
signal player_registered(peer_id: int)  # host only: someone finished joining
signal player_left(peer_id: int)        # host only: someone disconnected
signal chat_received(sender_name: String, color: Color, text: String)
signal join_progress(text: String)      # joining: what is happening right now
signal joined_game
signal join_failed(reason: String)
signal disconnected(reason: String)
signal invite_changed                   # the addresses friends can use changed

const GAME_ID := "lighthouse-night"
const DEFAULT_PORT := 7777
const MAX_PLAYERS := 8
const MAX_NAME_LENGTH := 16
const SETTINGS_PATH := "user://settings.cfg"
const CONNECT_TIMEOUT := 10.0
const AUTH_TIMEOUT := 6.0
const MAX_RECENT := 5
const HELP := "(see \"How to play online\")"

# Remembered between launches (see the settings at the bottom).
var player_name := "Keeper"
var player_color := Color(0.42, 0.82, 0.33)
var last_address := ""
var port := DEFAULT_PORT
var use_upnp := true
var show_on_lan := true
## Servers joined before: [{"address": String, "port": int, "name": String}], newest first.
var recent: Array[Dictionary] = []
## A random id for this installation, so the host can keep a removed player out of its game.
var client_id := ""

## The game's version (project settings). Everyone in a game needs the same one.
var version: String = ProjectSettings.get_setting("application/config/version", "dev")
## How many keepers fit in a game (tests lower it).
var max_players := MAX_PLAYERS
## Seconds to wait for a host to answer.
var connect_timeout := CONNECT_TIMEOUT

## Everyone in the game: peer_id -> {"name": String, "color": Color, "ready": bool}.
## The host owns this list and sends it to everybody when it changes.
var players: Dictionary = {}
## True in a solo game (nobody else can join).
var solo := false
## Set by the menu before hosting: a saved season to continue (SeasonSave.read()), or {} for a new one.
var season_to_continue: Dictionary = {}
## Joining: the host's address and port (also what a client can pass on to friends).
var host_address := ""
var host_port := 0
## Host: a short line about the game for the local network list ("Night 3 of 7").
var status_text := "In the lobby"

var discovery: Discovery
var port_opener := PortOpener.new()

# Host only.
var _accepted: Dictionary = {}   # peer id -> their info, between "yes" and arriving
var _refused: Dictionary = {}    # peer ids told "no", until they hang up
var _client_ids: Dictionary = {} # peer id -> install id
var _banned: Dictionary = {}     # install ids removed from this game
var _leaving: Dictionary = {}    # peer id -> "left" or "kicked": why they are going
var _session_id := ""
# Joining only.
var _joining := false
var _join_started := 0.0
var _handshake_started := false
var _resolve_id := -1
var _resolve_host := ""
var _refusal := ""
var _host_said_bye := false
var _recorded_recent := false


func _ready() -> void:
	load_settings()
	var scene_multiplayer := multiplayer as SceneMultiplayer
	scene_multiplayer.auth_callback = _on_auth_data
	scene_multiplayer.auth_timeout = AUTH_TIMEOUT
	multiplayer.peer_authenticating.connect(_on_peer_authenticating)
	multiplayer.peer_authentication_failed.connect(_on_peer_authentication_failed)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	discovery = Discovery.new()
	discovery.name = "Discovery"
	add_child(discovery)


func _process(_delta: float) -> void:
	if port_opener.poll():
		invite_changed.emit()
	if _resolve_id >= 0:
		_poll_resolve()
	elif _joining and _now() - _join_started > connect_timeout:
		_fail_join(_join_failure())


# --- Hosting -------------------------------------------------------------------------------------

## Starts a game on this computer. A solo game only listens to this computer itself.
func host_game(solo_game := false) -> Error:
	_joining = false
	var peer := ENetMultiplayerPeer.new()
	if solo_game:
		peer.set_bind_ip("127.0.0.1")
	# A few spare slots, so a joiner can still be told "the crew is full".
	var err := peer.create_server(0 if solo_game else port, max_players + 3)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	solo = solo_game
	_reset_session()
	players[1] = {"name": sanitize_name(player_name), "color": player_color, "ready": false}
	player_list_changed.emit()
	if not solo:
		if show_on_lan and not discovery.start_answering(_lan_info):
			print("[Network] Another game on this computer answers on the local network already.")
		if use_upnp:
			port_opener.open(port)
	invite_changed.emit()
	print("[Network] Hosting %s" % ("a solo game" if solo else "on port %d" % port))
	return OK


## Host: removes a keeper from the game. They can't come back into this game.
func kick(peer_id: int) -> void:
	if not multiplayer.is_server() or peer_id == 1 or not players.has(peer_id):
		return
	if _client_ids.has(peer_id):
		_banned[_client_ids[peer_id]] = true
	_leaving[peer_id] = "kicked"
	_removed.rpc_id(peer_id)
	_flush()
	# If they don't hang up by themselves, hang up on them.
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		if multiplayer.is_server() and peer_id in multiplayer.get_peers():
			(multiplayer as SceneMultiplayer).disconnect_peer(peer_id))


## The addresses friends can join with, for the invite panel:
## {"lan": "192.168.1.20", "internet": "203.0.113.5" or "", "router": PortOpener.State, "vpn": "100.x" or "", "joined": bool}
## Someone who joined gets the address they used themselves, as "lan" (if it works for others too).
func invite_info() -> Dictionary:
	if not multiplayer.is_server():
		var shareable := not host_address.begins_with("127.") and host_address != "localhost" and host_address != "::1"
		return {"lan": format_address(host_address, host_port) if shareable else "", "internet": "",
			"router": PortOpener.State.OFF, "vpn": "", "joined": true}
	var lan := ""
	var vpn := ""
	for address in IP.get_local_addresses():
		if address.contains(":") or not address.is_valid_ip_address() or address.begins_with("127.") \
				or address.begins_with("169.254."):
			continue
		var parts := address.split(".")
		if parts[0] == "100" and parts[1].to_int() >= 64 and parts[1].to_int() <= 127:
			vpn = address  # Tailscale hands out these
		elif lan.is_empty() or address.begins_with("192.168."):
			lan = address
	return {
		"lan": format_address(lan, port) if not lan.is_empty() else "",
		"internet": format_address(port_opener.external_address, port) if port_opener.state == PortOpener.State.OPEN else "",
		"router": port_opener.state, "vpn": format_address(vpn, port) if not vpn.is_empty() else "", "joined": false,
	}


## "203.0.113.5" for the usual port, "203.0.113.5:7800" for another one.
func format_address(address: String, address_port: int) -> String:
	if address.is_empty():
		return ""
	var shown := "[%s]" % address if address.contains(":") else address
	return shown if address_port == DEFAULT_PORT else "%s:%d" % [shown, address_port]


## What a host on the local network says about its game.
func _lan_info() -> Dictionary:
	return {
		"game": GAME_ID, "version": version, "id": _session_id, "name": get_player_name(1),
		"players": players.size(), "max": max_players, "port": port, "state": status_text,
	}


func _reset_session() -> void:
	players.clear()
	_accepted.clear()
	_refused.clear()
	_client_ids.clear()
	_banned.clear()
	_leaving.clear()
	_refusal = ""
	_host_said_bye = false
	_session_id = "%08x%08x" % [randi(), randi()]
	status_text = "In the lobby"


# --- Joining -------------------------------------------------------------------------------------

## Starts joining. The text can be "192.168.1.20", "203.0.113.5:7800", "[::1]:7777" or a name
## like "my-pc.local". Returns "" when connecting started, or what is wrong with the text.
func join_game(text: String) -> String:
	var target := parse_address(text, port)
	if target.has("error"):
		return target["error"]
	_close_peer()
	solo = false
	_refusal = ""
	_host_said_bye = false
	_handshake_started = false
	_recorded_recent = false
	host_address = target["host"]
	host_port = target["port"]
	last_address = text.strip_edges()
	_joining = true
	_join_started = _now()
	if host_address.is_valid_ip_address():
		var problem := _connect(host_address)
		_joining = problem.is_empty()
		return problem
	# A name: look it up in the background, so the menu doesn't freeze.
	_resolve_host = host_address
	_resolve_id = IP.resolve_hostname_queue_item(host_address)
	join_progress.emit("Looking up %s ..." % host_address)
	return ""


## Splits "host:port" into {"host", "port"} (or {"error"}).
func parse_address(text: String, default_port: int) -> Dictionary:
	text = text.strip_edges()
	if text.is_empty():
		return {"error": "Type the host's address first."}
	if text.contains(" ") or text.contains("/"):
		return {"error": "\"%s\" isn't an address. It looks like 192.168.1.20 or 203.0.113.5:7777." % text}
	var host := text
	var port_text := ""
	if text.begins_with("["):  # [IPv6]:port
		var end := text.find("]")
		if end < 0:
			return {"error": "A ']' is missing in \"%s\"." % text}
		host = text.substr(1, end - 1)
		if text.length() > end + 1:
			if text[end + 1] != ":":
				return {"error": "\"%s\" isn't an address." % text}
			port_text = text.substr(end + 2)
	elif text.count(":") == 1:
		host = text.get_slice(":", 0)
		port_text = text.get_slice(":", 1)
	var chosen_port := default_port
	if not port_text.is_empty() or text.ends_with(":"):
		if not port_text.is_valid_int() or port_text.to_int() < 1 or port_text.to_int() > 65535:
			return {"error": "The port after ':' must be a number from 1 to 65535."}
		chosen_port = port_text.to_int()
	if host.is_empty():
		return {"error": "Type the host's address first."}
	return {"host": host, "port": chosen_port}


func _poll_resolve() -> void:
	var status := IP.get_resolve_item_status(_resolve_id)
	if status == IP.RESOLVER_STATUS_WAITING:
		if _now() - _join_started > connect_timeout:
			_fail_join("Couldn't find \"%s\" (no answer). Check the address for typos." % _resolve_host)
		return
	var address := IP.get_resolve_item_address(_resolve_id) if status == IP.RESOLVER_STATUS_DONE else ""
	IP.erase_resolve_item(_resolve_id)
	_resolve_id = -1
	if not _joining:
		return
	if address.is_empty():
		_fail_join("Couldn't find \"%s\". Check the address for typos." % _resolve_host)
		return
	var problem := _connect(address)
	if not problem.is_empty():
		_fail_join(problem)


func _connect(address: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, host_port) != OK:
		return "Couldn't start connecting to %s." % format_address(address, host_port)
	multiplayer.multiplayer_peer = peer
	join_progress.emit("Connecting to %s ..." % format_address(host_address, host_port))
	print("[Network] Connecting to %s:%d" % [address, host_port])
	return ""


## The best explanation for a join that ended without getting in.
func _join_failure() -> String:
	if not _refusal.is_empty():
		return _refusal
	var where := format_address(host_address, host_port)
	if _handshake_started:
		return "%s answered but didn't finish the handshake. The host may have a different version of the game (everyone needs the same one)." % where
	return "No answer from %s after %d seconds. Is the host's game running? Over the internet, the host's port must be open %s." \
		% [where, roundi(connect_timeout), HELP]


func _fail_join(reason: String) -> void:
	if not _joining:
		return
	_joining = false
	if _resolve_id >= 0:
		IP.erase_resolve_item(_resolve_id)
		_resolve_id = -1
	_close_peer()
	join_failed.emit(reason)


## Stops joining (the Cancel button).
func cancel_join() -> void:
	_fail_join("Cancelled.")


func is_joining() -> bool:
	return _joining


# --- Leaving -------------------------------------------------------------------------------------

func leave_game(reason := "You left the game.") -> void:
	_joining = false
	if is_online():
		_goodbye()
	_close_peer()
	disconnected.emit(reason)


## Closing the window: say goodbye first, so friends get a clean "host left" message.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if is_online():
			_goodbye()
			_close_peer()
		port_opener.shutdown()


func _exit_tree() -> void:
	port_opener.shutdown()


func is_online() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not peer is OfflineMultiplayerPeer \
		and peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED


## The peer that sent the RPC we are currently running (works for local calls too).
func sender_id() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


func get_player_name(peer_id: int) -> String:
	return players.get(peer_id, {}).get("name", "???")


## Says goodbye before hanging up, so the others can tell "left" from "lost the connection".
## (A short pause, so the goodbye arrives before the hang-up.)
func _goodbye() -> void:
	if multiplayer.get_peers().is_empty():
		return
	if multiplayer.is_server():
		_bye.rpc()
	else:
		_bye.rpc_id(1)
	_flush()
	OS.delay_msec(120)


## Sends what is waiting right away.
func _flush() -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet != null and enet.host != null:
		enet.host.flush()


func _close_peer() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	discovery.stop_answering()
	port_opener.close()
	players.clear()
	_accepted.clear()
	_refused.clear()
	solo = false
	player_list_changed.emit()
	invite_changed.emit()


@rpc("any_peer", "reliable")
func _bye() -> void:
	if multiplayer.is_server():
		var id := multiplayer.get_remote_sender_id()
		if not _leaving.has(id):
			_leaving[id] = "left"
	else:
		_host_said_bye = true


## The host removed us from the game.
@rpc("authority", "reliable")
func _removed() -> void:
	leave_game.call_deferred("The host removed you from the game.")


# --- The handshake ---------------------------------------------------------------------------------

func _on_peer_authenticating(id: int) -> void:
	if multiplayer.is_server():
		return  # the joiner talks first
	_handshake_started = true
	join_progress.emit("Checking the game version ...")
	(multiplayer as SceneMultiplayer).send_auth(id, var_to_bytes({
		"game": GAME_ID, "version": version, "name": sanitize_name(player_name), "color": player_color, "id": client_id,
	}))


## Both sides: the other side's handshake message arrived.
func _on_auth_data(id: int, data: PackedByteArray) -> void:
	var message: Variant = bytes_to_var(data) if data.size() < 2048 else null
	if not message is Dictionary:
		if multiplayer.is_server():
			(multiplayer as SceneMultiplayer).disconnect_peer(id)
		return
	if multiplayer.is_server():
		_check_joiner(id, message)
	else:
		_read_answer(message)


## Host: may this keeper join?
func _check_joiner(id: int, hello: Dictionary) -> void:
	var scene_multiplayer := multiplayer as SceneMultiplayer
	if _accepted.has(id) or _refused.has(id):
		return
	var answer := {"ok": false, "version": version}
	if hello.get("game") != GAME_ID:
		answer["why"] = "game"
	elif solo:
		answer["why"] = "solo"
	elif str(hello.get("version")) != version:
		answer["why"] = "version"
	elif _banned.has(str(hello.get("id"))):
		answer["why"] = "kicked"
	elif players.size() + _accepted.size() >= max_players:
		answer["why"] = "full"
		answer["max"] = max_players
	else:
		var color: Variant = hello.get("color")
		var info := {
			"name": _unique_name(sanitize_name(str(hello.get("name", "")))),
			"color": Color(color.r, color.g, color.b, 1.0) if color is Color else Color.from_hsv(randf(), 0.65, 0.9),
			"ready": false,
		}
		_accepted[id] = info
		_client_ids[id] = str(hello.get("id", "")).left(64)
		answer["ok"] = true
		answer["name"] = info["name"]
	scene_multiplayer.send_auth(id, var_to_bytes(answer))
	if answer["ok"]:
		scene_multiplayer.complete_auth(id)
		return
	_refused[id] = true
	_flush()
	# The joiner hangs up after reading the answer; if it doesn't, hang up on it.
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		if _refused.has(id) and multiplayer.is_server():
			_refused.erase(id)
			scene_multiplayer.disconnect_peer(id))


## Joiner: the host's yes or no.
func _read_answer(answer: Dictionary) -> void:
	if answer.get("ok") == true:
		join_progress.emit("Loading the island ...")
		(multiplayer as SceneMultiplayer).complete_auth(1)
		return
	var most := int(answer.get("max", max_players))
	match answer.get("why"):
		"version":
			_refusal = "Different game versions: the host has %s and you have %s. Everyone needs the same version of the game." \
				% [str(answer.get("version", "?")).left(20), version]
		"full":
			_refusal = "The crew is full (%d of %d keepers). Try again when someone leaves." % [most, most]
		"kicked":
			_refusal = "The host removed you from this game earlier, so you can't join it again."
		"solo":
			_refusal = "That is a solo game. Ask your friend to host a game instead."
		_:
			_refusal = "That isn't a Lighthouse Night game."
	_fail_join.call_deferred(_refusal)


func _on_peer_authentication_failed(id: int) -> void:
	_accepted.erase(id)
	_refused.erase(id)
	_client_ids.erase(id)
	if not multiplayer.is_server():
		_fail_join.call_deferred(_join_failure())  # (not right now: we are inside the network update)


## "Keeper" is taken: "Keeper 2".
func _unique_name(wanted: String) -> String:
	var taken: Array[String] = []
	for info: Dictionary in players.values() + _accepted.values():
		taken.append(str(info["name"]).to_lower())
	if wanted.to_lower() not in taken:
		return wanted
	for number in range(2, 100):
		var suffix := " %d" % number
		var candidate := wanted.left(MAX_NAME_LENGTH - suffix.length()) + suffix
		if candidate.to_lower() not in taken:
			return candidate
	return wanted


# --- Connection events --------------------------------------------------------------------------------

## Host: a keeper made it through the handshake.
func _on_peer_connected(id: int) -> void:
	if not multiplayer.is_server() or not _accepted.has(id):
		return
	players[id] = _accepted[id]
	_accepted.erase(id)
	_sync_players.rpc(players)
	player_list_changed.emit()
	player_registered.emit(id)
	system_message("%s joined the crew!" % players[id].name)


func _on_connected_to_server() -> void:
	_joining = false
	print("[Network] Connected as peer %d" % multiplayer.get_unique_id())
	joined_game.emit()


func _on_connection_failed() -> void:
	_fail_join(_join_failure())


func _on_server_disconnected() -> void:
	if _joining:
		_fail_join(_join_failure())
		return
	var reason := "The host closed the game." if _host_said_bye else "Lost the connection to the host (it stopped answering)."
	_close_peer()
	disconnected.emit(reason)


func _on_peer_disconnected(id: int) -> void:
	_client_ids.erase(id)
	if not multiplayer.is_server() or not players.has(id):
		return
	var left_name := get_player_name(id)
	players.erase(id)
	_sync_players.rpc(players)
	player_list_changed.emit()
	player_left.emit(id)
	match _leaving.get(id, ""):
		"kicked":
			system_message("%s was removed from the crew." % left_name)
		"left":
			system_message("%s left the crew." % left_name)
		_:
			system_message("%s lost the connection." % left_name)
	_leaving.erase(id)


# --- Player list ----------------------------------------------------------------------------------

@rpc("authority", "reliable")
func _sync_players(list: Dictionary) -> void:
	players = list
	player_list_changed.emit()
	if not _recorded_recent and players.has(1):
		_recorded_recent = true
		_remember_server(last_address, get_player_name(1))


## Host: marks a keeper as ready (or not) for the next night.
func set_ready(peer_id: int, now_ready: bool) -> void:
	if not multiplayer.is_server() or not players.has(peer_id) or players[peer_id].get("ready", false) == now_ready:
		return
	players[peer_id]["ready"] = now_ready
	_sync_players.rpc(players)
	player_list_changed.emit()


## Host: everyone is "not ready" again (a night started).
func clear_ready() -> void:
	if not multiplayer.is_server():
		return
	var changed := false
	for id: int in players:
		if players[id].get("ready", false):
			players[id]["ready"] = false
			changed = true
	if changed:
		_sync_players.rpc(players)
		player_list_changed.emit()


func is_ready(peer_id: int) -> bool:
	return players.get(peer_id, {}).get("ready", false)


## How many keepers besides the host are ready (x), out of how many (y).
func ready_count() -> Vector2i:
	var count := Vector2i.ZERO
	for id: int in players:
		if id != 1:
			count.y += 1
			if players[id].get("ready", false):
				count.x += 1
	return count


## A name without control characters, at most MAX_NAME_LENGTH long (never empty).
func sanitize_name(p_name: String, fallback := "") -> String:
	var clean := ""
	for character in p_name:
		var code := character.unicode_at(0)
		if code >= 32 and code != 127:
			clean += character
	clean = clean.strip_edges().left(MAX_NAME_LENGTH)
	if clean.is_empty():
		clean = fallback if not fallback.is_empty() else "Keeper %d" % (randi() % 100)
	return clean


# --- Chat -------------------------------------------------------------------------------------------

func send_chat(text: String) -> void:
	text = text.strip_edges().left(200)
	if not text.is_empty() and is_online():
		_chat_request.rpc_id(1, text)


## Host only: show a yellow message to everybody.
func system_message(text: String) -> void:
	if multiplayer.is_server():
		_chat_broadcast.rpc("", Color.YELLOW, text)


@rpc("any_peer", "call_local", "reliable")
func _chat_request(text: String) -> void:
	if not multiplayer.is_server():
		return
	var id := sender_id()
	if players.has(id):
		_chat_broadcast.rpc(players[id].name, players[id].color, text.left(200))


@rpc("authority", "call_local", "reliable")
func _chat_broadcast(sender_name: String, color: Color, text: String) -> void:
	chat_received.emit(sender_name, color, text)


# --- Recent servers -------------------------------------------------------------------------------------

func _remember_server(address_text: String, host_name: String) -> void:
	var target := parse_address(address_text, port)
	if target.has("error"):
		return
	forget_server(target["host"], target["port"])
	recent.push_front({"address": target["host"], "port": target["port"], "name": host_name})
	recent.resize(mini(recent.size(), MAX_RECENT))
	save_settings()


func forget_server(address: String, server_port: int) -> void:
	for i in range(recent.size() - 1, -1, -1):
		if recent[i]["address"] == address and recent[i]["port"] == server_port:
			recent.remove_at(i)
	save_settings()


# --- Settings (remembered between launches) ---------------------------------------------------------------

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		player_color = Color.from_hsv(randf(), 0.65, 0.9)
	else:
		player_name = sanitize_name(str(cfg.get_value("player", "name", player_name)))
		var color: Variant = cfg.get_value("player", "color", player_color)
		if color is Color:
			player_color = color
		last_address = str(cfg.get_value("network", "address", last_address))
		port = clampi(int(cfg.get_value("network", "port", port)), 1024, 65535)
		use_upnp = cfg.get_value("network", "upnp", use_upnp) == true
		show_on_lan = cfg.get_value("network", "show_on_lan", show_on_lan) == true
		client_id = str(cfg.get_value("network", "client_id", ""))
		var saved: Variant = cfg.get_value("network", "recent", [])
		if saved is Array:
			for entry: Variant in saved:
				if entry is Dictionary and entry.get("address") is String and entry.get("port") is int:
					recent.append({"address": entry["address"], "port": entry["port"], "name": str(entry.get("name", ""))})
			recent.resize(mini(recent.size(), MAX_RECENT))
	if client_id.is_empty():
		client_id = "%08x%08x%08x" % [randi(), randi(), randi()]
		save_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "name", player_name)
	cfg.set_value("player", "color", player_color)
	cfg.set_value("network", "address", last_address)
	cfg.set_value("network", "port", port)
	cfg.set_value("network", "upnp", use_upnp)
	cfg.set_value("network", "show_on_lan", show_on_lan)
	cfg.set_value("network", "client_id", client_id)
	cfg.set_value("network", "recent", recent)
	cfg.save(SETTINGS_PATH)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
