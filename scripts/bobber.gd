extends Node3D
## Rides the waves (buoys and other floating decoration). Looks only.
## Set the "blink" meta to true to make a child "Light" blink like a navigation buoy.

var _base_y := 0.0
var _light: OmniLight3D
var _light_energy := 0.0


func _ready() -> void:
	_base_y = position.y
	_light = get_node_or_null("Light") as OmniLight3D
	if _light != null:
		_light_energy = _light.light_energy


func _process(_delta: float) -> void:
	var t := Ocean.time()
	var p := global_position
	position.y = _base_y + Ocean.height(p.x, p.z)
	# Tilt with the slope of the waves.
	var dx := Ocean.height(p.x + 0.6, p.z) - Ocean.height(p.x - 0.6, p.z)
	var dz := Ocean.height(p.x, p.z + 0.6) - Ocean.height(p.x, p.z - 0.6)
	rotation.x = dz * 0.6
	rotation.z = -dx * 0.6
	if _light != null and get_meta("blink", false):
		_light.light_energy = _light_energy if fmod(t + p.x * 0.1, 2.0) < 0.35 else 0.0
