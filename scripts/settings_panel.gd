extends VBoxContainer
## The settings, used in the main menu and in the pause menu. Builds its own tabs:
##   Sound & Voice: volumes, voice chat mode, microphone test
##   Graphics: quality preset, render scale, vsync, fullscreen
##   Controls: mouse and controller look, invert Y, and the key bindings (controls_panel.gd)
## Every change is used right away and saved to user://options.cfg.

const ICONS := "res://ui/icons/%s.svg"

var _tabs: TabContainer
var _mic_meter: ProgressBar
var _mic_row: Control


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_tabs)
	_build_sound(_page("Sound & Voice"))
	_build_graphics(_page("Graphics"))
	var controls := _page("Controls")
	_build_look(controls)
	var bindings := ControlsPanel.new()
	bindings.size_flags_vertical = Control.SIZE_EXPAND_FILL
	controls.add_child(bindings)
	visibility_changed.connect(_on_visibility_changed)


func _page(title: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = title
	page.add_theme_constant_override("separation", 10)
	_tabs.add_child(page)
	return page


# --- Sound & Voice --------------------------------------------------------------------------------

func _build_sound(page: VBoxContainer) -> void:
	_add_slider(page, "Music", "music", Settings.music_volume, 0.0, 1.0, func(value: float) -> void:
		Settings.music_volume = value)
	_add_slider(page, "Sounds", "speaker", Settings.sfx_volume, 0.0, 1.0, func(value: float) -> void:
		Settings.sfx_volume = value)
	_add_slider(page, "Voices", "keeper", Settings.voice_volume, 0.0, 1.0, func(value: float) -> void:
		Settings.voice_volume = value)
	page.add_child(HSeparator.new())
	_add_choice(page, "Voice chat", Settings.VOICE_MODE_NAMES, Settings.voice_mode, func(index: int) -> void:
		Settings.voice_mode = index as Settings.VoiceMode
		_mic_row.visible = index == Settings.VoiceMode.OPEN_MIC)
	_mic_row = _add_slider(page, "Mic gate", "speaker", Settings.mic_sensitivity, 0.0, 1.0, func(value: float) -> void:
		Settings.mic_sensitivity = value)
	_mic_row.tooltip_text = "Open mic only sends when you are louder than this."
	_mic_row.visible = Settings.voice_mode == Settings.VoiceMode.OPEN_MIC
	var test := HBoxContainer.new()
	test.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = "Mic test"
	label.custom_minimum_size = Vector2(102, 0)
	test.add_child(label)
	_mic_meter = ProgressBar.new()
	_mic_meter.show_percentage = false
	_mic_meter.max_value = 1.0
	_mic_meter.custom_minimum_size = Vector2(0, 14)
	_mic_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mic_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	test.add_child(_mic_meter)
	page.add_child(test)
	var note := Label.new()
	note.theme_type_variation = &"Caption"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(300, 0)
	note.text = "Friends hear you from your keeper: louder up close, muffled through walls. Push to talk: hold %s." \
		% Controls.key_name("push_to_talk")
	page.add_child(note)


# --- Graphics -----------------------------------------------------------------------------------------

func _build_graphics(page: VBoxContainer) -> void:
	_add_choice(page, "Quality", Settings.QUALITY_NAMES, Settings.quality, func(index: int) -> void:
		Settings.quality = index as Settings.Quality)
	var scale_row := _add_slider(page, "Resolution", "glass", Settings.render_scale, 0.5, 1.0, func(value: float) -> void:
		Settings.render_scale = value)
	scale_row.tooltip_text = "Draws the 3D world smaller and sharpens it back up (AMD FSR). Lower = faster."
	_add_toggle(page, "Fullscreen", Settings.fullscreen, func(on: bool) -> void:
		Settings.fullscreen = on)
	_add_toggle(page, "VSync (no tearing)", Settings.vsync, func(on: bool) -> void:
		Settings.vsync = on)
	var note := Label.new()
	note.theme_type_variation = &"Caption"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(300, 0)
	note.text = "Low: no shadows from lamps, less rain, no glow. Use it (and a lower resolution) on older laptops."
	page.add_child(note)


# --- Controls -------------------------------------------------------------------------------------------

func _build_look(page: VBoxContainer) -> void:
	_add_slider(page, "Mouse", "mouse", Settings.mouse_sensitivity, 0.25, 2.5, func(value: float) -> void:
		Settings.mouse_sensitivity = value)
	_add_slider(page, "Stick", "keeper", Settings.pad_look_speed, 0.25, 2.5, func(value: float) -> void:
		Settings.pad_look_speed = value)
	_add_toggle(page, "Invert look up/down", Settings.invert_y, func(on: bool) -> void:
		Settings.invert_y = on)
	_add_toggle(page, "Camera motion (head bob, shake)", Settings.camera_motion, func(on: bool) -> void:
		Settings.camera_motion = on)


# --- Building blocks --------------------------------------------------------------------------------------

func _add_slider(page: Control, title: String, icon_name: String, value: float, low: float, high: float,
		set_value: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var icon := TextureRect.new()
	icon.texture = load(ICONS % icon_name)
	icon.custom_minimum_size = Vector2(22, 22)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.modulate = Color(1.0, 0.8, 0.42)
	row.add_child(icon)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(70, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.01 if high <= 1.0 else 0.05
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(140, 24)
	row.add_child(slider)
	var number := Label.new()
	number.theme_type_variation = &"Caption"
	number.custom_minimum_size = Vector2(46, 0)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	var show_number := func(v: float) -> void:
		number.text = ("%d%%" % roundi(v * 100.0)) if high <= 1.0 else ("%.1fx" % v)
	show_number.call(value)
	slider.value_changed.connect(func(v: float) -> void:
		set_value.call(v)
		show_number.call(v)
		Settings.apply())
	slider.drag_ended.connect(func(_changed: bool) -> void:
		Settings.save()
		Sfx.play_ui("click", -10.0))
	page.add_child(row)
	return row


func _add_choice(page: Control, title: String, names: Array, selected: int, set_value: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(102, 0)
	row.add_child(label)
	var options := OptionButton.new()
	for option_name: String in names:
		options.add_item(option_name)
	options.selected = selected
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.item_selected.connect(func(index: int) -> void:
		set_value.call(index)
		Settings.apply()
		Settings.save()
		Sfx.play_ui("click", -10.0))
	row.add_child(options)
	page.add_child(row)


func _add_toggle(page: Control, title: String, on: bool, set_value: Callable) -> void:
	var toggle := CheckButton.new()
	toggle.text = title
	toggle.button_pressed = on
	toggle.toggled.connect(func(pressed: bool) -> void:
		set_value.call(pressed)
		Settings.apply()
		Settings.save())
	page.add_child(toggle)


# --- Microphone test --------------------------------------------------------------------------------------

func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		Voice.monitoring = false


func _process(_delta: float) -> void:
	# The meter listens to the microphone only while the Sound tab is open.
	var listening := is_visible_in_tree() and _tabs.current_tab == 0 and Settings.voice_mode != Settings.VoiceMode.OFF
	if Voice.monitoring != listening:
		Voice.monitoring = listening
	_mic_meter.value = Voice.level if listening else 0.0
	_mic_meter.modulate = Color(0.55, 1.0, 0.6) if Voice.transmitting else Color.WHITE
