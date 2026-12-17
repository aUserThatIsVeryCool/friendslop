extends Node3D
## The crew board on the cottage wall, and the keeper's logbook on the table below it.
##
## The board lists everyone in the game with their color, and a tick for each keeper who signed
## the logbook (ready for the next night). The logbook's right page shows those signatures, in
## everyone's own color. Built from Network.players and the game's phase on every computer;
## nothing here is sent over the network.

const FONT := preload("res://assets/fonts/Lilita_One/LilitaOne-Regular.ttf")
const CHECK := preload("res://ui/icons/check.svg")
const INK := Color(0.16, 0.12, 0.09)
const PENCIL := Color(0.45, 0.42, 0.38)
const GREEN_INK := Color(0.1, 0.45, 0.17)
const RED_INK := Color(0.6, 0.13, 0.08)
const ROW_TOP := 0.2
const ROW_HEIGHT := 0.075
const LEFT := -0.52
const RIGHT := 0.52

var _game: Node
var _title: Label3D
var _subtitle: Label3D
var _footer: Label3D
var _rows: Node3D
var _night_line: Label3D
var _signatures: Node3D
var _shown := ""
var _dirty := true


func _ready() -> void:
	_title = _label(self, Vector3(0, 0.37, 0.04), "THE CREW", 52, INK)
	_subtitle = _label(self, Vector3(0, 0.29, 0.04), "", 24, PENCIL)
	_footer = _label(self, Vector3(0, -0.43, 0.04), "", 24, RED_INK)
	_rows = Node3D.new()
	_rows.name = "Rows"
	add_child(_rows)
	var logbook := get_node_or_null("../Logbook")
	if logbook != null:
		_night_line = logbook.get_node("PageL/NightLine")
		_signatures = logbook.get_node("PageR/Signatures")
	Network.player_list_changed.connect(func() -> void: _dirty = true)


func _process(_delta: float) -> void:
	if _game == null:
		_game = get_tree().get_first_node_in_group("game")
		if _game == null:
			return
	var key := "%d/%d" % [_game.phase, _game.night]
	if _dirty or key != _shown:
		_shown = key
		_dirty = false
		_rebuild()


func _rebuild() -> void:
	var phase: int = _game.phase
	var between_nights := phase == Game.Phase.LOBBY or phase == Game.Phase.DAWN
	match phase:
		Game.Phase.LOBBY:
			_subtitle.text = "Night 1 of %d" % Season.NIGHTS
			_footer.text = "Sign the logbook below when you're ready!"
		Game.Phase.DAWN:
			_subtitle.text = "Next: night %d of %d" % [_game.night, Season.NIGHTS]
			_footer.text = "Sign the logbook below when you're ready!"
		Game.Phase.NIGHT:
			_subtitle.text = "On watch: night %d of %d" % [_game.night, Season.NIGHTS]
			_footer.text = "Keep the light burning until dawn."
		Game.Phase.FIRED:
			_subtitle.text = "Fired after night %d" % _game.night
			_footer.text = "The host signs the logbook to start a new season."
		_:
			_subtitle.text = "All %d nights kept!" % Season.NIGHTS
			_footer.text = "The host signs the logbook to start a new season."
	for child in _rows.get_children():
		child.queue_free()
	var row := 0
	for id: int in Network.players:
		var info: Dictionary = Network.players[id]
		var y := ROW_TOP - row * ROW_HEIGHT
		var chip := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.045, 0.045, 0.006)
		var paint := StandardMaterial3D.new()
		paint.albedo_color = info["color"]
		paint.roughness = 0.8
		box.material = paint
		chip.mesh = box
		chip.position = Vector3(LEFT + 0.02, y, 0.038)
		_rows.add_child(chip)
		var name_label := _label(_rows, Vector3(LEFT + 0.07, y, 0.04), str(info["name"]), 30, INK)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var status := ""
		var status_color := PENCIL
		if id == 1:
			status = "host"
			status_color = RED_INK
		elif between_nights:
			if info.get("ready", false):
				status = "ready"
				status_color = GREEN_INK
				var tick := Sprite3D.new()
				tick.texture = CHECK
				tick.pixel_size = 0.0009
				tick.modulate = GREEN_INK
				tick.shaded = true
				tick.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				tick.position = Vector3(RIGHT - 0.025, y, 0.04)
				_rows.add_child(tick)
			else:
				status = "not yet"
		if not status.is_empty():
			var offset := 0.065 if status == "ready" else 0.0
			var status_label := _label(_rows, Vector3(RIGHT - offset, y, 0.04), status, 24, status_color)
			status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row += 1
	_write_logbook(phase)


## The left page says which night it is; the right page has the signatures of everyone ready.
func _write_logbook(phase: int) -> void:
	if _night_line == null:
		return
	match phase:
		Game.Phase.FIRED, Game.Phase.WON:
			_night_line.text = "New season?"
		_:
			_night_line.text = "Night %d" % _game.night
	for child in _signatures.get_children():
		child.queue_free()
	var line := 0
	for id: int in Network.players:
		var info: Dictionary = Network.players[id]
		if not info.get("ready", false) or line >= 9:
			continue
		var signature := _label(_signatures, Vector3(0, 0.114 - line * 0.026, 0), str(info["name"]), 26,
			(info["color"] as Color).darkened(0.35))
		signature.pixel_size = 0.0009
		line += 1


func _label(parent: Node, pos: Vector3, text: String, size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.font = FONT
	label.font_size = size
	label.outline_size = 0
	label.pixel_size = 0.0022
	label.shaded = true
	label.modulate = color
	label.text = text
	label.position = pos
	parent.add_child(label)
	return label
