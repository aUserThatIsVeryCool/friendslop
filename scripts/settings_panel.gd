extends VBoxContainer
## The settings controls, used in the main menu and in the pause menu.
## Builds its own rows: music volume, sound volume, mouse sensitivity and fullscreen.

const ICONS := "res://ui/icons/%s.svg"


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_add_slider("Music", "music", Settings.music_volume, 0.0, 1.0, func(value: float) -> void:
		Settings.music_volume = value)
	_add_slider("Sounds", "speaker", Settings.sfx_volume, 0.0, 1.0, func(value: float) -> void:
		Settings.sfx_volume = value)
	_add_slider("Mouse", "mouse", Settings.mouse_sensitivity, 0.25, 2.5, func(value: float) -> void:
		Settings.mouse_sensitivity = value)
	var fullscreen := CheckButton.new()
	fullscreen.text = "Fullscreen"
	fullscreen.button_pressed = Settings.fullscreen
	fullscreen.toggled.connect(func(on: bool) -> void:
		Settings.fullscreen = on
		Settings.apply()
		Settings.save())
	add_child(fullscreen)


func _add_slider(title: String, icon_name: String, value: float, low: float, high: float, set_value: Callable) -> void:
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
	slider.step = 0.01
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
	add_child(row)
