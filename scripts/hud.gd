class_name Hud
extends CanvasLayer
## On-screen info: the night and clock, money and wrecks, the lamp, warnings, the dawn shop,
## the giant crab's push meter, markers for buoys and wrecks, the crew list (with who is talking),
## chat, hints and the pause menu. Layout: scenes/hud.tscn (made by tools/make_ui.py).
## Purely local: nothing here is sent over the network.
##
## During the night the screen stays mostly clear: only a small clock is always there.
## Money, wrecks, the crew and the lamp show up when they matter (they change, run low, you stand
## by the lamp, someone talks) or while the player holds the status key.
##
## Texts can contain {action} tokens, e.g. "{interact} Use": they show the player's own key
## (or controller button), see controls.gd.

const CHAT_LINES := 6
const CHAT_FADE_SECONDS := 12.0
const SHOW_SECONDS := 4.0  # how long money, the crew or the lamp stay on screen after a change
const LAMP_NEAR := 6.5  # closer than this to the lamp, its oil and glass are always shown
const FADE_SPEED := 5.0
## Half the height of the big announcement (tools/make_ui.py places it 50 px above and below its anchor).
const BANNER_HALF_HEIGHT := 50.0
const LOW := 0.25  # below this share the lamp oil / glass value turns red
const RED := Color(1.0, 0.42, 0.35)
const KEY_BG := "#f4e8ca"
const KEY_TEXT := "#21160a"
## The controls list in the pause menu: [key token, what it does].
const CONTROLS := [
	["{move}", "Move"], ["{look}", "Look around"], ["{sprint}", "Sprint"], ["{jump}", "Jump / get out of the boat"],
	["{grab}", "Grab (hold)  ·  heavy things need friends"], ["{throw}", "Throw"],
	["{interact}", "Use: lamp, fog horn, clockwork (hold), boat, bucket"],
	["{shove}", "Whack a creature / shove a keeper"], ["{yell}", "Yell (scares seagulls)"],
	["{push_to_talk}", "Push to talk (voice chat)"], ["{toggle_view}", "First / third person view"],
	["{status}", "Show crew, money and lamp (hold); season results"],
	["{chat}", "Chat"], ["{buy_1} {buy_2} {buy_3}", "Buy in the dawn shop"],
	["{start_shift}", "Sign the logbook: ready (host: start the night)"], ["{pause}", "This menu"],
]
const SITE_NAMES := {"buoy": "SUPPLY BUOY", "wreck": "WRECK"}
const RESULTS_DELAY := 4.6  # the season results open once the big announcement has faded
const RESULTS_MAX_HEIGHT := 300.0  # the crew table scrolls when it is taller than this
const DIM := Color(0.66, 0.71, 0.8)
const AMBER := Color(1.0, 0.8, 0.42)

var _typing := false
var _paused := false
var _banner_tween: Tween
var _wreck_icons: Array[TextureRect] = []
var _last_phase := -1
var _game: Game
var _speaking_icons: Dictionary = {}  # peer id -> TextureRect
var _waypoints: Dictionary = {}  # site id -> Label
var _crew_rows: Dictionary = {}  # peer id -> HBoxContainer
var _night := false
var _money := -1
var _wrecks := -1
var _fuel_share := 1.0
var _glass_share := 1.0
var _details_until := 0.0  # money and wrecks
var _crew_until := 0.0
var _lamp_until := 0.0
var _results_open := false
var _results_at := -1.0  # when the season results open by themselves (after the season ends)
var _results_hash := 0  # what the crew table shows (rebuilt when it changes)

@onready var night_label: Label = %NightLabel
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
@onready var details_row: Control = %DetailsRow
@onready var crew_card: Control = %CrewCard
@onready var crew_title: Control = %CrewTitle
@onready var lamp_card: Control = %LampCard
@onready var invite_card: Control = %InviteCard
@onready var invite_lines: VBoxContainer = %InviteLines
@onready var invite_hint: RichTextLabel = %InviteHint
@onready var pause_crew: VBoxContainer = %PauseCrew
@onready var pause_invite: VBoxContainer = %PauseInvite
@onready var season_results: Control = %SeasonResults
@onready var results_grid: GridContainer = %ResultsGrid


func _ready() -> void:
	add_to_group("hud")
	chat_input.hide()
	pause_menu.hide()
	season_results.hide()
	shop_panel.hide()
	alert_panel.hide()
	hint_panel.hide()
	phase_panel.hide()
	banner.modulate.a = 0.0
	chat_input.text_submitted.connect(_on_chat_submitted)
	%ResumeButton.pressed.connect(_set_paused.bind(false))
	%LeaveButton.pressed.connect(func() -> void: Network.leave_game())
	%LookAroundButton.pressed.connect(_set_results_open.bind(false))
	%NewSeasonButton.pressed.connect(_start_new_season)
	Network.chat_received.connect(add_chat)
	Network.player_list_changed.connect(_refresh_crew)
	Network.player_list_changed.connect(_refresh_pause_crew)
	Network.player_list_changed.connect(_refresh_results)
	Network.invite_changed.connect(_refresh_invite)
	Controls.changed.connect(_build_controls)
	Controls.device_changed.connect(_build_controls)
	Controls.changed.connect(_refresh_invite)
	_game = get_parent() as Game
	_build_wreck_icons()
	_build_controls()
	_refresh_crew()
	_refresh_invite()


## True while the chat box, the pause menu or the season results are open (so the keeper stands still).
func blocks_input() -> bool:
	return _typing or _paused or _results_open


func _unhandled_input(event: InputEvent) -> void:
	if _results_open:
		if event.is_action_pressed("pause") or event.is_action_pressed("status"):
			_set_results_open(false)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("start_shift") and multiplayer.is_server():
			_start_new_season()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("status") and _game != null and _game.season_over() and not _paused and not _typing:
		_set_results_open(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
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
	var now := _now()
	night_label.text = "night %d/%d" % [mini(game.night, Season.NIGHTS), Season.NIGHTS]
	if game.money != _money or game.wrecks != _wrecks:
		if _money >= 0:
			_details_until = now + SHOW_SECONDS
		_money = game.money
		_wrecks = game.wrecks
	money_label.text = "$%d" % game.money
	for i in _wreck_icons.size():
		var lost := i < game.wrecks
		_wreck_icons[i].modulate = RED if lost else Color(1, 1, 1, 0.28)
	var fuel_share := _set_meter(fuel_bar, fuel_value, game.fuel, game.fuel_max())
	var glass_share := _set_meter(glass_bar, glass_value, game.glass, game.glass_max())
	# Oil only drains slowly by itself, so a jump means someone refuelled; glass changes when hit or repaired.
	if fuel_share > _fuel_share + 0.02 or absf(glass_share - _glass_share) > 0.01:
		_lamp_until = now + SHOW_SECONDS
	_fuel_share = fuel_share
	_glass_share = glass_share
	_night = game.phase == Game.Phase.NIGHT
	var alert := game.alert if game.phase == Game.Phase.NIGHT else ""
	alert_label.text = alert
	alert_panel.visible = not alert.is_empty()
	shop_panel.visible = game.phase == Game.Phase.DAWN
	var phase_text := ""
	match game.phase:
		Game.Phase.LOBBY:
			clock_label.text = "Dusk"
			night_bar.value = 0.0
			phase_text = _sign_text("the night", is_host)
		Game.Phase.NIGHT:
			clock_label.text = _clock_text(game.night_time / Game.NIGHT_LENGTH)
			night_bar.value = game.night_time / Game.NIGHT_LENGTH * 100.0
		Game.Phase.DAWN:
			clock_label.text = "6:00 AM"
			night_bar.value = 100.0
			phase_text = _sign_text("the last night" if Season.is_boss_night(game.night) else "night %d" % game.night, is_host)
			_update_shop(game)
		Game.Phase.FIRED, Game.Phase.WON:
			clock_label.text = "Fired" if game.phase == Game.Phase.FIRED else "Spring"
			if game.phase == Game.Phase.WON:
				night_bar.value = 100.0
			phase_text = ("Press {start_shift} to start a new season" if is_host \
				else "Waiting for the host to start a new season...") + "   {status} Season results"
	_set_rich(phase_label, phase_panel, phase_text if not _results_open else "")
	invite_card.visible = is_host and not Network.solo and (game.phase == Game.Phase.LOBBY or game.continued) and not _paused
	if game.phase != _last_phase:
		_last_phase = game.phase
		night_bar.modulate = Color(1.0, 0.85, 0.55) if game.phase == Game.Phase.DAWN else Color.WHITE
		_refresh_crew()  # (ready ticks only show between nights)
		_results_at = now + RESULTS_DELAY if game.season_over() else -1.0
		if not game.season_over() and _results_open:
			_set_results_open(false)
	_refresh_results()


## Between nights: what signing the logbook does for this player, and who is ready.
func _sign_text(next: String, is_host: bool) -> String:
	var count := Network.ready_count()
	if is_host:
		var text := "Sign the logbook in the cottage or press {start_shift} to start %s" % next
		if count.y == 0:
			return text
		if count.x == count.y:
			return "Everyone is ready!   " + text
		return "%s   (%d of %d ready)" % [text, count.x, count.y]
	if Network.is_ready(multiplayer.get_unique_id()):
		return "You're ready. Waiting for the host to start %s...   (%d of %d ready)" % [next, count.x, count.y]
	return "Sign the logbook in the cottage or press {start_shift} when you're ready for %s" % next


## Fills a lamp meter and returns how full it is (0 to 1).
func _set_meter(meter: ProgressBar, number: Label, value: float, maximum: float) -> float:
	meter.max_value = maximum
	meter.value = value
	var share := value / maxf(maximum, 1.0)
	number.text = "%d%%" % roundi(share * 100.0)
	number.modulate = RED if share < LOW else Color.WHITE
	return share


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


func _process(delta: float) -> void:
	if _results_at > 0.0 and _now() >= _results_at and not _paused and not _typing:
		_results_at = -1.0
		_set_results_open(true)
	if _game != null:
		_update_boss()
		_update_waypoints()
		_update_speaking()
		_update_corners(delta)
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
	_banner_tween.chain().tween_interval(3.2)
	_banner_tween.chain().tween_property(banner, "modulate:a", 0.0, 1.0)


## What you can do with what you look at, e.g. "[LMB] Grab Oil Can". Keys in [brackets] become key caps.
func set_hint(text: String) -> void:
	_set_rich(hint_label, hint_panel, text)
	crosshair.modulate = Color(1.0, 0.85, 0.5) if not text.is_empty() else Color(1, 1, 1, 0.7)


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
	_crew_rows.clear()
	_crew_until = _now() + SHOW_SECONDS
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
		label.add_theme_font_size_override("font_size", 15)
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
		elif info.get("ready", false) and _game != null and _game.signing_open():
			row.add_child(_icon("check", 14, Color(0.55, 1.0, 0.6), "Ready for the night"))
		crew_list.add_child(row)
		_crew_rows[id] = row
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


# --- The end of the season: the totals and what each keeper did (crew_stats.gd) --------------------

func _set_results_open(open: bool) -> void:
	if open and (_game == null or not _game.season_over()):
		return
	_results_open = open
	season_results.visible = open
	if open:
		phase_panel.hide()
		hint_panel.hide()
		if _banner_tween:
			_banner_tween.kill()  # (the results say the same thing)
		banner.modulate.a = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		_results_hash = 0
		_refresh_results()
		var button: Button = %NewSeasonButton if multiplayer.is_server() else %LookAroundButton
		button.grab_focus()  # so a controller can use it


## Are the season results showing?
func results_open() -> bool:
	return _results_open


func _start_new_season() -> void:
	if multiplayer.is_server() and _game != null and _game.season_over():
		_game.request_sign.rpc_id(1)


## Fills in the results (only while they are open, and only when something changed).
func _refresh_results() -> void:
	if not _results_open or not is_node_ready() or _game == null:
		return
	var game := _game
	var keepers := _results_keepers()
	var wanted := [game.phase, game.crew_stats, keepers, game.season_saved, game.season_earned].hash()
	if wanted == _results_hash:
		return
	_results_hash = wanted
	var won := game.phase == Game.Phase.WON
	%ResultsTitle.text = "SEASON WON!" if won else "YOU'RE FIRED!"
	if won:
		%ResultsNote.text = "You kept the light burning for all %d nights%s." \
			% [Season.NIGHTS, " and sent the giant crab back into the deep" if game.boss_beaten else ""]
	else:
		%ResultsNote.text = "Three ships wrecked on night %d. The Lighthouse Authority wants its keys back." % game.night
	%ResultNights.text = "%d / %d" % [game.nights_survived, Season.NIGHTS]
	%ResultSaved.text = str(game.season_saved)
	%ResultWrecks.text = str(game.season_wrecks)
	%ResultMoney.text = "$%d" % game.season_earned
	if game.boss_beaten:
		%ResultCrab.text = "Beaten"
	elif won or Season.is_boss_night(game.night):
		%ResultCrab.text = "Got away"
	else:
		%ResultCrab.text = "Never met"
	var is_host := multiplayer.is_server()
	%NewSeasonButton.visible = is_host
	var hint := "A new season starts again from night 1, with no money and no upgrades." if is_host \
		else "Waiting for the host to start a new season..."
	%ResultsHint.text = key_caps(Controls.expand(hint + "   {status} Look around"))
	_build_results_table(game.crew_stats, keepers)


## Everyone in the crew now (in the order they joined), then those who left during the season:
## [name, color, note].
func _results_keepers() -> Array:
	var keepers: Array = []
	var named := {}
	for id: int in Network.players:
		var info: Dictionary = Network.players[id]
		named[info["name"]] = true
		keepers.append([info["name"], info["color"], "you" if id == multiplayer.get_unique_id() else ""])
	for keeper: String in _game.crew_stats:
		if not named.has(keeper):
			keepers.append([keeper, Color(0.5, 0.52, 0.58), "left"])
	return keepers


func _build_results_table(stats: Dictionary, keepers: Array) -> void:
	for child in results_grid.get_children():
		results_grid.remove_child(child)
		child.queue_free()
	results_grid.columns = 2 + CrewStats.STATS.size()
	var names: Array = []
	for keeper: Array in keepers:
		names.append(keeper[0])
	var titles := CrewStats.titles(stats, names)
	# The header, and the best number in each column (it shows in amber).
	results_grid.add_child(_cell("KEEPER", &"HeaderSmall"))
	results_grid.add_child(_cell("KNOWN FOR", &"HeaderSmall"))
	var best := {}
	for stat: Array in CrewStats.STATS:
		var header := _cell(stat[1], &"Caption", true)
		header.add_theme_font_size_override("font_size", 14)
		results_grid.add_child(header)
		for keeper: String in names:
			best[stat[0]] = maxi(best.get(stat[0], 0), CrewStats.value(stats, keeper, stat[0]))
	for keeper: Array in keepers:
		var title: Array = titles[keeper[0]]
		var who := VBoxContainer.new()
		who.add_theme_constant_override("separation", 0)
		who.custom_minimum_size = Vector2(170, 0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		var dot := Panel.new()
		var style := StyleBoxFlat.new()
		style.bg_color = keeper[1]
		style.set_corner_radius_all(6)
		dot.add_theme_stylebox_override("panel", style)
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var name_label := _cell(keeper[0], &"")
		name_label.add_theme_font_size_override("font_size", 18)
		name_label.clip_text = true
		name_label.custom_minimum_size = Vector2(60, 0)
		row.add_child(name_label)
		if not String(keeper[2]).is_empty():
			row.add_child(_cell(keeper[2], &"Caption"))
		who.add_child(row)
		var title_label := _cell(title[0], &"HeaderSmall")
		title_label.add_theme_font_size_override("font_size", 15)
		who.add_child(title_label)
		results_grid.add_child(who)
		var known := _cell(title[1], &"Caption")
		known.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		known.custom_minimum_size = Vector2(190, 0)
		known.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		known.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		results_grid.add_child(known)
		for stat: Array in CrewStats.STATS:
			var number := CrewStats.value(stats, keeper[0], stat[0])
			var cell := _cell(CrewStats.shown(stat[0], number), &"", true)
			cell.add_theme_font_size_override("font_size", 18)
			cell.custom_minimum_size = Vector2(50, 0)
			if number == 0:
				cell.modulate = Color(DIM, 0.6)
			elif number == best[stat[0]]:
				cell.add_theme_color_override("font_color", AMBER)
			results_grid.add_child(cell)
	_fit_results_scroll.call_deferred()


## The crew table is as tall as it needs to be, up to RESULTS_MAX_HEIGHT (then it scrolls).
func _fit_results_scroll() -> void:
	var scroll: ScrollContainer = %ResultsScroll
	scroll.custom_minimum_size.y = minf(results_grid.get_combined_minimum_size().y, RESULTS_MAX_HEIGHT)


func _cell(text: String, variation: StringName, centered := false) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


# --- Pause menu -----------------------------------------------------------------------------

func _set_paused(paused: bool) -> void:
	# The game keeps running for everyone else: this only frees your mouse.
	_paused = paused
	pause_menu.visible = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	if paused:
		_refresh_pause_crew()
		_refresh_invite()
		_refresh_pause_note()
		%ResumeButton.grab_focus()  # so a controller can use the menu


## The line next to PAUSED: what happens to the season if you leave now (the host saves it at dawn).
func _refresh_pause_note() -> void:
	var note: Label = pause_menu.get_node("Center/Panel/VBox/TitleRow/Note")
	note.text = "The night goes on for everyone else!" if not Network.solo else "The storm doesn't stop while you're here!"
	if _game == null or not multiplayer.is_server():
		return
	match _game.phase:
		Game.Phase.DAWN:
			note.text = "The season is saved: you can continue it from the menu."
		Game.Phase.NIGHT:
			if _game.night > 1:
				note.text = "Leaving now? You can continue from the last dawn."


# --- Pause menu: the crew (voice volume, mute, remove) and inviting friends ----------------------------

func _refresh_pause_crew() -> void:
	if not is_node_ready():
		return
	for child in pause_crew.get_children():
		child.queue_free()
	var me := multiplayer.get_unique_id()
	var is_host := multiplayer.is_server()
	for id: int in Network.players:
		var info: Dictionary = Network.players[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var dot := Panel.new()
		var style := StyleBoxFlat.new()
		style.bg_color = info["color"]
		style.set_corner_radius_all(7)
		dot.add_theme_stylebox_override("panel", style)
		dot.custom_minimum_size = Vector2(14, 14)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var label := Label.new()
		label.text = info["name"]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		label.custom_minimum_size = Vector2(110, 0)
		row.add_child(label)
		var tags: PackedStringArray = []
		if id == me:
			tags.append("you")
		if id == 1:
			tags.append("host")
		if not tags.is_empty():
			var tag := Label.new()
			tag.theme_type_variation = &"Caption"
			tag.text = ", ".join(tags)
			row.add_child(tag)
		if info.get("ready", false) and _game != null and _game.signing_open():
			row.add_child(_icon("check", 18, Color(0.55, 1.0, 0.6), "Ready for the night"))
		if id != me:
			_add_voice_controls(row, id)
		if is_host and id != me:
			row.add_child(_kick_button(id, info["name"]))
		pause_crew.add_child(row)


## Mute button and volume slider for one keeper's voice (only changes what you hear).
func _add_voice_controls(row: HBoxContainer, id: int) -> void:
	var mute := Button.new()
	mute.theme_type_variation = &"FlatButton"
	mute.toggle_mode = true
	mute.button_pressed = Voice.is_muted(id)
	mute.icon = preload("res://ui/icons/muted.svg") if mute.button_pressed else preload("res://ui/icons/speaker.svg")
	mute.add_theme_constant_override("icon_max_width", 20)
	mute.custom_minimum_size = Vector2(44, 34)
	mute.tooltip_text = "Mute this keeper's voice (only for you)"
	row.add_child(mute)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 200.0
	slider.step = 5.0
	slider.value = Voice.volume_of(id) * 100.0
	slider.custom_minimum_size = Vector2(110, 0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.tooltip_text = "How loud you hear this keeper"
	slider.editable = not mute.button_pressed
	row.add_child(slider)
	var percent := Label.new()
	percent.theme_type_variation = &"Caption"
	percent.custom_minimum_size = Vector2(44, 0)
	percent.text = "%d%%" % roundi(slider.value)
	row.add_child(percent)
	slider.value_changed.connect(func(value: float) -> void:
		Voice.set_volume(id, value / 100.0)
		percent.text = "%d%%" % roundi(value))
	mute.toggled.connect(func(on: bool) -> void:
		Voice.set_muted(id, on)
		mute.icon = preload("res://ui/icons/muted.svg") if on else preload("res://ui/icons/speaker.svg")
		slider.editable = not on)


## Host: removes a keeper. The first click asks "Sure?".
func _kick_button(id: int, keeper_name: String) -> Button:
	var kick := Button.new()
	# Quiet until pressed once; then it turns red and asks.
	kick.theme_type_variation = &"FlatButton"
	kick.text = "Remove"
	kick.icon = preload("res://ui/icons/kick.svg")
	kick.add_theme_constant_override("icon_max_width", 16)
	kick.custom_minimum_size = Vector2(118, 34)
	kick.tooltip_text = "Remove %s from the game. They can't come back into this game." % keeper_name
	kick.pressed.connect(func() -> void:
		if kick.text == "Sure?":
			Network.kick(id)
			kick.disabled = true
			kick.text = "Removed"
			return
		kick.text = "Sure?"
		kick.theme_type_variation = &"DangerButton"
		var button_ref: WeakRef = weakref(kick)  # (the list may be rebuilt before the timer ends)
		get_tree().create_timer(3.0).timeout.connect(func() -> void:
			var button := button_ref.get_ref() as Button
			if button != null and button.text == "Sure?":
				button.text = "Remove"
				button.theme_type_variation = &"FlatButton"))
	return kick


## The addresses friends can join with: in the pause menu (with Copy buttons) and, in the
## lobby, in a small card for the host.
func _refresh_invite() -> void:
	if not is_node_ready():
		return
	var info := Network.invite_info()
	var lines: Array[Array] = []  # [what, address]
	var note := ""
	if Network.solo:
		note = "This is a solo game. To play with friends, leave and choose \"Host\" in the main menu."
	elif info["joined"]:
		if not str(info["lan"]).is_empty():
			lines.append(["Address", info["lan"]])
			note = "Friends can join with the same address you used."
		else:
			note = "Ask the host for the address."
	else:
		if not str(info["lan"]).is_empty():
			lines.append(["Same Wi-Fi / LAN", info["lan"]])
		if not str(info["internet"]).is_empty():
			lines.append(["Over the internet", info["internet"]])
		if not str(info["vpn"]).is_empty():
			lines.append(["Tailscale", info["vpn"]])
		note = _router_note(info["router"])
	# Pause menu.
	for child in pause_invite.get_children():
		child.queue_free()
	for line: Array in lines:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var what := Label.new()
		what.theme_type_variation = &"Caption"
		what.text = line[0]
		what.custom_minimum_size = Vector2(150, 0)
		row.add_child(what)
		var address := Label.new()
		address.text = line[1]
		address.add_theme_font_size_override("font_size", 20)
		address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(address)
		row.add_child(_copy_button(line[1]))
		pause_invite.add_child(row)
	if not note.is_empty():
		var note_label := Label.new()
		note_label.theme_type_variation = &"Caption"
		note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note_label.custom_minimum_size = Vector2(420, 0)
		note_label.text = note
		pause_invite.add_child(note_label)
	# The lobby card (host only).
	for child in invite_lines.get_children():
		child.queue_free()
	for line: Array in lines:
		var label := Label.new()
		label.theme_type_variation = &"HudLabel"
		label.add_theme_font_size_override("font_size", 14)
		label.text = "%s:  %s" % [str(line[0]).replace(" / LAN", ""), line[1]]
		invite_lines.add_child(label)
	var status := ""
	match info["router"]:
		PortOpener.State.WORKING:
			status = "Internet: asking your router..."
		PortOpener.State.FAILED, PortOpener.State.SHARED:
			status = "Internet: port not open"
	if not status.is_empty():
		var label := Label.new()
		label.theme_type_variation = &"Caption"
		label.add_theme_font_size_override("font_size", 13)
		label.text = status
		invite_lines.add_child(label)
	invite_hint.text = key_caps(Controls.expand("{pause} copy & more"))


func _router_note(state: int) -> String:
	var port_text := "UDP port %d" % Network.port
	match state:
		PortOpener.State.WORKING:
			return "Asking your router to open %s, so friends can join over the internet too..." % port_text
		PortOpener.State.OPEN:
			return "Your router opened %s automatically: friends over the internet can join with the address above." % port_text
		PortOpener.State.FAILED:
			return "Your router didn't open %s automatically (UPnP is off or not supported). Over the internet, use Tailscale or ZeroTier, or forward the port by hand (\"How to play online\" in the main menu)." % port_text
		PortOpener.State.SHARED:
			return "Your internet connection shares its address with others (CGNAT or a second router), so friends can't reach you directly over the internet. Use Tailscale or ZeroTier instead (\"How to play online\" in the main menu)."
	return "Opening the port automatically is off (main menu, Advanced). Over the internet, forward %s by hand or use Tailscale or ZeroTier." % port_text


func _copy_button(text: String) -> Button:
	var copy := Button.new()
	copy.text = "Copy"
	copy.icon = preload("res://ui/icons/copy.svg")
	copy.expand_icon = true
	copy.custom_minimum_size = Vector2(104, 36)
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(text)
		copy.text = "Copied!"
		var button_ref: WeakRef = weakref(copy)  # (the panel may be rebuilt before the timer ends)
		get_tree().create_timer(1.5).timeout.connect(func() -> void:
			var button := button_ref.get_ref() as Button
			if button != null:
				button.text = "Copy"))
	return copy


func _icon(svg: String, size: int, color: Color, tooltip := "") -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = load("res://ui/icons/%s.svg" % svg)
	icon.custom_minimum_size = Vector2(size, size)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.modulate = color
	icon.tooltip_text = tooltip
	return icon


# --- The giant crab, places at sea, who is talking -----------------------------------------------

## Big announcements move down while the giant crab's meter is showing, so they don't cover it.
func _make_room_for_boss_panel() -> void:
	var shift := 0.0
	if boss_panel.visible:
		var banner_top := banner.get_parent_area_size().y * banner.anchor_top - BANNER_HALF_HEIGHT
		shift = maxf(0.0, boss_panel.position.y + boss_panel.size.y + 12.0 - banner_top)
	banner.offset_top = -BANNER_HALF_HEIGHT + shift
	banner.offset_bottom = BANNER_HALF_HEIGHT + shift

func _update_boss() -> void:
	var boss: Boss = get_tree().get_first_node_in_group("boss")
	boss_panel.visible = boss != null and boss.state != Boss.State.BEATEN
	_make_room_for_boss_panel()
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
	# Inside the tower the markers would only clutter the view.
	waypoints.visible = camera != null and not Layout.is_sheltered(camera.global_position) and not _results_open
	if not waypoints.visible:
		return
	for id: int in sites:
		var site: Dictionary = sites[id]
		if not _waypoints.has(id):
			var marker := Label.new()
			marker.theme_type_variation = &"HudLabel"
			marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			marker.add_theme_font_size_override("font_size", 13)
			marker.add_theme_constant_override("outline_size", 5)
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
		label.text = "%s  %d m" % [SITE_NAMES.get(site["kind"], "?"), roundi(distance)]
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


## Shows or hides the money row, the crew card and the lamp card (see the top of this file).
func _update_corners(delta: float) -> void:
	var now := _now()
	var everything := _paused or not _night or (Input.is_action_pressed("status") and not _typing)
	details_row.visible = everything or now < _details_until
	# The crew: the full list, or only the names of the people talking.
	var full_crew := everything or now < _crew_until
	crew_title.visible = full_crew
	var anyone_talking := false
	for id: int in _crew_rows:
		var row: Control = _crew_rows[id]
		var icon: Control = _speaking_icons.get(id)
		var talking := is_instance_valid(icon) and icon.visible
		anyone_talking = anyone_talking or talking
		if is_instance_valid(row):
			row.visible = full_crew or talking
	_fade(crew_card, full_crew or anyone_talking, delta)
	# Shrink to the rows that are shown, keeping the card in the top right corner.
	crew_card.reset_size()
	crew_card.position.x = crew_card.get_parent_area_size().x - crew_card.size.x - 16.0
	# The lamp.
	var camera := get_viewport().get_camera_3d()
	var near_lamp := camera != null and camera.global_position.distance_to(Layout.LAMP_POS) < LAMP_NEAR
	var lamp_matters := _fuel_share < 0.3 or _glass_share < 0.5 or near_lamp or now < _lamp_until
	_fade(lamp_card, everything or lamp_matters, delta)


func _fade(control: Control, wanted: bool, delta: float) -> void:
	control.modulate.a = move_toward(control.modulate.a, 1.0 if wanted else 0.0, delta * FADE_SPEED)
	control.visible = control.modulate.a > 0.01


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
