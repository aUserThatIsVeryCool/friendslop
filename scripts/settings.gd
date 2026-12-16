extends Node
## Autoload "Settings": options that are remembered between launches
## (sound volumes, mouse sensitivity, fullscreen). Saved in user://options.cfg.
## The settings panel (settings_panel.gd) changes these.

signal changed

const PATH := "user://options.cfg"

var music_volume := 0.8
var sfx_volume := 0.9
var mouse_sensitivity := 1.0
var fullscreen := false

var _bus_base_db: Dictionary = {}  # bus name -> its volume in default_bus_layout.tres


func _ready() -> void:
	for bus: String in ["Music", "SFX"]:
		var index := AudioServer.get_bus_index(bus)
		_bus_base_db[bus] = AudioServer.get_bus_volume_db(index) if index >= 0 else 0.0
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		music_volume = cfg.get_value("audio", "music", music_volume)
		sfx_volume = cfg.get_value("audio", "sfx", sfx_volume)
		mouse_sensitivity = cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity)
		fullscreen = cfg.get_value("video", "fullscreen", fullscreen)
	apply()


## Use the current values (call save() too, to remember them).
func apply() -> void:
	_set_bus("Music", music_volume)
	_set_bus("SFX", sfx_volume)
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
	changed.emit()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.save(PATH)


func _set_bus(bus: String, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, volume <= 0.001)
	AudioServer.set_bus_volume_db(index, _bus_base_db.get(bus, 0.0) + linear_to_db(maxf(volume, 0.001)))
