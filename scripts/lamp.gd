extends Node3D
## The big lamp at the top of the tower: looks only.
## The host decides whether it's lit and where the beams point (see game.gd);
## every computer turns the lens smoothly in between updates.

var lit := true
var speed := 0.5  # radians per second
var width := 1.0
var _angle := 0.0
var _brightness := 1.0

@onready var lens: Node3D = $Lens
@onready var beam_a: MeshInstance3D = $Lens/BeamA
@onready var beam_b: MeshInstance3D = $Lens/BeamB
@onready var spot_a: SpotLight3D = $Lens/SpotA
@onready var spot_b: SpotLight3D = $Lens/SpotB
@onready var glow: OmniLight3D = $Glow
@onready var bulb: MeshInstance3D = $Bulb
@onready var _bulb_material: StandardMaterial3D = bulb.mesh.material
@onready var _beam_material: ShaderMaterial = beam_a.mesh.material


## Called with every state update. On the host the angle is exact, so we just copy it.
func apply_state(p_lit: bool, p_angle: float, p_speed: float, p_width: float, exact: bool) -> void:
	lit = p_lit
	speed = p_speed
	width = p_width
	if exact:
		_angle = p_angle
	else:
		# Nudge toward the host's angle instead of jumping, so the beams never stutter
		# (but jump when far off, e.g. right after joining).
		var off := angle_difference(_angle, p_angle)
		_angle = p_angle if absf(off) > 0.6 else _angle + off * 0.35


func _process(delta: float) -> void:
	if lit:
		_angle = wrapf(_angle + speed * delta, -PI, PI)
	lens.rotation.y = _angle
	_brightness = move_toward(_brightness, 1.0 if lit else 0.0, delta * (1.5 if lit else 3.0))
	# A little flicker, like a real flame.
	var flicker := 1.0 + sin(Time.get_ticks_msec() * 0.023) * 0.03 + sin(Time.get_ticks_msec() * 0.051) * 0.02
	var b := _brightness * flicker
	_beam_material.set_shader_parameter("intensity", 0.55 * b)
	beam_a.visible = b > 0.01
	beam_b.visible = b > 0.01
	beam_a.scale = Vector3(width, 1.0, width)
	beam_b.scale = Vector3(width, 1.0, width)
	spot_a.light_energy = 12.0 * b
	spot_b.light_energy = 12.0 * b
	spot_a.spot_angle = 7.0 * width
	spot_b.spot_angle = 7.0 * width
	glow.light_energy = 1.6 * b
	_bulb_material.emission_energy_multiplier = 0.2 + 3.0 * b
