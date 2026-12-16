class_name Hud
extends CanvasLayer
## On-screen info: the clock, lamp oil and glass, money, warnings, the dawn shop,
## crew list, chat, hints and the pause menu.
## Purely local: nothing here is sent over the network.

const CHAT_LINES := 8
const CHAT_FADE_SECONDS := 15.0

var _typing := false
var _paused := false
var _banner_tween: Tween

@onready var night_label: Label = %NightLabel
@onready var clock_label: Label = %ClockLabel
@onready var money_label: Label = %MoneyLabel
@onready var wrecks_label: Label = %WrecksLabel
@onready var fuel_bar: ProgressBar = %FuelBar
@onready var glass_bar: ProgressBar = %GlassBar
@onready var alert_label: Label = %AlertLabel
@onready var shop_panel: Control = %ShopPanel
@onready var shop_title: Label = %ShopTitle
@onready var shop_item_1: Label = %ShopItem1
@onready var shop_item_2: Label = %ShopItem2
@onready var shop_item_3: Label = %ShopItem3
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
	shop_panel.hide()
	banner.modulate.a = 0.0
	chat_input.text_submitted.connect(_on_chat_submitted)
	%ResumeButton.pressed.connect(_set_paused.bind(false))
	%LeaveButton.pressed.connect(func() -> void: Network.leave_game())
	Network.chat_received.connect(add_chat)
	Network.player_list_changed.connect(_refresh_crew)
	_refresh_crew()


## True while the chat box or pause menu is open (so the keeper stands still).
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


# --- Night info -------------------------------------------------------------------------

func update_state(game: Game) -> void:
	var is_host := multiplayer.is_server()
	night_label.text = "NIGHT %d" % game.night
	money_label.text = "$%d" % game.money
	wrecks_label.text = "Wrecks: %d / %d" % [game.wrecks, Game.MAX_WRECKS]
	wrecks_label.modulate = Color(1.0, 0.45, 0.35) if game.wrecks >= Game.MAX_WRECKS - 1 else Color.WHITE
	fuel_bar.max_value = game.fuel_max()
	fuel_bar.value = game.fuel
	glass_bar.max_value = game.glass_max()
	glass_bar.value = game.glass
	alert_label.text = game.alert if game.phase == Game.Phase.NIGHT else ""
	shop_panel.visible = game.phase == Game.Phase.DAWN
	match game.phase:
		Game.Phase.LOBBY:
			clock_label.text = "Dusk"
			phase_label.text = "Press [R] to start the night" if is_host \
				else "Waiting for the host to start the night..."
		Game.Phase.NIGHT:
			clock_label.text = _clock_text(game.night_time / Game.NIGHT_LENGTH)
			phase_label.text = ""
		Game.Phase.DAWN:
			clock_label.text = "6:00 AM"
			phase_label.text = ("Press [R] to start night %d" % game.night) if is_host \
				else "Waiting for the host to start the next night..."
			_update_shop(game)
		Game.Phase.FIRED:
			clock_label.text = "Fired"
			phase_label.text = "Press [R] to start a new season" if is_host \
				else "Waiting for the host to start a new season..."


## The night goes from 10 PM to 6 AM.
func _clock_text(progress: float) -> String:
	var minutes := floori(clampf(progress, 0.0, 1.0) * 8.0 * 60.0)
	var hour := (22 + floori(minutes / 60.0)) % 24
	var shown_hour := hour % 12
	if shown_hour == 0:
		shown_hour = 12
	return "%d:%02d %s" % [shown_hour, minutes % 60, "PM" if hour >= 12 else "AM"]


func _update_shop(game: Game) -> void:
	shop_title.text = "DAWN SHOP   ($%d to spend)" % game.money
	var labels: Array[Label] = [shop_item_1, shop_item_2, shop_item_3]
	for i in labels.size():
		var upgrade: String = game.offers[i] if i < game.offers.size() else ""
		if upgrade.is_empty():
			labels[i].text = "[%d]  sold out" % (i + 1)
			labels[i].modulate = Color(0.6, 0.6, 0.65)
			continue
		var info: Dictionary = Game.UPGRADES[upgrade]
		var cost := game.upgrade_cost(upgrade)
		labels[i].text = "[%d]  %s  ($%d)\n      %s" % [i + 1, info["name"], cost, info["text"]]
		labels[i].modulate = Color.WHITE if game.money >= cost else Color(1.0, 0.6, 0.55)


func _process(_delta: float) -> void:
	# Make warnings blink.
	alert_label.modulate.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() / 1000.0 * 4.0))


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
