extends Node
## The main scene: title menu + an empty "Level" slot.
##
## When you host, the level (game.tscn) is put into the slot. The LevelSpawner
## then automatically copies it to everyone who joins.
##
## Command line shortcuts (handy for testing with several windows):
##   --host                 host right away
##   --join=127.0.0.1       join right away
##   --name=Bob  --port=7777

const GAME_SCENE := "res://scenes/game.tscn"

@onready var level_root: Node = $Level
@onready var menu: CanvasLayer = $Menu
@onready var name_edit: LineEdit = %NameEdit
@onready var color_button: ColorPickerButton = %ColorButton
@onready var address_edit: LineEdit = %AddressEdit
@onready var port_edit: SpinBox = %PortEdit
@onready var host_button: Button = %HostButton
@onready var join_button: Button = %JoinButton
@onready var cancel_button: Button = %CancelButton
@onready var status_label: Label = %StatusLabel


func _ready() -> void:
	name_edit.text = Network.player_name
	color_button.color = Network.player_color
	address_edit.text = Network.last_address
	port_edit.value = Network.port
	host_button.pressed.connect(_on_host_pressed)
	join_button.pressed.connect(_on_join_pressed)
	cancel_button.pressed.connect(func() -> void: Network.leave_game("Cancelled."))
	%QuitButton.pressed.connect(get_tree().quit)
	address_edit.text_submitted.connect(func(_t: String) -> void: _on_join_pressed())
	Network.joined_game.connect(_on_joined)
	Network.join_failed.connect(_on_join_failed)
	Network.disconnected.connect(_on_disconnected)
	level_root.child_entered_tree.connect(func(_node: Node) -> void: menu.hide())
	_set_busy(false)
	_handle_command_line()


func _on_host_pressed() -> void:
	_apply_menu_settings()
	var err := Network.host_game()
	if err != OK:
		_set_status("Could not host on port %d. Is another game already using it?" % Network.port, true)
		return
	level_root.add_child(load(GAME_SCENE).instantiate())


func _on_join_pressed() -> void:
	_apply_menu_settings()
	var address := address_edit.text.strip_edges()
	if address.is_empty():
		_set_status("Type the host's IP address first.", true)
		return
	if Network.join_game(address) != OK:
		_set_status("Could not start connecting to %s." % address, true)
		return
	_set_busy(true)
	_set_status("Connecting to %s:%d ..." % [address, Network.port])


func _on_joined() -> void:
	_set_status("Connected! Loading the level ...")


func _on_join_failed(reason: String) -> void:
	_set_busy(false)
	_set_status(reason, true)


func _on_disconnected(reason: String) -> void:
	for child in level_root.get_children():
		child.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show()
	_set_busy(false)
	_set_status(reason)


func _apply_menu_settings() -> void:
	Network.player_name = Network.sanitize_name(name_edit.text)
	name_edit.text = Network.player_name
	Network.player_color = color_button.color
	Network.last_address = address_edit.text.strip_edges()
	Network.port = int(port_edit.value)
	Network.save_settings()


func _set_busy(busy: bool) -> void:
	host_button.disabled = busy
	join_button.disabled = busy
	cancel_button.visible = busy


func _set_status(text: String, is_error := false) -> void:
	status_label.text = text
	status_label.modulate = Color(1.0, 0.45, 0.4) if is_error else Color(0.85, 0.9, 1.0)


func _handle_command_line() -> void:
	var action := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--name="):
			name_edit.text = arg.get_slice("=", 1)
		elif arg.begins_with("--port="):
			port_edit.value = arg.get_slice("=", 1).to_int()
		elif arg == "--host":
			action = "host"
		elif arg.begins_with("--join"):
			action = "join"
			if arg.contains("="):
				address_edit.text = arg.get_slice("=", 1)
	if action == "host":
		_on_host_pressed.call_deferred()
	elif action == "join":
		_on_join_pressed.call_deferred()
