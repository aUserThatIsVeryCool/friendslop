extends Node
## Autoload "Music": background music that cross-fades between tracks.
##
## Every track keeps playing quietly in sync while it fades, so the calm night
## music and the danger music can blend into each other.
## Music by Kevin MacLeod (incompetech.com), CC-BY 4.0, see CREDITS.md.

const TRACKS := {
	"menu": "res://assets/audio/music/menu_netherworld_shanty.ogg",
	"night": "res://assets/audio/music/night_penumbra.ogg",
	"danger": "res://assets/audio/music/danger_darkling.ogg",
	"dawn": "res://assets/audio/music/dawn_captain_scurvy.ogg",
}
const FADE_SPEED := 0.45  # volume per second (0..1)
const BUS := &"Music"

var _players: Dictionary = {}  # track name -> AudioStreamPlayer
var _target: Dictionary = {}  # track name -> wanted volume (0..1)
var _volume: Dictionary = {}  # track name -> current volume (0..1)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for track: String in TRACKS:
		var player := AudioStreamPlayer.new()
		player.stream = load(TRACKS[track])  # imported with "loop" switched on
		player.bus = BUS
		player.volume_db = -80.0
		add_child(player)
		_players[track] = player
		_target[track] = 0.0
		_volume[track] = 0.0


## Play one track (fading out the others).
func play(track: String, volume := 1.0) -> void:
	set_mix({track: volume})


## Blend several tracks, for example {"night": 0.7, "danger": 0.3}. Missing tracks fade out.
func set_mix(mix: Dictionary) -> void:
	for track: String in _players:
		_target[track] = clampf(mix.get(track, 0.0), 0.0, 1.0)


func stop() -> void:
	set_mix({})


## Stops all music at once and for good (used when the game quits).
func shutdown() -> void:
	set_process(false)
	for track: String in _players:
		(_players[track] as AudioStreamPlayer).stop()


func _process(delta: float) -> void:
	for track: String in _players:
		var player: AudioStreamPlayer = _players[track]
		var volume: float = move_toward(_volume[track], _target[track], FADE_SPEED * delta)
		_volume[track] = volume
		if volume > 0.0:
			player.volume_db = linear_to_db(volume)
			if not player.playing:
				player.play()
		elif player.playing:
			player.stop()
