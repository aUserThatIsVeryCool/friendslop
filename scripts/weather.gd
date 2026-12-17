extends Node3D
## Rain, fog, lightning, wind sounds and the sunrise. Looks and sounds only:
## the host decides the weather (game.gd) and every computer draws it here.
## Also: the tower's wooden floors creak in the wind, and gulls come back at dawn.
## The graphics quality setting (settings.gd) is applied here too.

const NIGHT_SKY_TOP := Color(0.01, 0.015, 0.035)
const NIGHT_SKY_HORIZON := Color(0.05, 0.07, 0.11)
const DAWN_SKY_TOP := Color(0.25, 0.38, 0.6)
const DAWN_SKY_HORIZON := Color(0.95, 0.6, 0.42)
const NIGHT_FOG := Color(0.05, 0.07, 0.1)
const DAWN_FOG := Color(0.62, 0.55, 0.55)
## Wind, rain, surf and thunder play here: this bus muffles them while you are indoors.
const WEATHER_BUS := &"Weather"
const OPEN_CUTOFF := 18000.0  # Hz, outside
const MUFFLED_CUTOFF := 750.0  # Hz, inside the tower
const ROOM_WET := 0.16  # how much the stone tower echoes

## Targets set by the game; the visuals ease toward them.
var storm := 0.0
var fog := 0.0
var dawn := 0.0
var wind := Vector3.ZERO

var _storm_shown := 0.0
var _fog_shown := 0.0
var _dawn_shown := 0.0
var _flash := 0.0
var _sea_sound: AudioStreamPlayer
var _creak_timer := 8.0
var _creak: AudioStreamPlayer3D
## The harmless gulls circling at dawn: [model, radius, height, speed, angle].
var _dawn_gulls: Array = []
var _gull_call_timer := 2.0
var _indoors := 0.0  # 0 = outside, 1 = inside the tower (eases between the two)
var _muffle: AudioEffectLowPassFilter
var _reverb: AudioEffectReverb

@onready var environment: Environment = $WorldEnvironment.environment
@onready var sky_material: ProceduralSkyMaterial = environment.sky.sky_material
@onready var moon: DirectionalLight3D = $Moon
@onready var rain: GPUParticles3D = $Rain
@onready var rain_material: ParticleProcessMaterial = rain.process_material
@onready var wind_sound: AudioStreamPlayer = $WindSound
@onready var rain_sound: AudioStreamPlayer = $RainSound
@onready var sea_material: ShaderMaterial = ($"../Sea" as MeshInstance3D).mesh.material


func _ready() -> void:
	wind_sound.stream = Sfx.get_loop("wind_loop")
	rain_sound.stream = Sfx.get_loop("rain_loop")
	wind_sound.volume_db = -60.0
	rain_sound.volume_db = -60.0
	wind_sound.play()
	rain_sound.play()
	# Surf crashing on the rocks, always there in the background.
	_sea_sound = AudioStreamPlayer.new()
	_sea_sound.stream = Sfx.get_loop("sea_loop")
	_sea_sound.bus = WEATHER_BUS
	_sea_sound.volume_db = -60.0
	add_child(_sea_sound)
	_sea_sound.play()
	wind_sound.bus = WEATHER_BUS
	rain_sound.bus = WEATHER_BUS
	var weather_bus := AudioServer.get_bus_index(WEATHER_BUS)
	if weather_bus >= 0:
		_muffle = AudioServer.get_bus_effect(weather_bus, 0) as AudioEffectLowPassFilter
	var sfx_bus := AudioServer.get_bus_index(Sfx.BUS)
	if sfx_bus >= 0 and AudioServer.get_bus_effect_count(sfx_bus) > 0:
		_reverb = AudioServer.get_bus_effect(sfx_bus, 0) as AudioEffectReverb
	_creak = AudioStreamPlayer3D.new()
	_creak.bus = Sfx.BUS
	_creak.max_distance = 16.0
	_creak.unit_size = 4.0
	add_child(_creak)
	Settings.changed.connect(_apply_quality)
	_apply_quality()


func _apply_quality() -> void:
	Settings.apply_to_world(environment, moon, [get_node_or_null("../Tower/GroundLight")])


func set_targets(p_storm: float, p_fog: float, p_dawn: float, p_wind: Vector3) -> void:
	storm = p_storm
	fog = p_fog
	dawn = p_dawn
	wind = p_wind


## A lightning flash, with thunder a moment later.
func lightning() -> void:
	_flash = 1.0
	var delay := randf_range(0.3, 1.2)
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		Sfx.play_ui("thunder", randf_range(-4.0, 0.0), WEATHER_BUS)
		Player.add_shake(0.3))


func _process(delta: float) -> void:
	var ease_weight := 1.0 - exp(-0.6 * delta)
	_storm_shown = lerpf(_storm_shown, storm, ease_weight)
	_fog_shown = lerpf(_fog_shown, fog, 1.0 - exp(-0.9 * delta))
	_dawn_shown = lerpf(_dawn_shown, dawn, 1.0 - exp(-0.8 * delta))
	_flash = maxf(0.0, _flash - delta * 2.5)
	var flicker := _flash * (0.6 + 0.4 * sin(_flash * 40.0))

	Ocean.storm = _storm_shown
	sea_material.set_shader_parameter("storm", _storm_shown)
	sea_material.set_shader_parameter("sea_time", Ocean.time())

	# Sky and light.
	sky_material.sky_top_color = NIGHT_SKY_TOP.lerp(DAWN_SKY_TOP, _dawn_shown).lerp(Color(0.6, 0.65, 0.8), flicker * 0.6)
	sky_material.sky_horizon_color = NIGHT_SKY_HORIZON.lerp(DAWN_SKY_HORIZON, _dawn_shown).lerp(Color(0.7, 0.75, 0.9), flicker * 0.6)
	sky_material.ground_horizon_color = sky_material.sky_horizon_color
	sky_material.ground_bottom_color = sky_material.sky_top_color
	moon.light_energy = lerpf(0.3, 1.1, _dawn_shown) + flicker * 2.5
	moon.light_color = Color(0.55, 0.65, 0.9).lerp(Color(1.0, 0.75, 0.55), _dawn_shown)
	environment.ambient_light_energy = lerpf(0.5, 1.0, _dawn_shown) + flicker * 1.5

	# Fog: a little haze in any storm, a thick wall when the fog rolls in.
	environment.fog_density = 0.006 + _storm_shown * 0.008 + _fog_shown * 0.075
	environment.fog_light_color = NIGHT_FOG.lerp(DAWN_FOG, _dawn_shown).lerp(Color(0.5, 0.55, 0.65), flicker * 0.5)

	# Rain follows the camera so it's always around you.
	var camera := get_viewport().get_camera_3d()
	var sheltered := false
	if camera != null:
		rain.global_position = camera.global_position + Vector3(wind.x, 10.0, wind.z) * Vector3(-0.4, 1.0, -0.4)
		sheltered = Layout.is_sheltered(camera.global_position)
	var rain_amount := clampf(_storm_shown * 1.2 - _dawn_shown, 0.0, 1.0)
	rain.amount_ratio = 0.0 if sheltered else rain_amount * Settings.rain_amount()
	rain.emitting = rain.amount_ratio > 0.02
	rain_material.gravity = Vector3(wind.x * 0.8, -40.0, wind.z * 0.8)

	# Sounds: muffled indoors (quieter and duller), and the tower echoes a little.
	_indoors = move_toward(_indoors, 1.0 if sheltered else 0.0, delta * 2.5)
	_apply_acoustics()
	var muffle := -5.0 * _indoors
	var wind_strength := clampf(_storm_shown * 0.8 + wind.length() / 25.0, 0.0, 1.0) * (1.0 - _dawn_shown * 0.8)
	wind_sound.volume_db = linear_to_db(maxf(wind_strength, 0.001)) - 4.0 + muffle
	wind_sound.pitch_scale = 0.8 + wind_strength * 0.5
	rain_sound.volume_db = linear_to_db(maxf(rain_amount, 0.001)) - 6.0 + muffle
	# The surf is loudest down by the water and in a storm.
	var height := 0.0 if camera == null else clampf((camera.global_position.y - Layout.GROUND_Y) / 12.0, 0.0, 1.0)
	_sea_sound.volume_db = linear_to_db(0.35 + _storm_shown * 0.65) - 8.0 - height * 6.0 + muffle

	_creak_sounds(delta, camera)
	_dawn_birds(delta)


## Back to the menu: no muffling or echo there.
func _exit_tree() -> void:
	_indoors = 0.0
	_apply_acoustics()


func _apply_acoustics() -> void:
	if _muffle != null:
		_muffle.cutoff_hz = exp(lerpf(log(OPEN_CUTOFF), log(MUFFLED_CUTOFF), _indoors))
	if _reverb != null:
		_reverb.wet = ROOM_WET * _indoors
		var sfx_bus := AudioServer.get_bus_index(Sfx.BUS)
		var echo := _indoors > 0.01
		if AudioServer.is_bus_effect_enabled(sfx_bus, 0) != echo:
			AudioServer.set_bus_effect_enabled(sfx_bus, 0, echo)


## Old wood creaking somewhere in the tower (more often when the storm is strong).
func _creak_sounds(delta: float, camera: Camera3D) -> void:
	_creak_timer -= delta
	if _creak_timer > 0.0:
		return
	_creak_timer = randf_range(6.0, 14.0) / (1.0 + _storm_shown * 1.5)
	if camera == null or Layout.flat_distance(camera.global_position) > 9.0 or Sfx.quitting:
		return
	var a := randf() * TAU
	var r := randf_range(1.0, 2.6)
	var y := clampf(camera.global_position.y + randf_range(-3.0, 3.0), Layout.GROUND_Y + 0.5, Layout.TOWER_TOP_Y + 1.0)
	_creak.global_position = Vector3(sin(a) * r, y, cos(a) * r)
	_creak.stream = Sfx.get_variations("creak")
	_creak.pitch_scale = randf_range(0.85, 1.1)
	_creak.volume_db = randf_range(-10.0, -4.0) + _storm_shown * 3.0
	_creak.play()


## At dawn a few gulls come back and circle the lighthouse, calling.
func _dawn_birds(delta: float) -> void:
	var want := _dawn_shown > 0.6
	if want and _dawn_gulls.is_empty():
		for i in 4:
			var model := Node3D.new()
			var bird := Gull.build_model()
			model.add_child(bird)
			add_child(model)
			var anim: AnimationPlayer = bird.find_children("*", "AnimationPlayer", true, false)[0]
			anim.play("Flying")
			anim.speed_scale = randf_range(0.5, 0.8)
			_dawn_gulls.append([model, randf_range(12.0, 26.0), randf_range(14.0, 22.0),
				randf_range(0.18, 0.3) * (1 if i % 2 == 0 else -1), randf() * TAU])
	elif not want and not _dawn_gulls.is_empty():
		for gull: Array in _dawn_gulls:
			(gull[0] as Node3D).queue_free()
		_dawn_gulls.clear()
	if _dawn_gulls.is_empty():
		return
	for gull: Array in _dawn_gulls:
		gull[4] += gull[3] * delta
		var model: Node3D = gull[0]
		var angle: float = gull[4]
		var radius: float = gull[1]
		model.position = Vector3(sin(angle) * radius, gull[2] + sin(angle * 3.0) * 1.0, cos(angle) * radius)
		# Fly along the circle, leaning into the turn.
		var forward := Vector3(cos(angle), 0, -sin(angle)) * signf(gull[3])
		model.rotation = Vector3(0, atan2(-forward.x, -forward.z), 0.35 * signf(gull[3]))
	_gull_call_timer -= delta
	if _gull_call_timer <= 0.0 and not Sfx.quitting:
		_gull_call_timer = randf_range(2.5, 7.0)
		var caller: Node3D = (_dawn_gulls.pick_random() as Array)[0]
		var call_sound := "gull_long" if randf() < 0.15 else "gull"
		Sfx.play_at(caller.global_position, call_sound, randf_range(0.9, 1.1), -4.0, 70.0)
