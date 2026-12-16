class_name Stairs
extends Node3D
## The spiral stairs that wind up the inside of the tower wall. Built from Layout.STAIRS when the
## level loads (so the rules, the creatures and the looks all agree on where they are):
##  - wooden steps with a smooth slope underneath, so walking up never snags,
##  - a low wall that closes off the space under the bottom part of each stair,
##  - handrails, and a railing around each stairwell so nobody walks into the hole by accident,
##  - the hole each stair needs in the floor above it.

const STEP_RISE := 0.19
## Pieces per stair for the walking surface and the rails (more = smoother curve).
const SEGMENTS := 72
const RAIL_HEIGHT := 0.95
## The floors (CSG) that get a stairwell cut into them, one per stair: the floor at the top of that stair.
const FLOOR_PATHS := [NodePath("../Floor2"), NodePath("../Floor3"), NodePath("../Gallery")]
## Where you step off at the top, the railings stop.
const ARRIVAL_DEGREES := 28.0

var _wood := SurfaceTool.new()
var _plaster := SurfaceTool.new()
var _iron := SurfaceTool.new()
var _faces := PackedVector3Array()


func _ready() -> void:
	for tool: SurfaceTool in [_wood, _plaster, _iron]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in Layout.STAIRS.size():
		_build_stair(i)
		_build_stairwell(i)

	var mesh := ArrayMesh.new()
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.16, 0.17, 0.18)
	iron.metallic = 0.7
	iron.roughness = 0.5
	var parts := [[_wood, _material("old_planks_02", 0.6, Color(0.78, 0.7, 0.6))],
		[_plaster, _material("plastered_stone_wall", 0.45, Color(0.95, 0.9, 0.82))], [_iron, iron]]
	for part: Array in parts:
		(part[0] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, part[1])
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = mesh
	add_child(visual)

	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(_faces)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(collision)
	add_child(body)


# --- One stair ---------------------------------------------------------------------------------------

func _build_stair(i: int) -> void:
	var stair: Array = Layout.STAIRS[i]
	var span: float = stair[1] - stair[0]
	var floor_y: float = stair[2]
	var rise: float = stair[3] - stair[2]
	var open_t := Layout.stair_opening_t(i)
	var rail_from := 0.6 / rise  # the handrail starts where a fall would hurt
	var rail_to := 1.0 - ARRIVAL_DEGREES / span

	for k in SEGMENTS:
		var t0 := float(k) / SEGMENTS
		var t1 := float(k + 1) / SEGMENTS
		var in0 := Layout.stair_point(i, t0, 0.0)
		var in1 := Layout.stair_point(i, t1, 0.0)
		# The walking surface (a smooth slope under the steps).
		_collide_quad(in0, Layout.stair_point(i, t0, 1.0), Layout.stair_point(i, t1, 1.0), in1)
		# Under the low part: a wall down to the floor (no crawling under the stairs).
		if t0 < open_t + 0.05:
			_collide_quad(Vector3(in0.x, floor_y, in0.z), in0, in1, Vector3(in1.x, floor_y, in1.z))
			var middle := (in0 + in1) * 0.5
			var height := middle.y - floor_y
			if height > 0.05:
				var outward := Vector3(middle.x, 0, middle.z).normalized() * 0.07
				_segment_box(_plaster, Vector3(in0.x, 0, in0.z), Vector3(in1.x, 0, in1.z),
					Vector3(middle.x, floor_y + height * 0.5, middle.z) + outward, Vector2(0.14, height))
		# Handrail.
		if t0 >= rail_from and t1 <= rail_to:
			var up := Vector3.UP * RAIL_HEIGHT
			_collide_quad(in0, in0 + up, in1 + up, in1)
			if k % 2 == 0:
				var far := Layout.stair_point(i, minf(t0 + 2.0 / SEGMENTS, 1.0), 0.0)
				_segment_box(_iron, in0 + up, far + up, (in0 + far) * 0.5 + up, Vector2(0.06, 0.06))
		# The side board (stringer) along the inner edge.
		if k % 2 == 0:
			var far := Layout.stair_point(i, minf(t0 + 2.0 / SEGMENTS, 1.0), 0.0)
			_segment_box(_wood, in0, far, (in0 + far) * 0.5 + Vector3.DOWN * 0.11, Vector2(0.07, 0.32))

	# The steps: a tread and a riser each.
	var steps := maxi(roundi(rise / STEP_RISE), 1)
	var step_height := rise / steps
	for k in steps:
		var t := (k + 0.5) / steps
		var angle: float = lerpf(stair[0], stair[1], t)
		var top := lerpf(stair[2], stair[3], t)
		var radius := Layout.flat_distance(Layout.stair_point(i, t, 0.5))
		var depth := deg_to_rad(span / steps) * radius * 1.06
		var turn := Basis(Vector3.UP, deg_to_rad(angle))
		_box(_wood, Transform3D(turn, Layout.polar(angle, radius, top - 0.035)), Vector3(depth, 0.07, Layout.STAIR_WIDTH))
		var front: float = lerpf(stair[0], stair[1], float(k) / steps)
		var bottom := maxf(top - step_height, floor_y)
		if top - bottom > 0.02:
			_box(_wood, Transform3D(Basis(Vector3.UP, deg_to_rad(front)), Layout.polar(front, radius, (top + bottom) * 0.5)),
				Vector3(0.05, top - bottom, Layout.STAIR_WIDTH))
		# A railing post every other step.
		var post_t := float(k) / steps
		if k % 2 == 0 and post_t >= rail_from and post_t <= rail_to:
			var foot := Layout.stair_point(i, post_t, 0.03)
			_box(_iron, Transform3D(Basis.IDENTITY, foot + Vector3.UP * RAIL_HEIGHT * 0.5), Vector3(0.05, RAIL_HEIGHT, 0.05))


## The hole in the floor above stair i, with a railing around it (open where you step off).
func _build_stairwell(i: int) -> void:
	var stair: Array = Layout.STAIRS[i]
	var span: float = stair[1] - stair[0]
	var top: float = stair[3]
	var open_t := Layout.stair_opening_t(i)
	var outer := Layout.inner_radius(top) + 0.5
	if top >= Layout.TOWER_TOP_Y - 0.1:
		outer = Layout.GLASS_RADIUS - 0.01  # the lamp room: don't cut the gallery outside the glass
	var count := 32
	var points := PackedVector2Array()
	for k in count + 1:
		var a := deg_to_rad(lerpf(stair[0], stair[1], lerpf(open_t, 1.0, float(k) / count)))
		points.append(Vector2(sin(a), cos(a)) * outer)
	for k in range(count, -1, -1):
		var t := lerpf(open_t, 1.0, float(k) / count)
		var a := deg_to_rad(lerpf(stair[0], stair[1], t))
		points.append(Vector2(sin(a), cos(a)) * _edge_radius(i, t))
	var floor_node := get_node_or_null(FLOOR_PATHS[i])
	if floor_node != null:
		var cut := CSGPolygon3D.new()
		cut.name = "Stairwell"
		cut.operation = CSGShape3D.OPERATION_SUBTRACTION
		cut.polygon = points
		cut.depth = 1.2
		cut.rotation_degrees = Vector3(90, 0, 0)  # the polygon lies flat and is pushed up by depth
		cut.position = Vector3(0, top - 0.8, 0)
		floor_node.add_child(cut)

	# Railing: along the inner edge of the hole, and across its far end.
	var up := Vector3.UP * RAIL_HEIGHT
	var rail_to := 1.0 - ARRIVAL_DEGREES / span
	var pieces := 16
	for k in pieces:
		var t0 := lerpf(open_t, rail_to, float(k) / pieces)
		var t1 := lerpf(open_t, rail_to, float(k + 1) / pieces)
		var p0 := _edge_point(i, t0, -0.04, top)
		var p1 := _edge_point(i, t1, -0.04, top)
		_collide_quad(p0, p0 + up, p1 + up, p1)
		_segment_box(_iron, p0 + up, p1 + up, (p0 + p1) * 0.5 + up, Vector2(0.06, 0.06))
		if k % 2 == 0:
			_box(_iron, Transform3D(Basis.IDENTITY, p0 + up * 0.5), Vector3(0.05, RAIL_HEIGHT, 0.05))
	var last := _edge_point(i, rail_to, -0.04, top)
	_box(_iron, Transform3D(Basis.IDENTITY, last + up * 0.5), Vector3(0.05, RAIL_HEIGHT, 0.05))
	var corner := _edge_point(i, open_t, -0.04, top)
	var wall := Layout.polar(lerpf(stair[0], stair[1], open_t), outer - 0.02, top)
	_collide_quad(corner, corner + up, wall + up, wall)
	_segment_box(_iron, corner + up, wall + up, (corner + wall) * 0.5 + up, Vector2(0.06, 0.06))
	_segment_box(_iron, corner + up * 0.5, wall + up * 0.5, (corner + wall) * 0.5 + up * 0.5, Vector2(0.04, 0.04))


func _edge_radius(i: int, t: float) -> float:
	return Layout.flat_distance(Layout.stair_point(i, clampf(t, 0.0, 1.0), 0.0)) - 0.03


func _edge_point(i: int, t: float, inset: float, y: float) -> Vector3:
	var stair: Array = Layout.STAIRS[i]
	return Layout.polar(lerpf(stair[0], stair[1], t), _edge_radius(i, t) + inset, y)


# --- Geometry helpers -----------------------------------------------------------------------------------

## Two triangles of the walking/railing collision.
func _collide_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_faces.append_array(PackedVector3Array([a, b, c, a, c, d]))


## A box stretched between two points (a board, a rail), centered at center. size = (thickness, height).
func _segment_box(tool: SurfaceTool, from: Vector3, to: Vector3, center: Vector3, size: Vector2) -> void:
	var direction := to - from
	if direction.length() < 0.001:
		return
	var turn := Basis.looking_at(direction.normalized(), Vector3.UP if absf(direction.normalized().y) < 0.99 else Vector3.RIGHT)
	_box(tool, Transform3D(turn, center), Vector3(size.x, size.y, direction.length() + 0.01))


func _box(tool: SurfaceTool, xform: Transform3D, size: Vector3) -> void:
	var half := size * 0.5
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = half[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = half[(axis + 2) % 3]
			var center := normal * half[axis]
			var corners: Array[Vector3] = [center - u - v, center + u - v, center + u + v, center - u + v]
			var world_normal := (xform.basis * normal).normalized()
			for index: int in [0, 1, 2, 0, 2, 3]:
				tool.set_normal(world_normal)
				tool.add_vertex(xform * corners[index])


static func _material(texture: String, uv_scale: float, tint: Color) -> ORMMaterial3D:
	var path := "res://assets/textures/%s/%s_%s_1k.jpg"
	var material := ORMMaterial3D.new()
	material.albedo_color = tint
	material.albedo_texture = load(path % [texture, texture, "diff"])
	material.orm_texture = load(path % [texture, texture, "arm"])
	material.normal_enabled = true
	material.normal_texture = load(path % [texture, texture, "nor_gl"])
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * uv_scale
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
