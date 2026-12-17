extends Node3D
## The clockwork in the watch room: looks only. A falling weight drives it, like in a real lighthouse:
## the weight hangs on a cable down the open well in the middle of the tower and sinks slowly while
## the clockwork turns the lens. When the clockwork jams (hazards.gd), everything stops; once the
## keepers have freed it, they wind the weight back up.
## (In the menu backdrop there is no game: then it just keeps running.)

## How far the weight hangs below the watch room floor: right under it, and at the bottom of the well
## (still above the heads of keepers on the ground floor).
const WEIGHT_TOP := -0.6
const WEIGHT_BOTTOM := -(Layout.WATCH_ROOM_Y - Layout.GROUND_Y - 2.6)
const SINK_SPEED := 0.07  # m/s: about one well per night
const WIND_SPEED := 2.5
## The governor (the spinning balls on top) turns this fast, radians per second.
const GOVERNOR_SPEED := 9.0

var _weight_y := WEIGHT_TOP
var _winding := false
var _was_running := true
var _last_fix := 0.0
var _crank_spin := 0.0

@onready var _weight: Node3D = $Weight
@onready var _cable: Node3D = $Weight/Cable
@onready var _governor: Node3D = $Governor
@onready var _crank: Node3D = $Crank
@onready var _hazards: Node = get_node_or_null("../../Hazards")
@onready var _game: Node = get_node_or_null("../..")


func _process(delta: float) -> void:
	var running := true
	var fix := 0.0
	var ok: Variant = _hazards.get("clockwork_ok") if _hazards != null else null
	if ok != null:
		running = ok
		fix = float(_hazards.get("clockwork_fix"))
	var phase: Variant = _game.get("phase") if _game != null else null
	var night: bool = phase == null or phase == Game.Phase.NIGHT
	# Freed from a jam (or a new night): wind the weight back up.
	if (running and not _was_running) or not night:
		_winding = true
	_was_running = running
	if _winding:
		_weight_y = move_toward(_weight_y, WEIGHT_TOP, WIND_SPEED * delta)
		_winding = _weight_y < WEIGHT_TOP
	elif running:
		_weight_y = move_toward(_weight_y, WEIGHT_BOTTOM, SINK_SPEED * delta)
	_weight.position.y = _weight_y
	# The cable runs from the weight up to the drum (just above the floor).
	var length := 0.3 - _weight_y
	_cable.scale = Vector3(1.0, length, 1.0)
	_cable.position.y = length * 0.5

	# The wheels turn while it runs (fast while winding); the crank turns while keepers work on it.
	var pace := 0.0
	if _winding:
		pace = -6.0
	elif running:
		pace = 1.0
	for child in get_children():
		if child.has_meta("spin"):
			(child as Node3D).rotate_x(float(child.get_meta("spin")) * pace * delta)
	_governor.rotate_y(GOVERNOR_SPEED * maxf(pace, 0.0) * delta)
	if fix > _last_fix + 0.0001:
		_crank_spin = 0.5
	_last_fix = fix
	_crank_spin -= delta
	if _crank_spin > 0.0 or _winding:
		_crank.rotate_x(-5.0 * delta)
