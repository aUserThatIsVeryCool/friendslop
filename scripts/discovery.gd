class_name Discovery
extends Node
## Finds games on the local network (the same Wi-Fi or LAN), so nobody has to type an address.
##
## A host listens on PORT. The join screen sends a small "who's there?" packet to the whole local
## network every 1.5 seconds, and every host answers with its name, crew size, state and game port.
## These packets never leave the local network (routers don't pass broadcasts on).
## Everything that comes in is checked carefully: anyone on the network could send anything.

signal games_changed

const PORT := 7787
const ASK_INTERVAL := 1.5
const FORGET_AFTER := 5.0
const MAX_PACKET := 600

## What the join screen shows: game id -> {"address", "port", "name", "players", "max", "state", "version", "seen"}.
var games: Dictionary = {}

var _answer_socket: PacketPeerUDP
var _answer_info: Callable
var _search_socket: PacketPeerUDP
var _ask_timer := 0.0


func _ready() -> void:
	set_process(false)


## Host: answer "who's there?" with info.call() (a Dictionary). False if the port is taken
## (for example by another game on the same computer).
func start_answering(info: Callable) -> bool:
	stop_answering()
	_answer_socket = PacketPeerUDP.new()
	if _answer_socket.bind(PORT) != OK:
		_answer_socket = null
		return false
	_answer_info = info
	set_process(true)
	return true


func stop_answering() -> void:
	if _answer_socket != null:
		_answer_socket.close()
		_answer_socket = null
	_update_processing()


## Join screen: start looking for games.
func start_searching() -> void:
	if _search_socket != null:
		return
	_search_socket = PacketPeerUDP.new()
	if _search_socket.bind(0) != OK:
		_search_socket = null
		return
	_search_socket.set_broadcast_enabled(true)
	_ask_timer = 0.0
	set_process(true)


func stop_searching() -> void:
	if _search_socket != null:
		_search_socket.close()
		_search_socket = null
	if not games.is_empty():
		games.clear()
		games_changed.emit()
	_update_processing()


func _update_processing() -> void:
	set_process(_answer_socket != null or _search_socket != null)


func _process(delta: float) -> void:
	if _answer_socket != null:
		_answer_questions()
	if _search_socket != null:
		_ask_timer -= delta
		if _ask_timer <= 0.0:
			_ask_timer = ASK_INTERVAL
			_ask()
		_read_answers()


# --- Host side -------------------------------------------------------------------------------------

func _answer_questions() -> void:
	for i in 16:  # a few per frame at most
		if _answer_socket.get_available_packet_count() == 0:
			return
		var packet := _answer_socket.get_packet()
		var ip := _answer_socket.get_packet_ip()
		var port := _answer_socket.get_packet_port()
		if packet.size() > MAX_PACKET or ip.is_empty() or port <= 0:
			continue
		var question: Variant = JSON.parse_string(packet.get_string_from_utf8())
		if not question is Dictionary or question.get("q") != Network.GAME_ID:
			continue
		var reply := JSON.stringify(_answer_info.call()).to_utf8_buffer()
		_answer_socket.set_dest_address(ip, port)
		_answer_socket.put_packet(reply)


# --- Join screen side ------------------------------------------------------------------------------

func _ask() -> void:
	var question := JSON.stringify({"q": Network.GAME_ID}).to_utf8_buffer()
	for target in _targets():
		_search_socket.set_dest_address(target, PORT)
		_search_socket.put_packet(question)
	# Forget games that stopped answering.
	var now := Time.get_ticks_msec() / 1000.0
	var changed := false
	for id: String in games.keys():
		if now - float(games[id]["seen"]) > FORGET_AFTER:
			games.erase(id)
			changed = true
	if changed:
		games_changed.emit()


## Everyone on the local network, plus this computer itself (two windows on one PC).
func _targets() -> PackedStringArray:
	var targets := PackedStringArray(["255.255.255.255", "127.0.0.1"])
	for address in IP.get_local_addresses():
		if address.contains(":") or address.begins_with("127.") or not address.is_valid_ip_address():
			continue
		# Most home networks are x.x.x.0 - x.x.x.255: also ask on that network's own broadcast address.
		var parts := address.split(".")
		var subnet := "%s.%s.%s.255" % [parts[0], parts[1], parts[2]]
		if subnet not in targets:
			targets.append(subnet)
	return targets


func _read_answers() -> void:
	var changed := false
	for i in 32:
		if _search_socket.get_available_packet_count() == 0:
			break
		var packet := _search_socket.get_packet()
		var ip := _search_socket.get_packet_ip()
		if packet.size() > MAX_PACKET or ip.is_empty():
			continue
		var game := _read_game(packet, ip)
		if game.is_empty():
			continue
		var id: String = game["id"]
		var known: Dictionary = games.get(id, {})
		if not known.is_empty():
			game["address"] = known["address"]  # the same game answering on two addresses: keep the first
		if known.is_empty() or _differs(known, game):
			changed = true
		games[id] = game
	if changed:
		games_changed.emit()


## Turns an answer into a game entry, or {} if it isn't a proper answer.
func _read_game(packet: PackedByteArray, ip: String) -> Dictionary:
	var data: Variant = JSON.parse_string(packet.get_string_from_utf8())
	if not data is Dictionary or data.get("game") != Network.GAME_ID:
		return {}
	var port: Variant = data.get("port")
	var players: Variant = data.get("players")
	var most: Variant = data.get("max")
	if not (port is float and players is float and most is float):
		return {}
	if port < 1 or port > 65535:
		return {}
	return {
		"id": str(data.get("id", ip)).left(32),
		"address": ip,
		"port": int(port),
		"name": Network.sanitize_name(str(data.get("name", "")), "A keeper"),
		"players": clampi(int(players), 0, 99),
		"max": clampi(int(most), 1, 99),
		"state": str(data.get("state", "")).left(40),
		"version": str(data.get("version", "?")).left(20),
		"seen": Time.get_ticks_msec() / 1000.0,
	}


func _differs(a: Dictionary, b: Dictionary) -> bool:
	for key in ["name", "players", "max", "state", "version", "port"]:
		if a.get(key) != b.get(key):
			return true
	return false
