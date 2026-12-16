extends OmniLight3D
## A lantern flame: the light breathes a little brighter and dimmer.

@export var amount := 0.12

var _base_energy := 1.0
var _time := 0.0


func _ready() -> void:
	_base_energy = light_energy
	_time = randf() * 100.0


func _process(delta: float) -> void:
	_time += delta
	var wobble := sin(_time * 7.3) * 0.5 + sin(_time * 13.1 + 1.7) * 0.3 + sin(_time * 23.7 + 0.4) * 0.2
	light_energy = _base_energy * (1.0 + amount * wobble)
