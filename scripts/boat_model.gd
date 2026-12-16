class_name BoatModel
extends RefCounted
## Builds the rowboat's looks from code: a planked wooden hull, seats, two oars and a lantern.
## (The hull is made from cross-sections, like a real boat plan. Textures: Poly Haven, CC0.)

const LENGTH := 4.2
const STATIONS := 14
const SIDE_STEPS := 6
## Half the width, the height of the top edge and the depth of the keel along the boat (bow -> stern).
const HALF_BEAM := [0.04, 0.42, 0.66, 0.76, 0.78, 0.74, 0.6]
const SHEER := [0.58, 0.46, 0.39, 0.36, 0.36, 0.39, 0.45]
const KEEL := [-0.12, -0.27, -0.32, -0.33, -0.32, -0.3, -0.24]
const THICKNESS := 0.045
const PLANKS := "res://assets/textures/old_planks_02/old_planks_02_%s_1k.jpg"
const LANTERN := "res://assets/models/wooden_lantern_01/wooden_lantern_01_1k.gltf"


static func build(root: Node3D, oars: Array[Node3D]) -> void:
	var outside := _wood(Color(0.5, 0.58, 0.66), 0.9)
	var inside := _wood(Color(0.86, 0.74, 0.58), 1.1)
	var trim := _wood(Color(0.42, 0.3, 0.22), 1.4)
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	hull.mesh = _hull_mesh(outside, inside, trim)
	root.add_child(hull)
	# Seats (thwarts) across the boat.
	for z in [-1.15, 0.2, 1.3]:
		var width := _half_beam_at(z) * 2.0 - 0.08
		_box(root, Vector3(width, 0.05, 0.3), Vector3(0, 0.12, z), trim)
	# The floor boards.
	_box(root, Vector3(0.9, 0.03, 3.0), Vector3(0, -0.2, 0.15), inside)
	# Oars, resting in their oarlocks.
	for side in [-1.0, 1.0]:
		var lock := Node3D.new()
		lock.name = "Oar%s" % ("L" if side < 0 else "R")
		lock.position = Vector3(side * 0.74, 0.4, 0.2)
		root.add_child(lock)
		var shaft := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.03
		cylinder.bottom_radius = 0.03
		cylinder.height = 2.5
		cylinder.radial_segments = 8
		cylinder.material = trim
		shaft.mesh = cylinder
		shaft.rotation_degrees = Vector3(0, 0, 90)
		shaft.position = Vector3(side * 0.6, 0, 0)
		lock.add_child(shaft)
		_box(lock, Vector3(0.55, 0.02, 0.17), Vector3(side * 1.65, 0, 0), outside)
		oars.append(lock)
	# A lantern on a pole at the bow, so you can find the boat at night.
	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.025
	pole_mesh.bottom_radius = 0.03
	pole_mesh.height = 0.9
	pole_mesh.material = trim
	pole.mesh = pole_mesh
	pole.position = Vector3(0, 0.75, -1.75)
	root.add_child(pole)
	var lantern := Node3D.new()
	lantern.name = "Lantern"
	lantern.position = Vector3(0, 1.2, -1.75)
	root.add_child(lantern)
	var model: Node3D = (load(LANTERN) as PackedScene).instantiate()
	model.scale = Vector3.ONE * 0.7
	lantern.add_child(model)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1.0, 0.75, 0.42)
	light.light_energy = 1.8
	light.omni_range = 9.0
	light.position = Vector3(0, 0.2, 0)
	lantern.add_child(light)


static func _wood(tint: Color, scale: float) -> ORMMaterial3D:
	var material := ORMMaterial3D.new()
	material.albedo_color = tint
	material.albedo_texture = load(PLANKS % "diff")
	material.orm_texture = load(PLANKS % "arm")
	material.normal_enabled = true
	material.normal_texture = load(PLANKS % "nor_gl")
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * scale
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


static func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	parent.add_child(instance)


static func _profile(values: Array, u: float) -> float:
	var x := clampf(u, 0.0, 1.0) * (values.size() - 1)
	var i := mini(floori(x), values.size() - 2)
	var f := x - i
	f = f * f * (3.0 - 2.0 * f)
	return lerpf(values[i], values[i + 1], f)


static func _half_beam_at(z: float) -> float:
	return _profile(HALF_BEAM, z / LENGTH + 0.5)


## A point on the hull: u = along the boat (0 bow, 1 stern), s = around (-1 left top, 0 keel, 1 right top).
static func _point(u: float, s: float, inset: float) -> Vector3:
	var beam := maxf(_profile(HALF_BEAM, u) - inset, 0.0)
	var top := _profile(SHEER, u)
	var keel := _profile(KEEL, u) + inset
	var a := absf(s)
	var x := beam * sin(a * PI * 0.5) * signf(s)
	var y := keel + (top - keel) * pow(a, 1.7)
	return Vector3(x, y, (u - 0.5) * LENGTH)


static func _hull_mesh(outside: Material, inside: Material, trim: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var steps := SIDE_STEPS * 2
	for pass_index in 2:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var inset := 0.0 if pass_index == 0 else THICKNESS
		for i in STATIONS:
			var u0 := float(i) / STATIONS
			var u1 := float(i + 1) / STATIONS
			for k in steps:
				var s0 := -1.0 + 2.0 * k / steps
				var s1 := -1.0 + 2.0 * (k + 1) / steps
				var a := _point(u0, s0, inset)
				var b := _point(u1, s0, inset)
				var c := _point(u1, s1, inset)
				var d := _point(u0, s1, inset)
				if pass_index == 0:
					_quad(tool, a, b, c, d)
				else:
					_quad(tool, a, d, c, b)
		# The flat back of the boat (the transom).
		for k in steps:
			var p0 := _point(1.0, -1.0 + 2.0 * k / steps, inset)
			var p1 := _point(1.0, -1.0 + 2.0 * (k + 1) / steps, inset)
			var top := Vector3(0, _profile(SHEER, 1.0), LENGTH * 0.5)
			if pass_index == 0:
				tool.add_vertex(p0)
				tool.add_vertex(p1)
				tool.add_vertex(top)
			else:
				tool.add_vertex(p1)
				tool.add_vertex(p0)
				tool.add_vertex(top)
		tool.generate_normals()
		tool.set_material(outside if pass_index == 0 else inside)
		tool.commit(mesh)
	# The top edge (gunwale) joining the outside and the inside.
	var rim := SurfaceTool.new()
	rim.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		for i in STATIONS:
			var u0 := float(i) / STATIONS
			var u1 := float(i + 1) / STATIONS
			var a := _point(u0, side, 0.0) + Vector3.UP * 0.03
			var b := _point(u1, side, 0.0) + Vector3.UP * 0.03
			var c := _point(u1, side, THICKNESS) + Vector3.UP * 0.03
			var d := _point(u0, side, THICKNESS) + Vector3.UP * 0.03
			if side > 0:
				_quad(rim, a, b, c, d)
			else:
				_quad(rim, a, d, c, b)
	rim.generate_normals()
	rim.set_material(trim)
	rim.commit(mesh)
	return mesh


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)
	tool.add_vertex(a)
	tool.add_vertex(c)
	tool.add_vertex(d)
