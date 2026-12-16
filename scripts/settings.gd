extends Node
## Autoload "Settings": options that are remembered between launches
## (volumes, voice chat, mouse and controller, graphics). Saved in user://options.cfg.
## The settings panel (settings_panel.gd) changes these. Key bindings live in controls.gd.

signal changed

const PATH := "user://options.cfg"

enum Quality { LOW, MEDIUM, HIGH }
enum VoiceMode { OFF, PUSH_TO_TALK, OPEN_MIC }

const QUALITY_NAMES := ["Low", "Medium", "High"]
const VOICE_MODE_NAMES := ["Off", "Push to talk", "Open mic"]

var music_volume := 0.8
var sfx_volume := 0.9
var voice_volume := 1.0
var voice_mode := VoiceMode.PUSH_TO_TALK
## Open mic only sends when you're louder than this (0 = everything, 1 = shouting).
var mic_sensitivity := 0.35
var mouse_sensitivity := 1.0
var pad_look_speed := 1.0
var invert_y := false
## Head bob, landing dip, sprint zoom and storm shake (some people get motion sick from them).
var camera_motion := true
var fullscreen := false
var quality := Quality.HIGH
## Draw the 3D world at this share of the window size (FSR upscales it): faster on weak PCs.
var render_scale := 1.0
var vsync := true

var _bus_base_db: Dictionary = {}  # bus name -> its volume in default_bus_layout.tres


func _ready() -> void:
	for bus: String in ["Music", "SFX", "Voice"]:
		var index := AudioServer.get_bus_index(bus)
		_bus_base_db[bus] = AudioServer.get_bus_volume_db(index) if index >= 0 else 0.0
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		music_volume = cfg.get_value("audio", "music", music_volume)
		sfx_volume = cfg.get_value("audio", "sfx", sfx_volume)
		voice_volume = cfg.get_value("audio", "voice", voice_volume)
		voice_mode = clampi(cfg.get_value("audio", "voice_mode", voice_mode), 0, 2) as VoiceMode
		mic_sensitivity = cfg.get_value("audio", "mic_sensitivity", mic_sensitivity)
		mouse_sensitivity = cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity)
		pad_look_speed = cfg.get_value("controls", "pad_look_speed", pad_look_speed)
		invert_y = cfg.get_value("controls", "invert_y", invert_y)
		camera_motion = cfg.get_value("controls", "camera_motion", camera_motion)
		fullscreen = cfg.get_value("video", "fullscreen", fullscreen)
		quality = clampi(cfg.get_value("video", "quality", quality), 0, 2) as Quality
		render_scale = clampf(cfg.get_value("video", "render_scale", render_scale), 0.5, 1.0)
		vsync = cfg.get_value("video", "vsync", vsync)
	apply()


## Use the current values (call save() too, to remember them).
func apply() -> void:
	_set_bus("Music", music_volume)
	_set_bus("SFX", sfx_volume)
	_set_bus("Voice", voice_volume)
	_apply_window()
	_apply_viewport(get_tree().root)
	changed.emit()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)  # keep the key bindings (controls.gd) in the same file
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "voice", voice_volume)
	cfg.set_value("audio", "voice_mode", voice_mode)
	cfg.set_value("audio", "mic_sensitivity", mic_sensitivity)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "pad_look_speed", pad_look_speed)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "camera_motion", camera_motion)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "quality", quality)
	cfg.set_value("video", "render_scale", render_scale)
	cfg.set_value("video", "vsync", vsync)
	cfg.save(PATH)


# --- Graphics ------------------------------------------------------------------------------------

## How much rain to draw (fewer drops on Low).
func rain_amount() -> float:
	return [0.35, 0.7, 1.0][quality]


## Applies the quality preset to a world: the environment's effects and which lights cast shadows.
## (Called by the weather in the game and by the menu backdrop, whenever settings change.)
func apply_to_world(environment: Environment, moon: Light3D, shadow_lights: Array) -> void:
	environment.ssao_enabled = quality == Quality.HIGH
	environment.glow_enabled = quality != Quality.LOW
	if moon != null:
		moon.shadow_enabled = quality != Quality.LOW
		(moon as DirectionalLight3D).directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL \
			if quality == Quality.LOW else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	for light: Light3D in shadow_lights:
		if is_instance_valid(light):
			light.shadow_enabled = quality == Quality.HIGH


func _apply_viewport(viewport: Viewport) -> void:
	if render_scale < 0.99:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	else:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = render_scale
	viewport.msaa_3d = Viewport.MSAA_2X if quality == Quality.HIGH else Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality == Quality.MEDIUM \
		else Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.mesh_lod_threshold = [4.0, 2.0, 1.0][quality]
	viewport.positional_shadow_atlas_size = [1024, 2048, 4096][quality]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][quality], true)


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	var sync_mode := DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != sync_mode:
		DisplayServer.window_set_vsync_mode(sync_mode)


func _set_bus(bus: String, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, volume <= 0.001)
	AudioServer.set_bus_volume_db(index, _bus_base_db.get(bus, 0.0) + linear_to_db(maxf(volume, 0.001)))
