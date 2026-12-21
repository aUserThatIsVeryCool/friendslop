extends Node
## The main scene: title menu + an empty "Level" slot.
##
## Play Solo, Host a Game and Join a Game. When you play solo or host, the level (game.tscn) is
## put into the slot; the LevelSpawner then copies it to everyone who joins.
## With a season saved (season_save.gd), Play Solo and Host first ask: continue it, or start a new one?
## The join window lists games on the local network (discovery.gd) and servers you joined
## before, and takes any address ("192.168.1.20", "203.0.113.5:7800").
## Layout: scenes/main.tscn (made by tools/make_ui.py).
##
## Command line shortcuts (handy for testing with several windows):
##   --host  --solo         host (or play solo) right away (a new season; add --continue for the saved one)
##   --join=127.0.0.1       join right away (also "--join=127.0.0.1:7800")
##   --name=Bob  --port=7777  --no-upnp  --no-lan

const GAME_SCENE := "res://scenes/game.tscn"
## Raincoat colors to pick with one click (any other color works too).
const SWATCHES := [Color("#ffc23d"), Color("#ff6f3c"), Color("#e8364f"), Color("#d35fd8"),
	Color("#5b7cff"), Color("#2fb8e0"), Color("#36c47a"), Color("#f2efe6")]
const ERROR_COLOR := Color(1.0, 0.45, 0.4)
const INFO_COLOR := Color(0.85, 0.9, 1.0)

@onready var level_root: Node = $Level
@onready var menu: CanvasLayer = $Menu
@onready var name_edit: LineEdit = %NameEdit
@onready var color_button: ColorPickerButton = %ColorButton
@onready var solo_button: Button = %SoloButton
@onready var host_button: Button = %HostButton
@onready var join_button: Button = %JoinButton
@onready var advanced_button: Button = %AdvancedButton
@onready var port_edit: SpinBox = %PortEdit
@onready var upnp_check: CheckButton = %UpnpCheck
@onready var lan_check: CheckButton = %LanCheck
@onready var status_label: Label = %StatusLabel
@onready var keeper_viewport: SubViewport = %KeeperViewport
@onready var keeper_preview: Node3D = %KeeperPreview
@onready var join_window: Control = %JoinWindow
@onready var address_edit: LineEdit = %AddressEdit
@onready var join_address_button: Button = %JoinAddressButton
@onready var lan_list: VBoxContainer = %LanList
@onready var lan_searching: Label = %LanSearching
@onready var recent_list: VBoxContainer = %RecentList
@onready var join_status: Label = %JoinStatus
@onready var cancel_button: Button = %CancelButton
@onready var backdrop: Node3D = $Backdrop
var _from_command_line := false  # (settings given as flags are for this run only)
@onready var windows: Array[Control] = [%SettingsWindow, %CreditsWindow, %HelpWindow, %JoinWindow, %AdvancedWindow,
	%SeasonWindow]
var _play_solo := false  # which button opened the season window


func _ready() -> void:
	name_edit.text = Network.player_name
	color_button.color = Network.player_color
	address_edit.text = Network.last_address
	port_edit.value = Network.port
	upnp_check.button_pressed = Network.use_upnp
	lan_check.button_pressed = Network.show_on_lan
	%Preview.texture = keeper_viewport.get_texture()
	%Version.text = "Version %s  ·  made with Godot %d.%d" % [Network.version, Engine.get_version_info()["major"],
		Engine.get_version_info()["minor"]]
	solo_button.pressed.connect(_on_play_pressed.bind(true))
	host_button.pressed.connect(_on_play_pressed.bind(false))
	%ContinueButton.pressed.connect(func() -> void:
		_close_window(%SeasonWindow)
		_on_host_pressed(_play_solo, SeasonSave.read()))
	%NewSeasonButton.pressed.connect(func() -> void:
		_close_window(%SeasonWindow)
		_on_host_pressed(_play_solo))
	join_button.pressed.connect(_open_join_window)
	join_address_button.pressed.connect(func() -> void: _join(address_edit.text))
	address_edit.text_submitted.connect(_join)
	cancel_button.pressed.connect(Network.cancel_join)
	advanced_button.pressed.connect(_open_window.bind(%AdvancedWindow))
	color_button.color_changed.connect(func(color: Color) -> void: keeper_preview.set_color(color))
	%QuitButton.pressed.connect(Sfx.quit_game)
	%SettingsButton.pressed.connect(_open_window.bind(%SettingsWindow))
	%CreditsButton.pressed.connect(_open_window.bind(%CreditsWindow))
	%HelpButton.pressed.connect(_open_window.bind(%HelpWindow))
	for window in windows:
		(window.get_node("Center/Panel/VBox/CloseButton") as Button).pressed.connect(_close_window.bind(window))
	%CreditsText.text = Credits.TEXT + "\n\n[color=#ffcc6b][b]LICENSE: GODOT ENGINE[/b][/color]\n[color=#a8b5cc]%s[/color]" \
		% Engine.get_license_text().replace("[", "[lb]")
	Network.join_progress.connect(func(text: String) -> void: _set_join_status(text))
	Network.joined_game.connect(_on_joined)
	Network.join_failed.connect(_on_join_failed)
	Network.disconnected.connect(_on_disconnected)
	Network.discovery.games_changed.connect(_refresh_lan_list)
	level_root.child_entered_tree.connect(_on_level_started)
	_build_swatches()
	_refresh_saved()
	_set_busy(false)
	_set_status("")
	_set_join_status("")
	Music.play("menu", 0.7)
	Controls.device_changed.connect(_focus_for_controller)
	_handle_command_line()


func _unhandled_input(event: InputEvent) -> void:
	if menu.visible and event.is_action_pressed("pause"):
		for window in windows:
			_close_window(window)


func _open_window(window: Control) -> void:
	window.show()
	(window.get_node("Center/Panel/VBox/CloseButton") as Button).grab_focus()


func _close_window(window: Control) -> void:
	if not window.visible:
		return
	if window == join_window:
		if Network.is_joining():
			Network.cancel_join()
		Network.discovery.stop_searching()
	window.hide()
	_focus_for_controller()


## With a controller there is no mouse pointer: put the focus on a button so it can be pressed.
func _focus_for_controller() -> void:
	if Controls.using_joypad and menu.visible and get_viewport().gui_get_focus_owner() == null:
		host_button.grab_focus()


func _on_level_started(_node: Node) -> void:
	menu.hide()
	for window in windows:
		window.hide()
	Network.discovery.stop_searching()
	backdrop.set_active(false)
	keeper_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED  # (nobody sees it in the game)


func _build_swatches() -> void:
	var swatches: GridContainer = %Swatches
	for color: Color in SWATCHES:
		var swatch := Button.new()
		swatch.theme_type_variation = &"Swatch"
		swatch.custom_minimum_size = Vector2(36, 26)
		swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swatch.tooltip_text = "Raincoat color"
		for state in ["normal", "hover", "pressed"]:
			var style := (swatch.get_theme_stylebox(state) as StyleBoxFlat).duplicate() as StyleBoxFlat
			style.bg_color = color
			swatch.add_theme_stylebox_override(state, style)
		swatch.pressed.connect(func() -> void:
			color_button.color = color
			keeper_preview.set_color(color))
		swatches.add_child(swatch)


# --- Solo and hosting ------------------------------------------------------------------------------

## Play Solo / Host a Game: with a saved season, ask first (continue it or start a new one).
func _on_play_pressed(solo: bool) -> void:
	var saved := SeasonSave.read()
	if saved.is_empty():
		_on_host_pressed(solo)
		return
	_play_solo = solo
	%SeasonInfo.text = SeasonSave.long_text(saved)
	%ContinueButton.text = "Continue: %s" % SeasonSave.night_name(saved["night"])
	_open_window(%SeasonWindow)
	%ContinueButton.grab_focus()


## The saved season under the three big buttons (if there is one).
func _refresh_saved() -> void:
	var saved := SeasonSave.read()
	%SavedRow.visible = not saved.is_empty()
	if not saved.is_empty():
		%SavedLabel.text = "Saved season: " + SeasonSave.short_text(saved)


## Starts a solo or hosted game: a new season, or the given saved one (SeasonSave.read()).
func _on_host_pressed(solo: bool, season := {}) -> void:
	_apply_menu_settings()
	Network.season_to_continue = season
	var err := Network.host_game(solo)
	if err != OK:
		if solo:
			_set_status("Couldn't start a solo game (error %d)." % err, true)
		else:
			_set_status("Couldn't host on port %d: another program (maybe another Lighthouse Night) is using it. Pick another port under Advanced." \
				% Network.port, true)
		return
	level_root.add_child(load(GAME_SCENE).instantiate())


# --- Joining -------------------------------------------------------------------------------------

func _open_join_window() -> void:
	_apply_menu_settings()
	_set_join_status("")
	_set_busy(false)
	_refresh_recent_list()
	_refresh_lan_list()
	Network.discovery.start_searching()
	join_window.show()
	address_edit.grab_focus()
	address_edit.caret_column = address_edit.text.length()


func _join(text: String) -> void:
	if Network.is_joining():
		return
	_apply_menu_settings()
	var problem := Network.join_game(text)
	if not problem.is_empty():
		_set_join_status(problem, true)
		Sfx.play_ui("error", -8.0)
		return
	address_edit.text = text.strip_edges()
	_set_busy(true)


## "192.168.1.20:7777" (always with the port, so the Advanced port doesn't change where it goes).
func _address_text(address: String, address_port: int) -> String:
	return ("[%s]:%d" if address.contains(":") else "%s:%d") % [address, address_port]


func _refresh_lan_list() -> void:
	for child in lan_list.get_children():
		child.queue_free()
	var games: Dictionary = Network.discovery.games
	lan_searching.text = "looking..." if games.is_empty() else "%d found" % games.size()
	if games.is_empty():
		lan_list.add_child(_note("No games found yet. Is the host on the same Wi-Fi, with the game open?"))
		return
	for id: String in games:
		var game: Dictionary = games[id]
		var button := _list_button("wifi", "%s's game    %d/%d keepers  ·  %s" % [game["name"], game["players"], game["max"], game["state"]])
		var address := _address_text(game["address"], game["port"])
		if game["version"] != Network.version:
			button.disabled = true
			button.text += "  ·  version %s (you have %s)" % [game["version"], Network.version]
		elif int(game["players"]) >= int(game["max"]):
			button.disabled = true
			button.text += "  ·  full"
		button.tooltip_text = address
		button.pressed.connect(_join.bind(address))
		lan_list.add_child(button)


func _refresh_recent_list() -> void:
	for child in recent_list.get_children():
		child.queue_free()
	if Network.recent.is_empty():
		recent_list.add_child(_note("Games you join show up here, so you can join them again with one click."))
		return
	for entry: Dictionary in Network.recent:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var shown := Network.format_address(entry["address"], entry["port"])
		var title := ("%s's game    %s" % [entry["name"], shown]) if not str(entry["name"]).is_empty() else shown
		var button := _list_button("recent", title)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_join.bind(_address_text(entry["address"], entry["port"])))
		row.add_child(button)
		var forget := Button.new()
		forget.theme_type_variation = &"FlatButton"
		forget.text = "×"
		forget.tooltip_text = "Forget this game"
		forget.pressed.connect(func() -> void:
			Network.forget_server(entry["address"], entry["port"])
			_refresh_recent_list())
		row.add_child(forget)
		recent_list.add_child(row)


func _list_button(svg: String, text: String) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"ListButton"
	button.text = text
	button.icon = load("res://ui/icons/%s.svg" % svg)
	button.expand_icon = false
	button.add_theme_constant_override("icon_max_width", 18)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.clip_text = true
	button.custom_minimum_size = Vector2(0, 40)
	return button


func _note(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"Caption"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(560, 0)
	label.text = text
	return label


func _on_joined() -> void:
	_set_join_status("Connected! Loading the island ...")


func _on_join_failed(reason: String) -> void:
	_set_busy(false)
	_set_join_status(reason, reason != "Cancelled.")
	if reason != "Cancelled.":
		Sfx.play_ui("error", -8.0)
	_refresh_recent_list()


func _on_disconnected(reason: String) -> void:
	for child in level_root.get_children():
		child.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show()
	backdrop.set_active(true)
	keeper_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	Music.play("menu", 0.7)
	_refresh_saved()
	_set_busy(false)
	_set_status(reason, reason != "You left the game.")
	_focus_for_controller()


func _apply_menu_settings() -> void:
	Network.player_name = Network.sanitize_name(name_edit.text)
	name_edit.text = Network.player_name
	Network.player_color = color_button.color
	Network.last_address = address_edit.text.strip_edges()
	Network.port = int(port_edit.value)
	Network.use_upnp = upnp_check.button_pressed
	Network.show_on_lan = lan_check.button_pressed
	if not _from_command_line:
		Network.save_settings()


func _set_busy(busy: bool) -> void:
	for button: Button in [solo_button, host_button, join_button, join_address_button]:
		button.disabled = busy
	for button: Button in lan_list.find_children("*", "Button", true, false):
		button.disabled = busy or button.disabled
	cancel_button.visible = busy
	if not busy:
		_refresh_lan_list()


func _set_status(text: String, is_error := false) -> void:
	status_label.text = text
	status_label.visible = not text.is_empty()
	status_label.modulate = ERROR_COLOR if is_error else INFO_COLOR


func _set_join_status(text: String, is_error := false) -> void:
	join_status.text = text
	join_status.visible = not text.is_empty()
	join_status.modulate = ERROR_COLOR if is_error else INFO_COLOR


func _handle_command_line() -> void:
	var action := ""
	var address := ""
	var season := {}
	for arg in OS.get_cmdline_user_args():
		# Test launches with flags don't overwrite the saved settings.
		_from_command_line = _from_command_line or arg.begins_with("--name=") or arg.begins_with("--port=") \
				or arg == "--no-upnp" or arg == "--no-lan"
		if arg.begins_with("--name="):
			name_edit.text = arg.get_slice("=", 1)
		elif arg.begins_with("--port="):
			port_edit.value = arg.get_slice("=", 1).to_int()
		elif arg == "--no-upnp":
			upnp_check.button_pressed = false
		elif arg == "--no-lan":
			lan_check.button_pressed = false
		elif arg == "--host" or arg == "--solo":
			action = arg.substr(2)
		elif arg == "--continue":
			season = SeasonSave.read()
		elif arg.begins_with("--join"):
			action = "join"
			address = arg.get_slice("=", 1) if arg.contains("=") else Network.last_address
	match action:
		"host":
			_on_host_pressed.call_deferred(false, season)
		"solo":
			_on_host_pressed.call_deferred(true, season)
		"join":
			address_edit.text = address
			_join.call_deferred(address)
