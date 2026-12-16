class_name GodotPlushSkin
extends Node3D
## Godot Plush character skin by Tibo (gtibo), MIT license (see LICENSE.md).
## Original: https://github.com/gtibo/Godot-Plush-Character
## Changed for Lighthouse Night: static typing, a body color tint, and ragdoll
## bones that only collide with the world.

signal footstep(intensity: float)
signal waved

@export var ragdoll: bool = false: set = _set_ragdoll

var tilt: float = 0.0: set = _set_tilt
var squash_and_stretch: float = 1.0: set = _set_squash_and_stretch
var bones: Array[PhysicalBone3D] = []
var linear_velocity: Vector3 = Vector3.ZERO

@onready var godot_plush_mesh: MeshInstance3D = $GodotPlushModel/Rig/Skeleton3D/GodotPlushMesh
@onready var physical_bone_simulator_3d: PhysicalBoneSimulator3D = %PhysicalBoneSimulator3D
@onready var animation_tree: AnimationTree = %AnimationTree
@onready var state_machine: AnimationNodeStateMachinePlayback = animation_tree.get("parameters/StateMachine/playback")


func _ready() -> void:
	_find_bones()
	_set_ragdoll(ragdoll)


func _find_bones() -> void:
	for child in physical_bone_simulator_3d.get_children():
		var bone := child as PhysicalBone3D
		if bone:
			# Ragdoll bones are only for looks: they bump into the world (layer 1)
			# but nothing can bump into them, so they never block keepers or props.
			bone.collision_layer = 0
			bone.collision_mask = 1
			bones.push_back(bone)


func _set_ragdoll(value: bool) -> void:
	ragdoll = value
	if not is_inside_tree():
		return
	physical_bone_simulator_3d.active = ragdoll
	animation_tree.active = not ragdoll
	if ragdoll:
		physical_bone_simulator_3d.physical_bones_start_simulation()
		if linear_velocity != Vector3.ZERO:
			for bone in bones:
				bone.linear_velocity = linear_velocity + Vector3(randf(), randf(), randf()) * 2.0 - Vector3.ONE
	else:
		physical_bone_simulator_3d.physical_bones_stop_simulation()


func _set_tilt(value: float) -> void:
	tilt = clampf(value, -1.0, 1.0)
	if animation_tree == null:
		return
	animation_tree.set("parameters/AddTilt/add_amount", absf(tilt))
	animation_tree.set("parameters/TiltAmount/blend_position", tilt)


func set_state(state_name: String) -> void:
	state_machine.travel(state_name)


## Gives the plush its own body color (used for each player's color).
func set_body_tint(color: Color) -> void:
	for i in godot_plush_mesh.get_surface_override_material_count():
		var material := godot_plush_mesh.get_surface_override_material(i) as ShaderMaterial
		if material == null:
			continue
		material = material.duplicate() as ShaderMaterial
		material.set_shader_parameter("body_tint", color)
		material.set_shader_parameter("tint_amount", 1.0)
		godot_plush_mesh.set_surface_override_material(i, material)


func wave() -> void:
	waved.emit()
	animation_tree.set("parameters/WaveOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func is_waving() -> bool:
	return animation_tree.get("parameters/WaveOneShot/active")


func _set_squash_and_stretch(value: float) -> void:
	squash_and_stretch = value
	if godot_plush_mesh == null:
		return
	var negative := 1.0 + (1.0 - squash_and_stretch)
	godot_plush_mesh.scale = Vector3(negative, squash_and_stretch, negative)


func emit_footstep(intensity: float = 1.0) -> void:
	footstep.emit(intensity)


func get_ragdoll_global_position() -> Vector3:
	return bones[0].global_position if ragdoll else global_position
