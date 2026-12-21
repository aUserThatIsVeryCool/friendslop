extends Node
## One look for the whole world, so the buildings and props match the plush keepers.
##
## The photo-scanned textures (Poly Haven) look great on their own, but next to soft toys they
## look like a different game. Every textured material that enters the scene tree is swapped for
## the shared toy shader (shaders/toy.gdshaderinc): the texture's colors, strongly blurred, a matte
## finish and a soft rim of light. Shader materials (the plush, sea, beam, terrain and stripes),
## see-through, unshaded and billboard materials stay as they are, and so does any node with the
## meta "toy_keep". Plain colored materials stay too: they already fit, and some scripts change them
## while the game runs (lamp bulb, eel eyes, crew board paint).

const SHADER_BACK := preload("res://shaders/toy.gdshader")
const SHADER_DOUBLE := preload("res://shaders/toy_double.gdshader")
const SHADER_CUTOUT := preload("res://shaders/toy_cutout.gdshader")
## How the texture is softened (see toy.gdshaderinc): soft size, detail size, detail strength and
## contrast. Tiling surfaces (walls, floors, planks) become nearly flat paint with a faint pattern.
## Models keep their color areas (a texture atlas holds many parts), just without the fine grain.
const TILING_LOOK := [8.0, 64.0, 0.5, 0.45]
const MODEL_LOOK := [48.0, 256.0, 0.45, 0.9]

## Original material -> its toy version (or itself, when it stays as it is).
var _converted := {}
var _pending: Array = []


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is MeshInstance3D or node is CSGPrimitive3D:
		# Wait until the end of the frame, so scripts that set materials in _ready() are done.
		if _pending.is_empty():
			_flush.call_deferred()
		_pending.append(node)


func _flush() -> void:
	var nodes := _pending
	_pending = []
	for node: Variant in nodes:
		if is_instance_valid(node):
			restyle(node as Node)


## Gives one mesh or CSG shape the toy look.
func restyle(node: Node) -> void:
	if node.has_meta("toy_keep"):
		return
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.material_override != null:
			mesh_instance.material_override = toy_material(mesh_instance.material_override)
			return
		if mesh_instance.mesh == null:
			return
		for i in mesh_instance.mesh.get_surface_count():
			var source := mesh_instance.get_surface_override_material(i)
			if source == null:
				source = mesh_instance.mesh.surface_get_material(i)
			if source == null:
				continue
			var toy := toy_material(source)
			if toy != source:
				mesh_instance.set_surface_override_material(i, toy)
	elif node is CSGPrimitive3D:
		var shape := node as CSGPrimitive3D
		if shape.material != null:
			var toy := toy_material(shape.material)
			if toy != shape.material:
				shape.material = toy


## The toy version of a material (made once and shared), or the material itself if it stays.
func toy_material(source: Material) -> Material:
	if _converted.has(source):
		return _converted[source]
	var result := _make(source)
	_converted[source] = result
	_converted[result] = result
	return result


static func _make(source: Material) -> Material:
	var base := source as BaseMaterial3D
	if base == null or base.albedo_texture == null:
		return source
	if base.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return source
	if base.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		return source
	if base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA \
			or base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
		return source
	var cutout := base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR \
		or base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	var toy := ShaderMaterial.new()
	toy.resource_name = base.resource_name
	if cutout:
		toy.shader = SHADER_CUTOUT
		toy.set_shader_parameter("alpha_scissor", base.alpha_scissor_threshold)
	elif base.cull_mode == BaseMaterial3D.CULL_DISABLED:
		toy.shader = SHADER_DOUBLE
	else:
		toy.shader = SHADER_BACK
	toy.set_shader_parameter("albedo", base.albedo_color)
	toy.set_shader_parameter("albedo_texture", base.albedo_texture)
	toy.set_shader_parameter("use_texture", true)
	toy.set_shader_parameter("use_vertex_color", base.vertex_color_use_as_albedo)
	toy.set_shader_parameter("uv_scale", base.uv1_scale)
	toy.set_shader_parameter("uv_offset", base.uv1_offset)
	toy.set_shader_parameter("triplanar", base.uv1_triplanar)
	toy.set_shader_parameter("world_triplanar", base.uv1_world_triplanar)
	toy.set_shader_parameter("triplanar_sharpness", base.uv1_triplanar_sharpness)
	var look: Array = TILING_LOOK if base.uv1_triplanar else MODEL_LOOK
	toy.set_shader_parameter("soft_texels", look[0])
	toy.set_shader_parameter("detail_texels", look[1])
	toy.set_shader_parameter("detail_strength", look[2])
	toy.set_shader_parameter("contrast", look[3])
	toy.set_shader_parameter("metallic", base.metallic * 0.4)
	toy.set_shader_parameter("roughness", 0.8 - 0.2 * base.metallic)
	if base.emission_enabled:
		toy.set_shader_parameter("emission", base.emission)
		toy.set_shader_parameter("emission_energy", base.emission_energy_multiplier)
	if base.rim_enabled:
		toy.set_shader_parameter("rim", maxf(base.rim, 0.35))
	return toy
