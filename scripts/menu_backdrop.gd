extends Node3D
## The title screen backdrop: the real island from game.tscn with the game logic taken out,
## a turning lamp, waves, rain, the sound of the sea and a slowly circling camera.
## It is removed while a game runs (see main.gd).

const GAME_SCENE := "res://scenes/game.tscn"
## Scripts that only make things look alive; every other script is removed from the copy.
const KEEP_SCRIPTS := ["res://scripts/lamp.gd", "res://scripts/bobber.gd", "res://scripts/island.gd", "res://scripts/stairs.gd",
	"res://scripts/flicker.gd", "res://scripts/clockwork.gd"]
const ORBIT_SPEED := 0.035  # radians per second
const ORBIT_RADIUS := 50.0
const STORM := 0.45

var _level: Node3D
var _camera: Camera3D
var _sea: ShaderMaterial
var _sound: AudioStreamPlayer
var _angle := 2.35


func _ready() -> void:
	set_process(false)
	set_active(true)


## Build the backdrop (true) or remove it (false).
func set_active(active: bool) -> void:
	if not active:
		if _level != null:
			_level.queue_free()
			_level = null
		for node: Node in [_camera, _sound]:
			if node != null:
				node.queue_free()
		_camera = null
		_sound = null
		set_process(false)
		return
	if _level != null or DisplayServer.get_name() == "headless":
		return  # tests and servers don't need the pretty view
	_level = (load(GAME_SCENE) as PackedScene).instantiate()
	_strip(_level)
	add_child(_level)
	# A bit brighter than in the game, so the title screen isn't all black.
	var world: WorldEnvironment = _level.get_node("Weather/WorldEnvironment")
	world.environment = world.environment.duplicate()
	world.environment.tonemap_exposure = 1.9
	world.environment.ambient_light_energy = 0.9
	Settings.apply_to_world(world.environment, _level.get_node("Weather/Moon"), [_level.get_node("Tower/GroundLight")])
	# The rowboat's script was taken out, so build its looks here.
	BoatModel.build(_level.get_node("Rowboat"), [] as Array[Node3D])
	var sea_mesh: MeshInstance3D = _level.get_node("Sea")
	_sea = sea_mesh.mesh.material
	_camera = Camera3D.new()
	_camera.fov = 62.0
	_camera.far = 500.0
	_camera.h_offset = -9.0  # moves the lighthouse to the right, away from the menu
	add_child(_camera)
	_camera.make_current()
	_sound = AudioStreamPlayer.new()
	_sound.stream = Sfx.get_loop("sea_loop")
	_sound.bus = Sfx.BUS
	_sound.volume_db = -12.0
	add_child(_sound)
	_sound.play()
	Ocean.storm = STORM
	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	_angle += ORBIT_SPEED * delta
	var height := 9.0 + sin(_angle * 1.7) * 2.0
	_camera.position = Vector3(sin(_angle) * ORBIT_RADIUS, height, cos(_angle) * ORBIT_RADIUS)
	_camera.look_at(Vector3(0, 15.0, 0))
	_sea.set_shader_parameter("storm", STORM)
	_sea.set_shader_parameter("sea_time", Ocean.time())


## Removes everything that would act like a real game: scripts, network nodes, the HUD,
## collisions and groups (so the game never finds these nodes).
func _strip(node: Node) -> void:
	for child in node.get_children():
		if child is CanvasLayer or child is MultiplayerSpawner or child is MultiplayerSynchronizer \
				or child is Camera3D or child is AudioStreamPlayer:
			node.remove_child(child)
			child.free()
			continue
		_strip(child)
	var script: Script = node.get_script()
	if script != null and script.resource_path not in KEEP_SCRIPTS:
		node.set_script(null)
	for group in node.get_groups():
		node.remove_from_group(group)
	if node is CSGShape3D:
		(node as CSGShape3D).use_collision = false
	elif node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
