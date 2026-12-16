extends Node
## Autoload "Sfx": tiny synthesized sound effects.
##
## Every sound is generated from math when first needed, so the project
## ships with zero audio files. Swap in real .wav/.ogg files whenever you like.
## (These are placeholders: real sounds are on the to-do list in DESIGN.md.)

const RATE := 22050

var _cache: Dictionary = {}


func get_sound(id: String) -> AudioStreamWAV:
	if not _cache.has(id):
		_cache[id] = _to_stream(_generate(id))
	return _cache[id]


## Play a sound at a point in the 3D world (gets quieter with distance).
func play_at(pos: Vector3, id: String, pitch := 1.0, volume_db := 0.0) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = get_sound(id)
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.max_distance = 45.0
	add_child(player)
	player.global_position = pos
	player.finished.connect(player.queue_free)
	player.play()


## Play a sound that everyone hears at full volume (UI, announcements).
func play_ui(id: String, volume_db := -4.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = get_sound(id)
	player.volume_db = volume_db
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _generate(id: String) -> PackedFloat32Array:
	match id:
		"yell":
			# A gruff "HEY!": a buzzy tone sliding down with wobble.
			return _tone(0.32, func(t: float) -> float: return lerpf(560.0, 360.0, t / 0.32) + sin(t * 110.0) * 25.0,
				func(p: float) -> float: return 0.55 * _saw(p) + 0.45 * sin(p * TAU * 2.0), 0.015)
		"oof":
			return _tone(0.22, func(t: float) -> float: return lerpf(240.0, 110.0, t / 0.22),
				func(p: float) -> float: return 0.7 * sin(p * TAU) + 0.3 * _square(p), 0.01)
		"squeak":
			return _tone(0.18, func(t: float) -> float: return 1400.0 + sin(t / 0.18 * PI) * 600.0,
				func(p: float) -> float: return sin(p * TAU) * 0.8 + _saw(p) * 0.2, 0.01)
		"crash":
			return _noise_burst(0.45, 9.0)
		"thud":
			return _tone(0.12, func(t: float) -> float: return lerpf(140.0, 60.0, t / 0.12),
				func(p: float) -> float: return sin(p * TAU), 0.003)
		"bell":
			return _mix([_bell(784.0, 0.0), _bell(659.0, 0.3)])
		"win":
			return _mix([_blip(523.0, 0.0), _blip(659.0, 0.12), _blip(784.0, 0.24), _blip(1046.0, 0.36, 0.45)])
		"lose":
			return _mix([_wah(392.0, 0.0), _wah(370.0, 0.35), _wah(349.0, 0.7), _wah(330.0, 1.05, 0.8)])
		"pop":
			return _tone(0.06, func(_t: float) -> float: return 900.0,
				func(p: float) -> float: return sin(p * TAU), 0.002)
		"horn":
			return _horn()
		"thunder":
			return _rumble(2.8, 1.1, 0.04)
		"splash":
			return _noise_burst(0.5, 7.0)
		"glug":
			return _mix([_glug(170.0, 0.0), _glug(140.0, 0.15), _glug(160.0, 0.3), _glug(120.0, 0.45)])
		"hammer":
			return _mix([{"start": 0.0, "data": _tone(0.14, func(_t: float) -> float: return 1250.0,
				func(p: float) -> float: return sin(p * TAU) + 0.5 * sin(p * TAU * 1.47), 0.001)},
				{"start": 0.0, "data": _noise_burst(0.05, 60.0)}])
		"screech":
			return _tone(0.5, func(t: float) -> float: return 700.0 + sin(t / 0.5 * PI) * 800.0 + sin(t * 90.0) * 60.0,
				func(p: float) -> float: return 0.6 * _saw(p) + 0.4 * _square(p * 0.5), 0.02)
		"ship_bell":
			return _mix([_bell(1046.0, 0.0), _bell(1046.0, 0.45)])
		"cash":
			return _mix([_blip(1318.0, 0.0, 0.08), _blip(1760.0, 0.08, 0.2)])
		"gust":
			return _rumble(1.6, 1.8, 0.08)
		"wind_loop":
			return _loopable(_smooth_noise(4.0, 0.015))
		"rain_loop":
			return _loopable(_smooth_noise(3.0, 0.45))
	push_warning("Unknown sound: %s" % id)
	return PackedFloat32Array([0.0])


# --- Little synth helpers ---------------------------------------------------------

func _saw(p: float) -> float:
	return fposmod(p, 1.0) * 2.0 - 1.0


func _square(p: float) -> float:
	return 1.0 if fposmod(p, 1.0) < 0.5 else -1.0


## A tone whose frequency follows freq_fn(time) and whose shape is wave_fn(phase).
func _tone(duration: float, freq_fn: Callable, wave_fn: Callable, attack: float) -> PackedFloat32Array:
	var n := int(duration * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += freq_fn.call(t) / RATE
		var env := minf(t / attack, 1.0) * pow(1.0 - t / duration, 1.5)
		out[i] = wave_fn.call(phase) * env * 0.8
	return out


func _noise_burst(duration: float, decay: float) -> PackedFloat32Array:
	var n := int(duration * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		low = lerpf(low, randf_range(-1.0, 1.0), 0.35)
		out[i] = low * exp(-t * decay) * 1.6
	return out


func _bell(freq: float, start: float) -> Dictionary:
	var dur := 0.9
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var s := sin(t * freq * TAU) + 0.5 * sin(t * freq * 2.0 * TAU) + 0.25 * sin(t * freq * 3.0 * TAU)
		out[i] = s * exp(-t * 4.0) * 0.4
	return {"start": start, "data": out}


func _blip(freq: float, start: float, dur := 0.12) -> Dictionary:
	return {"start": start, "data": _tone(dur, func(_t: float) -> float: return freq,
		func(p: float) -> float: return 0.6 * _square(p) * 0.5 + 0.5 * sin(p * TAU), 0.005)}


func _wah(freq: float, start: float, dur := 0.35) -> Dictionary:
	return {"start": start, "data": _tone(dur, func(t: float) -> float: return freq + sin(t * 30.0) * 6.0,
		func(p: float) -> float: return 0.6 * _saw(p) + 0.4 * sin(p * TAU), 0.03)}


## Overlay several {"start": seconds, "data": samples} clips into one.
func _mix(clips: Array) -> PackedFloat32Array:
	var length := 0
	for clip in clips:
		length = maxi(length, int(clip.start * RATE) + clip.data.size())
	var out := PackedFloat32Array()
	out.resize(length)
	for clip in clips:
		var offset := int(clip.start * RATE)
		var data: PackedFloat32Array = clip.data
		for i in data.size():
			out[offset + i] += data[i]
	return out


## A fog horn: two low buzzy notes that swell in and fade out.
func _horn() -> PackedFloat32Array:
	var dur := 2.2
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var t := float(i) / RATE
		p1 += 98.0 / RATE
		p2 += 147.0 / RATE
		var env := minf(t / 0.25, 1.0) * minf((dur - t) / 0.5, 1.0)
		out[i] = (0.5 * _saw(p1) + 0.3 * _saw(p2) + 0.2 * sin(p1 * TAU)) * env * 0.7
	return out


## Low rumbling noise (thunder, gusts).
func _rumble(duration: float, decay: float, smooth: float) -> PackedFloat32Array:
	var data := _smooth_noise(duration, smooth)
	for i in data.size():
		var t := float(i) / RATE
		data[i] *= minf(t / 0.05, 1.0) * exp(-t * decay)
	return data


## Noise smoothed by a simple low-pass filter, scaled to a sensible volume.
func _smooth_noise(duration: float, smooth: float) -> PackedFloat32Array:
	var n := int(duration * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	var peak := 0.001
	for i in n:
		low = lerpf(low, randf_range(-1.0, 1.0), smooth)
		out[i] = low
		peak = maxf(peak, absf(low))
	for i in n:
		out[i] = out[i] / peak * 0.7
	return out


func _glug(freq: float, start: float) -> Dictionary:
	return {"start": start, "data": _tone(0.12, func(t: float) -> float: return freq + t * 400.0,
		func(p: float) -> float: return sin(p * TAU), 0.01)}


## Cross-fades the end into the start so the sound can loop without a click.
func _loopable(data: PackedFloat32Array) -> PackedFloat32Array:
	var fade := int(0.3 * RATE)
	var n := data.size() - fade
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = data[i]
	for i in fade:
		var w := float(i) / fade
		out[i] = data[n + i] * (1.0 - w) + data[i] * w
	return out


func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	return stream


## A looping version of a sound (for wind and rain).
func get_loop(id: String) -> AudioStreamWAV:
	var key := id + "#loop"
	if not _cache.has(key):
		var stream: AudioStreamWAV = get_sound(id).duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = stream.data.size() >> 1  # 2 bytes per sample
		_cache[key] = stream
	return _cache[key]
