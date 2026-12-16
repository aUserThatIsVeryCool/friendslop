extends Node
## Autoload "Network": hosting, joining, the shared player list and chat.
##
## Uses Godot's built-in ENet networking: free, no accounts, no servers to rent.
## One player hosts, everyone else joins the host's IP address.

signal player_list_changed
signal player_registered(peer_id: int)  # host only: someone finished joining
signal player_left(peer_id: int)        # host only: someone disconnected
signal chat_received(sender_name: String, color: Color, text: String)
signal joined_game
signal join_failed(reason: String)
signal disconnected(reason: String)

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 8
const MAX_NAME_LENGTH := 16
const SETTINGS_PATH := "user://settings.cfg"

var player_name := "Goblin"
var player_color := Color(0.42, 0.82, 0.33)
var last_address := "127.0.0.1"
var port := DEFAULT_PORT

## Everyone in the game: peer_id -> {"name": String, "color": Color}.
## The host owns this list and sends it to everybody when it changes.
var players: Dictionary = {}


func _ready() -> void:
	load_settings()
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


# --- Hosting & joining ------------------------------------------------------

func host_game() -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	players.clear()
	players[1] = {"name": sanitize_name(player_name), "color": player_color}
	player_list_changed.emit()
	print("[Network] Hosting on port %d" % port)
	return OK


func join_game(address: String) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	last_address = address
	print("[Network] Connecting to %s:%d" % [address, port])
	return OK


func leave_game(reason := "You left the game.") -> void:
	_close_peer()
	disconnected.emit(reason)


## Closing the window: hang up first, so friends get a clean "host left" message.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_online():
		_close_peer()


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


func _close_peer() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players.clear()
	player_list_changed.emit()


# --- Connection events --------------------------------------------------------

func _on_connected_to_server() -> void:
	print("[Network] Connected as peer %d" % multiplayer.get_unique_id())
	_register_player.rpc_id(1, player_name, player_color)
	joined_game.emit()


func _on_connection_failed() -> void:
	_close_peer()
	join_failed.emit("Could not connect. Check the IP address, the port and the host's firewall.")


func _on_server_disconnected() -> void:
	_close_peer()
	disconnected.emit("The host closed the game.")


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server() or not players.has(id):
		return
	var left_name := get_player_name(id)
	players.erase(id)
	_sync_players.rpc(players)
	player_list_changed.emit()
	player_left.emit(id)
	system_message("%s left the crew." % left_name)


# --- Player list ----------------------------------------------------------------

## A client tells the host who they are. The host stores it and shares the new list.
@rpc("any_peer", "reliable")
func _register_player(p_name: String, p_color: Color) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	p_color.a = 1.0
	players[id] = {"name": sanitize_name(p_name), "color": p_color}
	_sync_players.rpc(players)
	player_list_changed.emit()
	player_registered.emit(id)
	system_message("%s joined the crew!" % players[id].name)


@rpc("authority", "reliable")
func _sync_players(list: Dictionary) -> void:
	players = list
	player_list_changed.emit()


func sanitize_name(p_name: String) -> String:
	p_name = p_name.strip_edges().left(MAX_NAME_LENGTH)
	if p_name.is_empty():
		p_name = "Goblin %d" % (randi() % 100)
	return p_name


# --- Chat -------------------------------------------------------------------------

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


# --- Settings (remembered between launches) ------------------------------------------

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		player_color = Color.from_hsv(randf(), 0.65, 0.9)
		return
	player_name = cfg.get_value("player", "name", player_name)
	player_color = cfg.get_value("player", "color", player_color)
	last_address = cfg.get_value("network", "address", last_address)
	port = cfg.get_value("network", "port", port)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "name", player_name)
	cfg.set_value("player", "color", player_color)
	cfg.set_value("network", "address", last_address)
	cfg.set_value("network", "port", port)
	cfg.save(SETTINGS_PATH)
