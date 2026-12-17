extends Node
## Autoload "Sfx": plays the game's sound effects.
##
## The sounds are real recordings from free (CC0) sound libraries, see CREDITS.md.
## Only the three keeper voice sounds (yell, oof, squeak) are still synthesized
## here from math, until we record real voices.

const AUDIO_DIR := "res://assets/audio/"
const FILES := {
	"horn": "sfx/horn.ogg",
	"thunder": "sfx/thunder.ogg",
	"ship_bell": "sfx/ship_bell.ogg",
	"splash": "sfx/splash.ogg",
	"glug": "sfx/glug.ogg",
	"hammer": "sfx/hammer.ogg",
	"crash": "sfx/crash.ogg",
	"wreck": "sfx/wreck.ogg",
	"thud": "sfx/thud.ogg",
	"screech": "sfx/screech.ogg",
	"creature_hurt": "sfx/creature_hurt.ogg",
	"cash": "sfx/cash.ogg",
	"pop": "sfx/pop.ogg",
	"gust": "sfx/gust.ogg",
	"gull_scared": "sfx/gull_scared.ogg",
	"gull_long": "sfx/gull_long.ogg",
	"douse": "sfx/douse.ogg",
	"fill": "sfx/fill.ogg",
	"clockwork_jam": "sfx/clockwork_jam.ogg",
	"explosion": "sfx/explosion.ogg",
	"boss_roar": "sfx/boss_roar.ogg",
	"boss_slam": "sfx/boss_slam.ogg",
	"eel_hiss": "sfx/eel_hiss.ogg",
	"big_splash": "sfx/big_splash.ogg",
	"bubbles": "sfx/bubbles.ogg",
	"row": "sfx/row.ogg",
	"clang": "sfx/clang.ogg",
	"scrape": "sfx/scrape.ogg",
	"ignite": "sfx/ignite.ogg",
	"wave_crash": "sfx/wave_crash.ogg",
	"click": "ui/click.ogg",
	"hover": "ui/hover.ogg",
	"buy": "ui/buy.ogg",
	"error": "ui/error.ogg",
	"chat": "ui/chat.ogg",
	# Short musical stings (Kevin MacLeod, CC-BY 4.0).
	"win": "music/sting_dawn.ogg",
	"lose": "music/sting_fired.ogg",
	"lamp_out": "music/sting_lamp_out.ogg",
	"bell": "music/sting_new_season.ogg",
	# Ambience loops.
	"wind_loop": "ambience/wind_loop.ogg",
	"rain_loop": "ambience/rain_loop.ogg",
	"sea_loop": "ambience/sea_loop.ogg",
	"fire_loop": "ambience/fire_loop.ogg",
	"clockwork_loop": "ambience/clockwork_loop.ogg",
	"alarm_loop": "ambience/alarm_loop.ogg",
}
## Sounds with several takes, picked at random each time: name -> number of files (name_1.ogg ...).
const VARIATIONS := {"step_wood": 4, "step_ground": 4, "step_wet": 3, "gull": 4, "creak": 3}
const SYNTH_RATE := 22050
const BUS := &"SFX"

## True while the game is shutting down: no new sounds start then.
var quitting := false
var _cache: Dictionary = {}


func _ready() -> void:
	# Closing the window goes through quit_game(), so sounds stop cleanly first.
	get_tree().auto_accept_quit = false
	# Every button in the game clicks and ticks.
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var button := node as BaseButton
		button.pressed.connect(func() -> void: play_ui("click", -8.0))
		button.mouse_entered.connect(func() -> void:
			if not button.disabled:
				play_ui("hover", -18.0))


func get_sound(id: String) -> AudioStream:
	if VARIATIONS.has(id):
		return get_variations(id)
	if not _cache.has(id):
		_cache[id] = _load(id)
	return _cache[id]


## A random pick of several recordings of the same thing (like footsteps), with slight pitch changes.
func get_variations(id: String) -> AudioStream:
	var key := id + "#variations"
	if not _cache.has(key):
		var randomizer := AudioStreamRandomizer.new()
		randomizer.random_pitch = 1.1
		randomizer.random_volume_offset_db = 2.0
		for i in VARIATIONS.get(id, 0):
			randomizer.add_stream(-1, load(AUDIO_DIR + "sfx/%s_%d.ogg" % [id, i + 1]))
		_cache[key] = randomizer
	return _cache[key]


## A looping sound (wind, rain, sea, fire...). These files are imported with "loop" switched on.
func get_loop(id: String) -> AudioStream:
	return get_sound(id)


## Play a sound at a point in the 3D world (gets quieter with distance).
func play_at(pos: Vector3, id: String, pitch := 1.0, volume_db := 0.0, max_distance := 45.0) -> void:
	if quitting:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = get_sound(id)
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.max_distance = max_distance
	player.bus = BUS
	add_child(player)
	player.global_position = pos
	player.finished.connect(player.queue_free)
	player.play()


## Play a sound that everyone hears at full volume (UI, announcements).
func play_ui(id: String, volume_db := -4.0, bus := BUS) -> void:
	if quitting:
		return
	var player := AudioStreamPlayer.new()
	player.stream = get_sound(id)
	player.volume_db = volume_db
	player.bus = bus
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


## Stops every sound and the music right away. Call it before quitting, so no sound is
## still playing while the engine shuts down (that leaves "leaked instance" warnings).
func silence_everything() -> void:
	Music.shutdown()
	for node in get_tree().root.find_children("*", "", true, false):
		if node is AudioStreamPlayer:
			(node as AudioStreamPlayer).stop()
		elif node is AudioStreamPlayer3D:
			(node as AudioStreamPlayer3D).stop()


## Quits the game cleanly: stops all sound first and gives the audio thread a moment to let go.
func quit_game() -> void:
	if quitting:
		return
	quitting = true
	silence_everything()
	await get_tree().create_timer(0.2, true, false, true).timeout
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


func _load(id: String) -> AudioStream:
	if FILES.has(id):
		var path: String = AUDIO_DIR + FILES[id]
		if ResourceLoader.exists(path):
			return load(path)
		push_warning("Missing sound file: %s" % path)
	return _to_stream(_synthesize(id))


# --- Synthesized voice sounds -----------------------------------------------------

func _synthesize(id: String) -> PackedFloat32Array:
	match id:
		"yell":
			# A gruff "HEY!": a buzzy tone sliding down with wobble.
			return _tone(0.32, func(t: float) -> float: return lerpf(560.0, 360.0, t / 0.32) + sin(t * 110.0) * 25.0,
				func(p: float) -> float: return 0.55 * _saw(p) + 0.45 * sin(p * TAU * 2.0), 0.015)
		"oof":
			return _tone(0.22, func(t: float) -> float: return lerpf(240.0, 110.0, t / 0.22),
				func(p: float) -> float: return 0.7 * sin(p * TAU) + 0.3 * _square(p), 0.01)
		"scribble":
			return _scribble()
		"squeak":
			return _tone(0.18, func(t: float) -> float: return 1400.0 + sin(t / 0.18 * PI) * 600.0,
				func(p: float) -> float: return sin(p * TAU) * 0.8 + _saw(p) * 0.2, 0.01)
	push_warning("Unknown sound: %s" % id)
	return PackedFloat32Array([0.0])


## A pen scratching a signature: short bursts of bright, filtered noise.
func _scribble() -> PackedFloat32Array:
	var n := int(0.55 * SYNTH_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	var band := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in n:
		var t := float(i) / SYNTH_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.35  # cut the hiss a little
		band = low - band * 0.6  # and the rumble
		# Strokes: the pen goes back and forth about 9 times a second, softer at the turns.
		var stroke := absf(sin(t * TAU * 4.5 + sin(t * 23.0) * 0.6))
		var env := minf(t / 0.02, 1.0) * minf((0.55 - t) / 0.08, 1.0)
		out[i] = band * stroke * env * 0.55
	return out


func _saw(p: float) -> float:
	return fposmod(p, 1.0) * 2.0 - 1.0


func _square(p: float) -> float:
	return 1.0 if fposmod(p, 1.0) < 0.5 else -1.0


## A tone whose frequency follows freq_fn(time) and whose shape is wave_fn(phase).
func _tone(duration: float, freq_fn: Callable, wave_fn: Callable, attack: float) -> PackedFloat32Array:
	var n := int(duration * SYNTH_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / SYNTH_RATE
		phase += freq_fn.call(t) / SYNTH_RATE
		var env := minf(t / attack, 1.0) * pow(1.0 - t / duration, 1.5)
		out[i] = wave_fn.call(phase) * env * 0.8
	return out


func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SYNTH_RATE
	stream.stereo = false
	stream.data = bytes
	return stream
