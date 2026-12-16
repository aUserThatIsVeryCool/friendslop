class_name ControlsPanel
extends VBoxContainer
## The key bindings list in the settings: every action with its keyboard/mouse key and its
## controller button. Click one, then press the new key (Esc cancels). If another action
## used that key, the two swap. Saved by controls.gd.

var _waiting_action := ""
var _waiting_pad := false
var _waiting_button: Button
var _buttons: Array[Button] = []
var _list: GridContainer


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.theme_type_variation = &"HeaderSmall"
	title.text = "KEYS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var reset := Button.new()
	reset.theme_type_variation = &"FlatButton"
	reset.text = "Reset to defaults"
	reset.pressed.connect(func() -> void:
		_cancel()
		Controls.reset_to_defaults()
		Sfx.play_ui("click", -10.0))
	header.add_child(reset)
	add_child(header)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 190)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = GridContainer.new()
	_list.columns = 3
	_list.add_theme_constant_override("h_separation", 8)
	_list.add_theme_constant_override("v_separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	for column: String in ["Action", "Keyboard", "Controller"]:
		var head := Label.new()
		head.theme_type_variation = &"Caption"
		head.text = column
		_list.add_child(head)
	for entry: Array in Controls.ACTIONS:
		var action: String = entry[0]
		var label := Label.new()
		label.text = entry[1]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		label.add_theme_font_size_override("font_size", 15)
		_list.add_child(label)
		for pad in [false, true]:
			var button := Button.new()
			button.custom_minimum_size = Vector2(96, 0)
			button.add_theme_font_size_override("font_size", 14)
			button.set_meta("action", action)
			button.set_meta("pad", pad)
			button.pressed.connect(_start_waiting.bind(button))
			_list.add_child(button)
			_buttons.append(button)
	Controls.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	for button in _buttons:
		if button == _waiting_button:
			continue
		button.text = Controls.key_name(button.get_meta("action"), button.get_meta("pad"))


func _start_waiting(button: Button) -> void:
	_cancel()
	_waiting_button = button
	_waiting_action = button.get_meta("action")
	_waiting_pad = button.get_meta("pad")
	button.text = "press a button..." if _waiting_pad else "press a key..."


func _cancel() -> void:
	_waiting_action = ""
	_waiting_button = null
	_refresh()


func _input(event: InputEvent) -> void:
	if _waiting_action.is_empty():
		return
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		_cancel()
		get_viewport().set_input_as_handled()
		return
	if _waiting_pad and event is InputEventMouseButton and event.pressed:
		_cancel()  # clicking somewhere else cancels
		return
	if not Controls.fits(event, _waiting_pad):
		# (Swallow other presses so they don't click around the menu meanwhile.)
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	var action := _waiting_action
	_waiting_action = ""
	_waiting_button = null
	Controls.rebind(action, event, _waiting_pad)
	Sfx.play_ui("click", -10.0)


func _exit_tree() -> void:
	_waiting_action = ""
