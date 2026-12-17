extends Node
## Autoload "Controls": key bindings for keyboard, mouse and controller.
##
## - Adds controller (gamepad) buttons to every action, plus right-stick looking.
## - Lets players rebind keys and buttons (saved in user://options.cfg).
## - Turns tokens like "{interact}" in hint texts into the key the player actually uses:
##   "[E]" on keyboard or "[X]" on a controller, whichever they touched last.

## A binding was changed (the controls lists and hints update themselves).
signal changed
## The player switched between keyboard/mouse and a controller.
signal device_changed

const PATH := "user://options.cfg"

## The actions players can rebind, in the order the settings list shows them.
const ACTIONS := [
	["move_forward", "Move forward"], ["move_back", "Move back"], ["move_left", "Move left"],
	["move_right", "Move right"], ["jump", "Jump / get out of the boat"], ["sprint", "Sprint"],
	["grab", "Grab (hold)"], ["throw", "Throw"], ["interact", "Use, repair, get in the boat"],
	["shove", "Whack / shove"], ["yell", "Yell"], ["push_to_talk", "Push to talk"],
	["toggle_view", "First / third person"], ["status", "Show crew, money and lamp (hold)"],
	["rotate_left", "Turn held item left"],
	["rotate_right", "Turn held item right"], ["chat", "Chat"], ["start_shift", "Sign the logbook: ready / start the night"],
	["buy_1", "Buy item 1"], ["buy_2", "Buy item 2"], ["buy_3", "Buy item 3"],
]

## Controller defaults (Xbox layout names). ["button", index] or ["axis", axis, direction].
const PAD_DEFAULTS := {
	"move_forward": ["axis", JOY_AXIS_LEFT_Y, -1], "move_back": ["axis", JOY_AXIS_LEFT_Y, 1],
	"move_left": ["axis", JOY_AXIS_LEFT_X, -1], "move_right": ["axis", JOY_AXIS_LEFT_X, 1],
	"look_left": ["axis", JOY_AXIS_RIGHT_X, -1], "look_right": ["axis", JOY_AXIS_RIGHT_X, 1],
	"look_up": ["axis", JOY_AXIS_RIGHT_Y, -1], "look_down": ["axis", JOY_AXIS_RIGHT_Y, 1],
	"jump": ["button", JOY_BUTTON_A], "sprint": ["button", JOY_BUTTON_LEFT_STICK],
	"grab": ["axis", JOY_AXIS_TRIGGER_RIGHT, 1], "throw": ["axis", JOY_AXIS_TRIGGER_LEFT, 1],
	"interact": ["button", JOY_BUTTON_X], "shove": ["button", JOY_BUTTON_B], "yell": ["button", JOY_BUTTON_Y],
	"push_to_talk": ["button", JOY_BUTTON_LEFT_SHOULDER], "toggle_view": ["button", JOY_BUTTON_RIGHT_STICK],
	"rotate_left": ["button", JOY_BUTTON_DPAD_DOWN], "rotate_right": ["button", JOY_BUTTON_RIGHT_SHOULDER],
	"start_shift": ["button", JOY_BUTTON_BACK], "pause": ["button", JOY_BUTTON_START],
	"buy_1": ["button", JOY_BUTTON_DPAD_LEFT], "buy_2": ["button", JOY_BUTTON_DPAD_UP],
	"buy_3": ["button", JOY_BUTTON_DPAD_RIGHT], "status": ["button", JOY_BUTTON_DPAD_UP],
}
const PAD_BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "D-pad Up",
	JOY_BUTTON_DPAD_DOWN: "D-pad Down", JOY_BUTTON_DPAD_LEFT: "D-pad Left", JOY_BUTTON_DPAD_RIGHT: "D-pad Right",
}
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB",
	MOUSE_BUTTON_WHEEL_UP: "Wheel Up", MOUSE_BUTTON_WHEEL_DOWN: "Wheel Down",
	MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5",
}
const KEY_SHORT_NAMES := {"Escape": "Esc", "Shift": "Shift", "Space": "Space", "Enter": "Enter"}

## True when the last thing the player touched was a controller.
var using_joypad := false

var _default_key: Dictionary = {}  # action -> InputEvent (or null)
var _default_pad: Dictionary = {}
var _token := RegEx.create_from_string("\\{(\\w+)\\}")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_add_action("push_to_talk", 0.5)
	var ptt := InputEventKey.new()
	ptt.physical_keycode = KEY_B
	if InputMap.action_get_events("push_to_talk").is_empty():
		InputMap.action_add_event("push_to_talk", ptt)
	_add_action("status", 0.5)
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	if InputMap.action_get_events("status").is_empty():
		InputMap.action_add_event("status", tab)
	for action: String in PAD_DEFAULTS:
		_add_action(action, 0.25 if action.begins_with("look_") else 0.5)
		if _pad_event(action) == null:
			InputMap.action_add_event(action, _make_pad_event(PAD_DEFAULTS[action]))
	for entry: Array in ACTIONS:
		var action: String = entry[0]
		_default_key[action] = _key_event(action)
		_default_pad[action] = _pad_event(action)
	_load()


func _add_action(action: String, deadzone: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)


# --- Which device is in use -------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	var pad := using_joypad
	if event is InputEventJoypadButton and event.pressed:
		pad = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		pad = true
	elif (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
		pad = false
	elif event is InputEventMouseMotion and event.relative.length() > 6.0:
		pad = false
	if pad != using_joypad:
		using_joypad = pad
		device_changed.emit()


# --- Names for hints ---------------------------------------------------------------------------

## "[E]" (or "[X]" on a controller): the key for an action as a key cap for the HUD.
func tag(action: String) -> String:
	return "[%s]" % key_name(action)


## The name of the key or button for an action, for the device in use.
func key_name(action: String, pad := using_joypad) -> String:
	match action:
		"move":
			return "L Stick" if pad else "%s %s %s %s" % [
				key_name("move_forward", false), key_name("move_left", false),
				key_name("move_back", false), key_name("move_right", false)]
		"look":
			return "R Stick" if pad else "Mouse"
		"pause":
			return "Start" if pad else "Esc"
	if not InputMap.has_action(action):
		return "?"
	var event := _pad_event(action) if pad else _key_event(action)
	return event_name(event)


## Replaces tokens like "{interact}" with key caps ("[E]"). With brackets = false: just the names.
func expand(text: String, brackets := true) -> String:
	if not "{" in text:
		return text
	var out := ""
	var last := 0
	for found in _token.search_all(text):
		out += text.substr(last, found.get_start() - last)
		var key := key_name(found.get_string(1))
		out += ("[%s]" % key) if brackets else key
		last = found.get_end()
	return out + text.substr(last)


func event_name(event: InputEvent) -> String:
	if event == null:
		return "-"
	if event is InputEventKey:
		var code: Key = event.physical_keycode
		if DisplayServer.get_name() != "headless":
			code = DisplayServer.keyboard_get_keycode_from_physical(code)
		var text := OS.get_keycode_string(code)
		return KEY_SHORT_NAMES.get(text, text)
	if event is InputEventMouseButton:
		return MOUSE_NAMES.get(event.button_index, "Mouse %d" % event.button_index)
	if event is InputEventJoypadButton:
		return PAD_BUTTON_NAMES.get(event.button_index, "Button %d" % event.button_index)
	if event is InputEventJoypadMotion:
		match event.axis:
			JOY_AXIS_TRIGGER_LEFT:
				return "LT"
			JOY_AXIS_TRIGGER_RIGHT:
				return "RT"
			JOY_AXIS_LEFT_X:
				return "L Stick Left" if event.axis_value < 0 else "L Stick Right"
			JOY_AXIS_LEFT_Y:
				return "L Stick Up" if event.axis_value < 0 else "L Stick Down"
			JOY_AXIS_RIGHT_X:
				return "R Stick Left" if event.axis_value < 0 else "R Stick Right"
			JOY_AXIS_RIGHT_Y:
				return "R Stick Up" if event.axis_value < 0 else "R Stick Down"
		return "Axis %d" % event.axis
	return "?"


# --- Rebinding ---------------------------------------------------------------------------------

## Can this event be used as a binding? (Keyboard/mouse for the keyboard column, controller for the other.)
func fits(event: InputEvent, pad: bool) -> bool:
	if pad:
		return (event is InputEventJoypadButton and event.pressed) \
			or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.6)
	if event is InputEventKey:
		return event.pressed and not event.echo and event.physical_keycode != KEY_ESCAPE
	return event is InputEventMouseButton and event.pressed


## Binds an action to a new key (or button). Another action that used it gets our old one (a swap).
func rebind(action: String, event: InputEvent, pad: bool) -> void:
	var clean := _clean(event)
	var old := _pad_event(action) if pad else _key_event(action)
	for entry: Array in ACTIONS:
		var other: String = entry[0]
		var theirs := _pad_event(other) if pad else _key_event(other)
		if other != action and theirs != null and _same(theirs, clean):
			_replace(other, old, pad)
	_replace(action, clean, pad)
	save()
	changed.emit()


func reset_to_defaults() -> void:
	for entry: Array in ACTIONS:
		var action: String = entry[0]
		_replace(action, _default_key[action], false)
		_replace(action, _default_pad[action], true)
	save()
	changed.emit()


func _replace(action: String, event: InputEvent, pad: bool) -> void:
	for existing in InputMap.action_get_events(action):
		if _is_pad(existing) == pad:
			InputMap.action_erase_event(action, existing)
	if event != null:
		InputMap.action_add_event(action, event.duplicate())


func _key_event(action: String) -> InputEvent:
	for event in InputMap.action_get_events(action):
		if not _is_pad(event):
			return event
	return null


func _pad_event(action: String) -> InputEvent:
	for event in InputMap.action_get_events(action):
		if _is_pad(event):
			return event
	return null


static func _is_pad(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


static func _same(a: InputEvent, b: InputEvent) -> bool:
	return to_text(a) == to_text(b)


## A plain copy of an event, as the input map stores it (any device, no pressure, no modifiers).
func _clean(event: InputEvent) -> InputEvent:
	return from_text(to_text(event))


func _make_pad_event(spec: Array) -> InputEvent:
	if spec[0] == "button":
		var button := InputEventJoypadButton.new()
		button.button_index = spec[1]
		button.device = -1
		return button
	var motion := InputEventJoypadMotion.new()
	motion.axis = spec[1]
	motion.axis_value = float(spec[2])
	motion.device = -1
	return motion


# --- Saving ------------------------------------------------------------------------------------

## Events as short text for the options file: "key:69", "mouse:1", "button:2", "axis:5:1".
static func to_text(event: InputEvent) -> String:
	if event is InputEventKey:
		return "key:%d" % event.physical_keycode
	if event is InputEventMouseButton:
		return "mouse:%d" % event.button_index
	if event is InputEventJoypadButton:
		return "button:%d" % event.button_index
	if event is InputEventJoypadMotion:
		return "axis:%d:%d" % [event.axis, 1 if event.axis_value > 0 else -1]
	return ""


static func from_text(text: String) -> InputEvent:
	var parts := text.split(":")
	match parts[0]:
		"key":
			var key := InputEventKey.new()
			key.physical_keycode = int(parts[1]) as Key
			return key
		"mouse":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = int(parts[1]) as MouseButton
			return mouse
		"button":
			var button := InputEventJoypadButton.new()
			button.button_index = int(parts[1]) as JoyButton
			button.device = -1
			return button
		"axis":
			var motion := InputEventJoypadMotion.new()
			motion.axis = int(parts[1]) as JoyAxis
			motion.axis_value = float(parts[2])
			motion.device = -1
			return motion
	return null


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)  # keep the other settings in the file
	for entry: Array in ACTIONS:
		var action: String = entry[0]
		var key := _key_event(action)
		var pad := _pad_event(action)
		cfg.set_value("keys", action, to_text(key) if key != null else "")
		cfg.set_value("pads", action, to_text(pad) if pad != null else "")
	cfg.save(PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for entry: Array in ACTIONS:
		var action: String = entry[0]
		for pad in [false, true]:
			var section := "pads" if pad else "keys"
			if cfg.has_section_key(section, action):
				var text: String = cfg.get_value(section, action, "")
				_replace(action, from_text(text) if not text.is_empty() else null, pad)
