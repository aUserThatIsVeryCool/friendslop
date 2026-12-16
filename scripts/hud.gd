class_name Hud
extends CanvasLayer
## On-screen info: the night and clock, money and wrecks, the lamp, warnings, the dawn shop,
## the giant crab's push meter, markers for buoys and wrecks, the crew list (with who is talking),
## chat, hints and the pause menu. Layout: scenes/hud.tscn (made by tools/make_ui.py).
## Purely local: nothing here is sent over the network.
##
## Texts can contain {action} tokens, e.g. "{interact} Use": they show the player's own key
## (or controller button), see controls.gd.

const CHAT_LINES := 8
const CHAT_FADE_SECONDS := 15.0
const LOW := 0.25  # below this share the lamp oil / glass value turns red
const RED := Color(1.0, 0.42, 0.35)
const KEY_BG := "#f4e8ca"
const KEY_TEXT := "#21160a"
## The controls list in the pause menu: [key token, what it does].
const CONTROLS := [
	["{move}", "Move"], ["{look}", "Look around"], ["{sprint}", "Sprint"], ["{jump}", "Jump / get out of the boat"],
	["{climb}", "Climb a ladder (walk into the hatch)"],
	["{grab}", "Grab (hold)  ·  heavy things need friends"], ["{throw}", "Throw"],
	["{interact}", "Use: lamp, fog horn, generator (hold), boat, bucket"],
	["{shove}", "Whack a creature / shove a keeper"], ["{yell}", "Yell (scares seagulls)"],
	["{push_to_talk}", "Push to talk (voice chat)"], ["{toggle_view}", "First / third person view"],
	["{chat}", "Chat"], ["{buy_1} {buy_2} {buy_3}", "Buy in the dawn shop"],
	["{start_shift}", "Start the night (host)"], ["{pause}", "This menu"],
]
const SITE_NAMES := {"buoy": "SUPPLY BUOY", "wreck": "WRECK"}

var _typing := false
var _paused := false
var _banner_tween: Tween
var _wreck_icons: Array[TextureRect] = []
var _last_phase := -1
var _game: Game
var _speaking_icons: Dictionary = {}  # peer id -> TextureRect
var _waypoints: Dictionary = {}  # site id -> Label

@onready var night_label: Label = %NightLabel
@onready var phase_tag: Label = %PhaseTag
@onready var clock_label: Label = %ClockLabel
@onready var night_bar: ProgressBar = %NightBar
@onready var money_label: Label = %MoneyLabel
@onready var wreck_box: HBoxContainer = %WreckIcons
@onready var fuel_bar: ProgressBar = %FuelBar
@onready var fuel_value: Label = %FuelValue
@onready var glass_bar: ProgressBar = %GlassBar
@onready var glass_value: Label = %GlassValue
@onready var alert_panel: Control = %AlertPanel
@onready var alert_label: Label = %AlertLabel
@onready var phase_panel: Control = %PhasePanel
@onready var phase_label: RichTextLabel = %PhaseLabel
@onready var hint_panel: Control = %HintPanel
@onready var hint_label: RichTextLabel = %HintLabel
@onready var banner: Control = %Banner
@onready var banner_title: Label = %BannerTitle
@onready var banner_subtitle: Label = %BannerSubtitle
@onready var shop_panel: Control = %ShopPanel
@onready var shop_money: Label = %ShopMoney
@onready var shop_cards: Array[PanelContainer] = [%Card1, %Card2, %Card3]
@onready var crew_list: VBoxContainer = %CrewList
@onready var crew_count: Label = %CrewCount
@onready var chat_log: VBoxContainer = %ChatLog
@onready var chat_input: LineEdit = %ChatInput
@onready var pause_menu: Control = %PauseMenu
@onready var crosshair: Control = %Crosshair
@onready var boss_panel: Control = %BossPanel
@onready var boss_bar: ProgressBar = %BossBar
@onready var boss_knockoffs: Label = %BossKnockoffs
@onready var boss_hint: Label = %BossHint
@onready var waypoints: Control = %Waypoints


func _ready() -> void:
	add_to_group("hud")
	chat_input.hide()
	pause_menu.hide()
	shop_panel.hide()
	alert_panel.hide()
	hint_panel.hide()
	phase_panel.hide()
	banner.modulate.a = 0.0
	chat_input.text_submitted.connect(_on_chat_submitted)
	%ResumeButton.pressed.connect(_set_paused.bind(false))
	%LeaveButton.pressed.connect(func() -> void: Network.leave_game())
	Network.chat_received.connect(add_chat)
	Network.player_list_changed.connect(_refresh_crew)
	Controls.changed.connect(_build_controls)
	Controls.device_changed.connect(_build_controls)
	_game = get_parent() as Game
	_build_wreck_icons()
	_build_controls()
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
	night_label.text = "NIGHT %d / %d" % [mini(game.night, Season.NIGHTS), Season.NIGHTS]
	money_label.text = "$%d" % game.money
	for i in _wreck_icons.size():
		var lost := i < game.wrecks
		_wreck_icons[i].modulate = RED if lost else Color(1, 1, 1, 0.28)
	_set_meter(fuel_bar, fuel_value, game.fuel, game.fuel_max())
	_set_meter(glass_bar, glass_value, game.glass, game.glass_max())
	var alert := game.alert if game.phase == Game.Phase.NIGHT else ""
	alert_label.text = alert
	alert_panel.visible = not alert.is_empty()
	shop_panel.visible = game.phase == Game.Phase.DAWN
	var phase_text := ""
	match game.phase:
		Game.Phase.LOBBY:
			phase_tag.text = "getting ready"
			clock_label.text = "Dusk"
			night_bar.value = 0.0
			phase_text = "Press {start_shift} to start the season" if is_host else "Waiting for the host to start the night..."
		Game.Phase.NIGHT:
			phase_tag.text = "until 6 AM"
			clock_label.text = _clock_text(game.night_time / Game.NIGHT_LENGTH)
			night_bar.value = game.night_time / Game.NIGHT_LENGTH * 100.0
		Game.Phase.DAWN:
			phase_tag.text = "dawn"
			clock_label.text = "6:00 AM"
			night_bar.value = 100.0
			var next := "the last night" if Season.is_boss_night(game.night) else "night %d" % game.night
			phase_text = ("Press {start_shift} to start %s" % next) if is_host \
				else "Waiting for the host to start the next night..."
			_update_shop(game)
		Game.Phase.FIRED:
			phase_tag.text = "fired!"
			clock_label.text = "Fired"
			phase_text = "Press {start_shift} to start a new season" if is_host \
				else "Waiting for the host to start a new season..."
		Game.Phase.WON:
			phase_tag.text = "season won!"
			clock_label.text = "Spring"
			night_bar.value = 100.0
			phase_text = "Press {start_shift} to start a new season" if is_host \
				else "Waiting for the host to start a new season..."
	_set_rich(phase_label, phase_panel, phase_text)
	if game.phase != _last_phase:
		_last_phase = game.phase
		night_bar.modulate = Color(1.0, 0.85, 0.55) if game.phase == Game.Phase.DAWN else Color.WHITE


func _set_meter(meter: ProgressBar, number: Label, value: float, maximum: float) -> void:
	meter.max_value = maximum
	meter.value = value
	var share := value / maxf(maximum, 1.0)
	number.text = "%d%%" % roundi(share * 100.0)
	number.modulate = RED if share < LOW else Color.WHITE


## The night goes from 10 PM to 6 AM.
func _clock_text(progress: float) -> String:
	var minutes := floori(clampf(progress, 0.0, 1.0) * 8.0 * 60.0)
	var hour := (22 + floori(minutes / 60.0)) % 24
	var shown_hour := hour % 12
	if shown_hour == 0:
		shown_hour = 12
	return "%d:%02d %s" % [shown_hour, minutes % 60, "PM" if hour >= 12 else "AM"]


func _update_shop(game: Game) -> void:
	shop_money.text = "$%d to spend" % game.money
	for i in shop_cards.size():
		var card := shop_cards[i]
		var upgrade: String = game.offers[i] if i < game.offers.size() else ""
		var name_label: Label = card.get_node("VBox/Top/Name")
		var text_label: Label = card.get_node("VBox/Text")
		var price_label: Label = card.get_node("VBox/PriceRow/Price")
		var status: Label = card.get_node("VBox/PriceRow/Status")
		if upgrade.is_empty():
			name_label.text = "Sold out"
			text_label.text = "Come back after the next night."
			price_label.text = "-"
			status.text = ""
			card.theme_type_variation = &"Card"
			card.modulate = Color(1, 1, 1, 0.55)
			continue
		var info: Dictionary = Game.UPGRADES[upgrade]
		var cost := game.upgrade_cost(upgrade)
		var affordable := game.money >= cost
		name_label.text = info["name"]
		var level := game.level(upgrade)
		if level > 0:
			name_label.text += "  (level %d)" % (level + 1)
		text_label.text = info["text"]
		price_label.text = "$%d" % cost
		price_label.modulate = Color.WHITE if affordable else RED
		status.text = ("press %d to buy" % (i + 1)) if affordable else "not enough money"
		card.theme_type_variation = &"CardGlow" if affordable else &"Card"
		card.modulate = Color.WHITE


func _process(_delta: float) -> void:
	if _game != null:
		_update_boss()
		_update_waypoints()
		_update_speaking()
	# Make warnings pulse.
	var pulse := absf(sin(Time.get_ticks_msec() / 1000.0 * 4.0))
	alert_panel.modulate.a = 0.6 + 0.4 * pulse
	for meter_value: Label in [fuel_value, glass_value]:
		if meter_value.modulate == RED:
			meter_value.self_modulate.a = 0.5 + 0.5 * pulse
		else:
			meter_value.self_modulate.a = 1.0


func show_banner(title: String, subtitle: String) -> void:
	banner_title.text = title
	banner_subtitle.text = Controls.expand(subtitle)
	if _banner_tween:
		_banner_tween.kill()
	banner.pivot_offset = banner.size / 2.0
	banner.modulate.a = 0.0
	banner.scale = Vector2(1.25, 1.25)
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner, "modulate:a", 1.0, 0.25)
	_banner_tween.tween_property(banner, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.chain().tween_interval(4.5)
	_banner_tween.chain().tween_property(banner, "modulate:a", 0.0, 1.0)


## What you can do with what you look at, e.g. "[LMB] Grab Oil Can". Keys in [brackets] become key caps.
func set_hint(text: String) -> void:
	_set_rich(hint_label, hint_panel, text)
	crosshair.modulate = Color(1.0, 0.85, 0.5) if not text.is_empty() else Color.WHITE


func _set_rich(label: RichTextLabel, panel: Control, text: String) -> void:
	panel.visible = not text.is_empty()
	var bbcode := key_caps(Controls.expand(text))
	if label.text != bbcode:
		label.text = bbcode
		# The pill shrinks to fit shorter text again.
		panel.reset_size()
		panel.position.x = (panel.get_parent_area_size().x - panel.size.x) / 2.0


## Turns "[E] Use" into BBCode with a light key cap around "E".
static func key_caps(text: String) -> String:
	var out := ""
	var rest := text
	while true:
		var start := rest.find("[")
		var end := rest.find("]", start + 1)
		if start < 0 or end < 0:
			break
		out += _escape(rest.substr(0, start))
		out += "[bgcolor=%s][color=%s][b] %s [/b][/color][/bgcolor]" % [KEY_BG, KEY_TEXT, _escape(rest.substr(start + 1, end - start - 1))]
		rest = rest.substr(end + 1)
	return out + _escape(rest)


static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")


func _build_wreck_icons() -> void:
	var ship_icon: Texture2D = load("res://ui/icons/ship.svg")
	for i in Game.MAX_WRECKS:
		var ship := TextureRect.new()
		ship.texture = ship_icon
		ship.custom_minimum_size = Vector2(20, 20)
		ship.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ship.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ship.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ship.modulate = Color(1, 1, 1, 0.28)
		wreck_box.add_child(ship)
		_wreck_icons.append(ship)


## The controls list in the pause menu, with the player's own keys (rebuilt when they change).
func _build_controls() -> void:
	var grid: GridContainer = %ControlsGrid
	for child in grid.get_children():
		child.queue_free()
	for entry: Array in CONTROLS:
		var key := Label.new()
		key.theme_type_variation = &"KeyCap"
		key.text = Controls.expand(entry[0], false)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.size_flags_horizontal = Control.SIZE_SHRINK_END
		grid.add_child(key)
		var what := Label.new()
		what.text = entry[1]
		what.add_theme_font_size_override("font_size", 16)
		grid.add_child(what)


# --- Crew list ------------------------------------------------------------------------

func _refresh_crew() -> void:
	for child in crew_list.get_children():
		child.queue_free()
	_speaking_icons.clear()
	for id: int in Network.players:
		var info: Dictionary = Network.players[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var dot := Panel.new()
		var style := StyleBoxFlat.new()
		style.bg_color = info["color"]
		style.set_corner_radius_all(6)
		dot.add_theme_stylebox_override("panel", style)
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var label := Label.new()
		label.text = info["name"]
		label.add_theme_font_size_override("font_size", 16)
		row.add_child(label)
		var speaking := TextureRect.new()
		speaking.texture = preload("res://ui/icons/speaker.svg")
		speaking.custom_minimum_size = Vector2(16, 16)
		speaking.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		speaking.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		speaking.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		speaking.modulate = Color(0.55, 1.0, 0.6)
		speaking.visible = false
		row.add_child(speaking)
		_speaking_icons[id] = speaking
		if id == 1:
			var host := Label.new()
			host.text = "host"
			host.theme_type_variation = &"Caption"
			host.add_theme_font_size_override("font_size", 13)
			row.add_child(host)
		crew_list.add_child(row)
	crew_count.text = "%d / %d" % [Network.players.size(), Network.MAX_PLAYERS]


# --- Chat ---------------------------------------------------------------------------------

func add_chat(sender_name: String, color: Color, text: String) -> void:
	var line := RichTextLabel.new()
	line.theme_type_variation = &"ChatLine"
	line.bbcode_enabled = true
	line.fit_content = true
	line.scroll_active = false
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	line.autowrap_mode = TextServer.AUTOWRAP_OFF
	if sender_name.is_empty():
		line.append_text("[color=#%s]%s[/color]" % [color.lightened(0.15).to_html(false), _escape(text)])
	else:
		line.append_text("[color=#%s][b]%s[/b][/color]  %s" % [color.lightened(0.3).to_html(false), _escape(sender_name), _escape(text)])
	chat_log.add_child(line)
	while chat_log.get_child_count() > CHAT_LINES:
		chat_log.get_child(0).free()
	var tween := line.create_tween()
	tween.tween_interval(CHAT_FADE_SECONDS)
	tween.tween_property(line, "modulate:a", 0.0, 1.5)
	tween.tween_callback(line.queue_free)
	Sfx.play_ui("chat", -10.0)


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
	if paused:
		%ResumeButton.grab_focus()  # so a controller can use the menu


# --- The giant crab, places at sea, who is talking -----------------------------------------------

func _update_boss() -> void:
	var boss: Boss = get_tree().get_first_node_in_group("boss")
	boss_panel.visible = boss != null and boss.state != Boss.State.BEATEN
	if not boss_panel.visible:
		return
	boss_bar.max_value = boss.push_goal
	boss_bar.value = boss.push
	boss_knockoffs.text = "pushed off %d / %d" % [boss.knockoffs, Boss.KNOCKOFFS_TO_WIN]
	match boss.state:
		Boss.State.ATTACK:
			boss_hint.text = Controls.expand("It's smashing the glass! Whack it {shove} together to push it off!", true)
		Boss.State.FALL:
			boss_hint.text = "SPLASH!"
		Boss.State.CLIMB_TOWER:
			boss_hint.text = "It's climbing the tower! Throw heavy things at it to knock it down."
		_:
			boss_hint.text = "It's coming for the lamp. Get to the gallery!"


## A marker over each supply buoy and wreck, with its distance.
func _update_waypoints() -> void:
	var sites: Dictionary = _game.sites.sites
	for id: int in _waypoints.keys():
		if not sites.has(id):
			_waypoints[id].queue_free()
			_waypoints.erase(id)
	var camera := get_viewport().get_camera_3d()
	var screen := waypoints.size
	for id: int in sites:
		var site: Dictionary = sites[id]
		if not _waypoints.has(id):
			var marker := Label.new()
			marker.theme_type_variation = &"HudLabel"
			marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			marker.add_theme_font_size_override("font_size", 15)
			marker.add_theme_constant_override("outline_size", 6)
			marker.modulate = Color(0.55, 1.0, 0.65) if site["kind"] == "buoy" else Color(1.0, 0.8, 0.45)
			waypoints.add_child(marker)
			_waypoints[id] = marker
		var label: Label = _waypoints[id]
		var pos: Vector3 = site["pos"] + Vector3.UP * 5.0
		if camera == null or camera.is_position_behind(pos):
			label.visible = false
			continue
		label.visible = true
		var distance := camera.global_position.distance_to(site["pos"])
		label.text = "%s\n%d m" % [SITE_NAMES.get(site["kind"], "?"), roundi(distance)]
		label.reset_size()
		var point := camera.unproject_position(pos) - label.size / 2.0
		label.position = point.clamp(Vector2(8, 8), screen - label.size - Vector2(8, 8))


## The speaker icon next to the name of everyone who is talking right now.
func _update_speaking() -> void:
	for id: int in _speaking_icons:
		var player := _game.get_player(id)
		var icon: Control = _speaking_icons[id]
		if is_instance_valid(icon):
			icon.visible = player != null and player.is_speaking()
