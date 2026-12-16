class_name Hud
extends CanvasLayer
## On-screen info: timer, truck value, crew list, chat, hints and the pause menu.
## Purely local: nothing here is sent over the network.

const CHAT_LINES := 8
const CHAT_FADE_SECONDS := 15.0

var _typing := false
var _paused := false
var _banner_tween: Tween

@onready var day_label: Label = %DayLabel
@onready var timer_label: Label = %TimerLabel
@onready var truck_label: Label = %TruckLabel
@onready var phase_label: Label = %PhaseLabel
@onready var hint_label: Label = %HintLabel
@onready var banner: Control = %Banner
@onready var banner_title: Label = %BannerTitle
@onready var banner_subtitle: Label = %BannerSubtitle
@onready var crew_list: VBoxContainer = %CrewList
@onready var chat_log: VBoxContainer = %ChatLog
@onready var chat_input: LineEdit = %ChatInput
@onready var pause_menu: Control = %PauseMenu


func _ready() -> void:
	add_to_group("hud")
	chat_input.hide()
	pause_menu.hide()
	banner.modulate.a = 0.0
	chat_input.text_submitted.connect(_on_chat_submitted)
	%ResumeButton.pressed.connect(_set_paused.bind(false))
	%LeaveButton.pressed.connect(func() -> void: Network.leave_game())
	Network.chat_received.connect(add_chat)
	Network.player_list_changed.connect(_refresh_crew)
	_refresh_crew()


## True while the chat box or pause menu is open (so the goblin stands still).
func blocks_input() -> bool:
	return _typing or _paused


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _typing:
			_close_chat()
		else:
			_set_paused(not _paused)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("chat") and not _paused and not _typing:
		_open_chat()
		get_viewport().set_input_as_handled()


# --- Round info ---------------------------------------------------------------------

func update_state(phase: int, day: int, quota: int, time_left: float, loaded: int, is_host: bool) -> void:
	day_label.text = "DAY %d" % day
	truck_label.text = "Truck: $%d / $%d" % [loaded, quota]
	truck_label.modulate = Color(0.5, 1.0, 0.5) if loaded >= quota and quota > 0 else Color.WHITE
	match phase:
		Game.Phase.LOBBY:
			timer_label.text = "--:--"
			timer_label.modulate = Color.WHITE
			phase_label.text = "Press [R] to clock in and start the shift" if is_host \
				else "Waiting for the host to start the shift..."
		Game.Phase.SHIFT:
			var seconds := ceili(time_left)
			timer_label.text = "%d:%02d" % [floori(seconds / 60.0), seconds % 60]
			timer_label.modulate = Color(1.0, 0.4, 0.3) if time_left < 30.0 else Color.WHITE
			phase_label.text = ""
		Game.Phase.RESULTS:
			timer_label.text = "0:00"
			phase_label.text = "Press [R] to start the next shift" if is_host \
				else "Waiting for the host to start the next shift..."


func show_banner(title: String, subtitle: String) -> void:
	banner_title.text = title
	banner_subtitle.text = subtitle
	if _banner_tween:
		_banner_tween.kill()
	banner.modulate.a = 1.0
	_banner_tween = create_tween()
	_banner_tween.tween_interval(5.0)
	_banner_tween.tween_property(banner, "modulate:a", 0.0, 1.0)


func set_hint(text: String) -> void:
	hint_label.text = text


# --- Crew list ------------------------------------------------------------------------

func _refresh_crew() -> void:
	for child in crew_list.get_children():
		child.queue_free()
	for id: int in Network.players:
		var info: Dictionary = Network.players[id]
		var label := Label.new()
		label.text = ("★ " if id == 1 else "• ") + info["name"]
		label.modulate = info["color"].lightened(0.25)
		crew_list.add_child(label)


# --- Chat ---------------------------------------------------------------------------------

func add_chat(sender_name: String, color: Color, text: String) -> void:
	var line := RichTextLabel.new()
	line.bbcode_enabled = true
	line.fit_content = true
	line.scroll_active = false
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("outline_size", 6)
	line.add_theme_color_override("font_outline_color", Color.BLACK)
	if sender_name.is_empty():
		line.append_text("[color=#%s]%s[/color]" % [color.to_html(false), _escape(text)])
	else:
		line.append_text("[color=#%s]%s:[/color] %s" % [color.lightened(0.25).to_html(false), _escape(sender_name), _escape(text)])
	chat_log.add_child(line)
	while chat_log.get_child_count() > CHAT_LINES:
		chat_log.get_child(0).free()
	var tween := line.create_tween()
	tween.tween_interval(CHAT_FADE_SECONDS)
	tween.tween_property(line, "modulate:a", 0.0, 1.5)
	tween.tween_callback(line.queue_free)
	Sfx.play_ui("pop", -12.0)


func _escape(text: String) -> String:
	return text.replace("[", "[lb]")


func _open_chat() -> void:
	_typing = true
	chat_input.show()
	chat_input.grab_focus()


func _close_chat() -> void:
	_typing = false
	chat_input.clear()
	chat_input.release_focus()
	chat_input.hide()


func _on_chat_submitted(text: String) -> void:
	Network.send_chat(text)
	_close_chat()


# --- Pause menu -----------------------------------------------------------------------------

func _set_paused(paused: bool) -> void:
	# The game keeps running for everyone else: this only frees your mouse.
	_paused = paused
	pause_menu.visible = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
