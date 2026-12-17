extends Node
## Autoload "Voice": proximity voice chat over the game's own network connection (no Steam needed).
##
## Your microphone is recorded on the "Mic" bus (muted, so you don't hear yourself), squeezed to
## 16 kHz μ-law (about 16 KB per second, only while you talk) and sent to everyone in small packets.
## Every keeper plays the others' voices from their head in 3D (see player.gd), so friends sound
## louder up close and muffled through walls.
##
## Push to talk (B, or LB on a controller) is the default. "Open mic" sends whenever you are louder
## than the threshold in the settings.

const RATE := 16000
const PACKET_SAMPLES := 640  # 40 ms of sound per packet
const HANGOVER := 0.4  # open mic keeps sending this long after you go quiet
const MU_BIAS := 0x84
const MU_CLIP := 32635

## How loud the microphone is right now (0..1). Shown as a meter in the settings.
var level := 0.0
## True while we are sending our voice.
var transmitting := false
## Set by the settings panel while it is open, so you can test your microphone in the menu.
var monitoring := false

# How loud each other keeper's voice plays for us (pause menu, crew list). Only on this computer,
# by peer id, forgotten when we leave the game.
var _volume: Dictionary = {}  # peer id -> 0..2 (1 = normal)
var _muted: Dictionary = {}   # peer id -> true

var _mic: AudioStreamPlayer
var _capture: AudioEffectCapture
var _step := 3.0  # input samples per 16 kHz sample
var _phase := 0.0
var _acc := 0.0
var _acc_count := 0
var _pending := PackedFloat32Array()
var _last_loud := -10.0
var _last_packet := -10.0

static var _encode_table := PackedByteArray()  # 16-bit sample / 4 -> μ-law byte
static var _decode_table := PackedFloat32Array()  # μ-law byte -> sample (-1..1)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_tables()
	var bus := AudioServer.get_bus_index("Mic")
	if bus >= 0:
		for i in AudioServer.get_bus_effect_count(bus):
			if AudioServer.get_bus_effect(bus, i) is AudioEffectCapture:
				_capture = AudioServer.get_bus_effect(bus, i)
	_step = AudioServer.get_mix_rate() / RATE
	Network.disconnected.connect(func(_reason: String) -> void:
		_volume.clear()
		_muted.clear())


func is_muted(peer_id: int) -> bool:
	return _muted.has(peer_id)


func set_muted(peer_id: int, muted: bool) -> void:
	if muted:
		_muted[peer_id] = true
	else:
		_muted.erase(peer_id)


## 0..2, 1 is normal.
func volume_of(peer_id: int) -> float:
	return _volume.get(peer_id, 1.0)


func set_volume(peer_id: int, volume: float) -> void:
	_volume[peer_id] = clampf(volume, 0.0, 2.0)


func _process(_delta: float) -> void:
	var want_mic := monitoring or (Settings.voice_mode != Settings.VoiceMode.OFF and _local_player() != null)
	if DisplayServer.get_name() == "headless":
		want_mic = false  # (automated tests: no sound card; they use submit_samples instead)
	if want_mic != (_mic != null):
		_set_mic(want_mic)
	if _mic == null or _capture == null:
		# Nothing coming in (no microphone open, and no test samples lately).
		if Time.get_ticks_msec() / 1000.0 - _last_packet > 0.25:
			level = move_toward(level, 0.0, 0.05)
			transmitting = false
		return
	var available := _capture.get_frames_available()
	if available > 0:
		_take(_capture.get_buffer(available))


## Feeds sound (16 kHz, -1..1) into the sender. The microphone path ends here too;
## the automated tests use it to send voice without a real microphone.
func submit_samples(samples: PackedFloat32Array) -> void:
	_pending.append_array(samples)
	while _pending.size() >= PACKET_SAMPLES:
		var packet := _pending.slice(0, PACKET_SAMPLES)
		_pending = _pending.slice(PACKET_SAMPLES)
		_send(packet)


func _set_mic(on: bool) -> void:
	if on:
		_mic = AudioStreamPlayer.new()
		_mic.stream = AudioStreamMicrophone.new()
		_mic.bus = &"Mic"
		add_child(_mic)
		_mic.play()
		if _capture != null:
			_capture.clear_buffer()
	else:
		_mic.stop()
		_mic.queue_free()
		_mic = null
		_pending.clear()


## Microphone frames (stereo, mix rate) -> 16 kHz mono, by averaging (a simple low-pass).
func _take(frames: PackedVector2Array) -> void:
	var out := PackedFloat32Array()
	out.resize(int(frames.size() / _step) + 2)
	var count := 0
	for frame in frames:
		_acc += (frame.x + frame.y) * 0.5
		_acc_count += 1
		_phase += 1.0
		if _phase >= _step:
			_phase -= _step
			out[count] = _acc / _acc_count
			count += 1
			_acc = 0.0
			_acc_count = 0
	out.resize(count)
	submit_samples(out)


func _send(packet: PackedFloat32Array) -> void:
	var sum := 0.0
	for sample in packet:
		sum += sample * sample
	var rms := sqrt(sum / packet.size())
	_last_packet = Time.get_ticks_msec() / 1000.0
	level = clampf(rms * 6.0, 0.0, 1.0)
	var now := Time.get_ticks_msec() / 1000.0
	if level > lerpf(0.04, 0.6, Settings.mic_sensitivity):
		_last_loud = now
	var player := _local_player()
	match Settings.voice_mode:
		Settings.VoiceMode.PUSH_TO_TALK:
			transmitting = _push_to_talk_held()
		Settings.VoiceMode.OPEN_MIC:
			transmitting = now - _last_loud < HANGOVER
		_:
			transmitting = false
	if transmitting and player != null:
		player.send_voice(encode(packet))


func _push_to_talk_held() -> bool:
	# Not while typing in the chat (B would be a letter there).
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return false
	return Input.is_action_pressed("push_to_talk")


func _local_player() -> Node:
	if not Network.is_online() and not multiplayer.is_server():
		return null
	var game := get_tree().get_first_node_in_group("game")
	if game == null:
		return null
	return game.get_player(multiplayer.get_unique_id())


# --- μ-law (the telephone codec: 8 bits per sample, sounds fine for voices) -----------------------

func encode(samples: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(samples.size())
	for i in samples.size():
		var value := clampi(int(samples[i] * 32767.0), -32768, 32767)
		out[i] = _encode_table[(value + 32768) >> 2]
	return out


func decode(data: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(data.size())
	for i in data.size():
		out[i] = _decode_table[data[i]]
	return out


static func _build_tables() -> void:
	if not _decode_table.is_empty():
		return
	_decode_table.resize(256)
	for byte in 256:
		var inverted := ~byte & 0xFF
		var exponent := (inverted >> 4) & 0x07
		var sample := (((inverted & 0x0F) << 3) + MU_BIAS) << exponent
		sample -= MU_BIAS
		_decode_table[byte] = (-sample if inverted & 0x80 else sample) / 32768.0
	_encode_table.resize(16384)
	for i in 16384:
		_encode_table[i] = _encode_one((i << 2) - 32768)


static func _encode_one(sample: int) -> int:
	var sign_bit := 0
	if sample < 0:
		sign_bit = 0x80
		sample = -sample
	sample = mini(sample, MU_CLIP) + MU_BIAS
	var exponent := 7
	var mask := 0x4000
	while exponent > 0 and (sample & mask) == 0:
		exponent -= 1
		mask >>= 1
	var mantissa := (sample >> (exponent + 3)) & 0x0F
	return ~(sign_bit | (exponent << 4) | mantissa) & 0xFF
