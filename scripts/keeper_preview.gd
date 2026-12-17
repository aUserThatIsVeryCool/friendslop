extends Node3D
## The keeper next to the name field in the main menu: the plush in your raincoat color, with
## its fisherman's hat and lantern, swaying gently and waving when you pick a new color.
## It lives in its own little 3D world inside a SubViewport (see tools/make_ui.py), so the
## island behind the menu doesn't light it.

const SKIN := preload("res://assets/characters/godot_plush/godot_plush_skin.tscn")
const HAT_MODEL := "res://assets/models/fishermans_hat/fishermans_hat_1k.gltf"
const LANTERN_MODEL := "res://assets/models/wooden_lantern_01/wooden_lantern_01_1k.gltf"

var _skin: GodotPlushSkin
var _time := 0.0
var _last_wave := -10.0
var _color := Color.WHITE


func _ready() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.6, 0.78)
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = environment
	add_child(world)
	var camera := Camera3D.new()
	camera.fov = 30.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.0, 3.3), Vector3(0.0, 0.78, 0.0))
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.86, 0.66)
	key.light_energy = 1.3
	key.rotation_degrees = Vector3(-30.0, 35.0, 0.0)
	add_child(key)
	var rim := DirectionalLight3D.new()  # cool moonlight from behind, for a bright edge
	rim.light_color = Color(0.55, 0.7, 1.0)
	rim.light_energy = 1.6
	rim.rotation_degrees = Vector3(-20.0, 200.0, 0.0)
	add_child(rim)
	_skin = SKIN.instantiate()
	add_child(_skin)
	var skeleton: Skeleton3D = _skin.get_node("GodotPlushModel/Rig/Skeleton3D")
	var hat := _attach_to_bone(skeleton, "DEF-head", HAT_MODEL, Vector3(0.0, 1.5, -0.02), 1.9)
	hat.rotation_degrees.x = -8.0
	_attach_to_bone(skeleton, "DEF-hand.R", LANTERN_MODEL, Vector3(-0.66, 0.36, 0.26), 0.55)
	set_color(Network.player_color)


## Shows the keeper in a new color (and waves, at most every couple of seconds).
func set_color(color: Color) -> void:
	if color == _color or _skin == null:
		return
	_color = color
	_skin.set_body_tint(color)
	if _time - _last_wave > 2.0:
		_last_wave = _time
		_skin.animation_tree.set("parameters/WaveOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _process(delta: float) -> void:
	_time += delta
	if _skin != null:
		_skin.rotation.y = sin(_time * 0.5) * 0.45


## Same as the keepers in the game (player.gd): a model that follows a bone.
func _attach_to_bone(skeleton: Skeleton3D, bone: String, path: String, model_pos: Vector3, model_scale: float) -> Node3D:
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone
	skeleton.add_child(attachment)
	var holder := Node3D.new()
	attachment.add_child(holder)
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone(bone))
	holder.transform = rest.affine_inverse() * Transform3D(Basis.IDENTITY, model_pos)
	var model: Node3D = (load(path) as PackedScene).instantiate()
	model.scale = Vector3.ONE * model_scale
	holder.add_child(model)
	return model
