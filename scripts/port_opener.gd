class_name PortOpener
extends RefCounted
## Asks the home router to forward the game's port to this computer (UPnP), so friends can join
## over the internet without anyone changing router settings by hand.
##
## Routers can take a few seconds to answer, so the asking runs in a background thread and
## Network polls for the result. Not every router allows it: some have UPnP switched off, and
## some internet providers share one public address between many homes ("CGNAT"), so a forward
## on your own router doesn't help. The invite panel tells the player which of these happened.

enum State { OFF, WORKING, OPEN, FAILED, SHARED }

const DESCRIPTION := "Lighthouse Night"
const LEASE_SECONDS := 4 * 3600  # the router forgets the forward by itself if the game crashes

var state := State.OFF
## The address friends use over the internet (only known when the router answered).
var external_address := ""

var _upnp: UPNP
var _thread: Thread
var _jobs: Array[Array] = []  # [job, port], done one after another
var _port := 0
var _mapped := false


## Starts asking the router to forward this port. Call poll() every frame.
func open(port: int) -> void:
	if _upnp == null:
		# Made here, not in the thread: Godot sets up these classes the first time they are used.
		_upnp = UPNP.new()
		UPNPDevice.new()
	state = State.WORKING
	external_address = ""
	_jobs.append(["open", port])
	_next_job()


## Takes the forward away again (in the background).
func close() -> void:
	if state == State.OFF and not _mapped and _jobs.is_empty() and _thread == null:
		return
	state = State.OFF
	external_address = ""
	_jobs.append(["close", _port])
	_next_job()


## True when the state changed since the last call (so the invite panel can update).
func poll() -> bool:
	if _thread == null or _thread.is_alive():
		return false
	var result: Dictionary = _thread.wait_to_finish()
	_thread = null
	var changed := false
	if result.get("job") == "open":
		_mapped = result.get("mapped", false)
		_port = result.get("port", 0)
		# A newer job (like "close") waiting in line wins over this answer.
		if _jobs.is_empty():
			state = result.get("state", State.FAILED)
			external_address = result.get("address", "")
			changed = true
	else:
		_mapped = false
	_next_job()
	return changed


## When the game quits: finish what is running and take the forward away right now.
func shutdown() -> void:
	if _thread != null:
		var result: Dictionary = _thread.wait_to_finish()
		_thread = null
		if result.get("job") == "open":
			_mapped = result.get("mapped", false)
			_port = result.get("port", 0)
	_jobs.clear()
	if _mapped and _upnp != null:
		_upnp.delete_port_mapping(_port, "UDP")
		_mapped = false
	state = State.OFF


func _next_job() -> void:
	if _thread != null or _jobs.is_empty():
		return
	var job: Array = _jobs.pop_front()
	_thread = Thread.new()
	if job[0] == "open":
		_thread.start(_open_job.bind(job[1]))
	else:
		_thread.start(_close_job)


# --- In the background thread -----------------------------------------------------------------

func _open_job(port: int) -> Dictionary:
	var result := {"job": "open", "port": port, "mapped": false, "state": State.FAILED}
	if _mapped and _upnp != null:
		_upnp.delete_port_mapping(_port, "UDP")
	var gateway: UPNPDevice = _upnp.get_gateway() if _upnp.get_device_count() > 0 else null
	if gateway == null or not gateway.is_valid_gateway():
		_upnp.clear_devices()
		if _upnp.discover(2000, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS or _upnp.get_device_count() == 0:
			return result
		gateway = _upnp.get_gateway()
		if gateway == null or not gateway.is_valid_gateway():
			return result
	var answer := _upnp.add_port_mapping(port, port, DESCRIPTION, "UDP", LEASE_SECONDS)
	if answer != UPNP.UPNP_RESULT_SUCCESS:
		answer = _upnp.add_port_mapping(port, port, DESCRIPTION, "UDP", 0)  # some routers only allow forever
	if answer != UPNP.UPNP_RESULT_SUCCESS:
		return result
	result["mapped"] = true
	var address := _upnp.query_external_address()
	result["address"] = address
	if address.is_empty() or is_private_address(address):
		# The router itself sits behind another one: the forward can't reach the internet.
		result["state"] = State.SHARED
	else:
		result["state"] = State.OPEN
	return result


func _close_job() -> Dictionary:
	if _mapped and _upnp != null:
		_upnp.delete_port_mapping(_port, "UDP")
	return {"job": "close"}


## Addresses that only work inside a home or company network (or inside an internet provider's).
static func is_private_address(address: String) -> bool:
	var parts := address.split(".")
	if parts.size() != 4:
		return address.begins_with("fd") or address.begins_with("fe80")  # (IPv6 local addresses)
	var a := parts[0].to_int()
	var b := parts[1].to_int()
	return a == 10 or a == 127 or (a == 172 and b >= 16 and b <= 31) or (a == 192 and b == 168) \
		or (a == 169 and b == 254) or (a == 100 and b >= 64 and b <= 127)
