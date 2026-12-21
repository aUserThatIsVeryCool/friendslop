class_name Stairs
extends Node3D
## The stairs inside the tower, built from Layout.STAIRS when the level loads (so the rules, the
## creatures and the looks all agree on where they are):
##  - the long iron spiral stair that winds three times around the open well up to the watch room,
##    and the short one from the watch room up into the lantern,
##  - painted iron steps with a smooth slope underneath, so walking up never snags,
##  - a wall that closes off the space under the bottom of each stair,
##  - a railing with a baluster on every step along the open side, and a handrail on the wall,
##  - the hole each stair needs in the floor above it, with a railing around it.

const STEP_RISE := 0.19
## Pieces per degree of stair for the walking surface and the rails (more = smoother curve).
const SEGMENTS_PER_DEGREE := 0.2
const RAIL_HEIGHT := 0.95
## The railing on the open side stops you a little higher than it looks, so nobody tumbles
## down the well by accident.
const RAIL_BLOCK_HEIGHT := 1.25
## The floors (CSG) that get a stairwell cut into them, one per stair: the floor at the top of that stair.
const FLOOR_PATHS := [NodePath("../WatchFloor"), NodePath("../Gallery")]
## Where you step off at the top, the railings stop.
const ARRIVAL_DEGREES := 28.0
## Strips across the stair for the walking surface (see _build_stair).
const WALK_STRIPS := 5

var _steps := SurfaceTool.new()
var _plaster := SurfaceTool.new()
var _iron := SurfaceTool.new()
var _faces := PackedVector3Array()


func _ready() -> void:
	for tool: SurfaceTool in [_steps, _plaster, _iron]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in Layout.STAIRS.size():
		_build_stair(i)
		_build_stairwell(i)

	var mesh := ArrayMesh.new()
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.09, 0.1, 0.1)
	iron.metallic = 0.6
	iron.roughness = 0.45
	var parts := [[_steps, _material("green_metal_rust", 0.6, Color(0.3, 0.34, 0.32), 0.5)],
		[_plaster, _material("plastered_stone_wall", 0.45, Color(0.95, 0.93, 0.88))], [_iron, iron]]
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
	var width: float = stair[4]
	var low_t := Layout.stair_low_t(i)
	var rail_from := 0.6 / rise  # the railing starts where a fall would hurt
	var rail_to := 1.0 - ARRIVAL_DEGREES / span
	var segments := maxi(ceili(span * SEGMENTS_PER_DEGREE), 12)
	var up := Vector3.UP * RAIL_HEIGHT
	var block := Vector3.UP * RAIL_BLOCK_HEIGHT

	for k in segments:
		var t0 := float(k) / segments
		var t1 := float(k + 1) / segments
		var in0 := Layout.stair_point(i, t0, 0.0)
		var in1 := Layout.stair_point(i, t1, 0.0)
		# The walking surface (a smooth slope under the steps), in strips across the stair: a spiral
		# is steeper on the inside, and one wide quad would tilt its triangles too much.
		for strip in WALK_STRIPS:
			var a := float(strip) / WALK_STRIPS
			var b := float(strip + 1) / WALK_STRIPS
			_collide_quad(Layout.stair_point(i, t0, a), Layout.stair_point(i, t0, b),
				Layout.stair_point(i, t1, b), Layout.stair_point(i, t1, a))
		# Under the low part: a wall down to the floor (no crawling under the stairs).
		if t0 < low_t:
			_collide_quad(Vector3(in0.x, floor_y, in0.z), in0, in1, Vector3(in1.x, floor_y, in1.z))
			var middle := (in0 + in1) * 0.5
			var height := middle.y - floor_y
			if height > 0.05:
				var outward := Vector3(middle.x, 0, middle.z).normalized() * 0.07
				_segment_box(_plaster, Vector3(in0.x, 0, in0.z), Vector3(in1.x, 0, in1.z),
					Vector3(middle.x, floor_y + height * 0.5, middle.z) + outward, Vector2(0.14, height))
		# The railing along the open side: the top rail, and a strip along the bottom.
		if t0 >= rail_from and t1 <= rail_to:
			_collide_quad(in0, in0 + block, in1 + block, in1)
			_segment_box(_iron, in0 + up, in1 + up, (in0 + in1) * 0.5 + up, Vector2(0.06, 0.05))
			_segment_box(_iron, in0 + up * 0.12, in1 + up * 0.12, (in0 + in1) * 0.5 + up * 0.12, Vector2(0.025, 0.025))
		# The handrail on the wall, on little brackets.
		if t0 >= 0.04 and t1 <= 0.98:
			var wall0 := Layout.stair_point(i, t0, 1.0).lerp(in0, 0.07) + up * 0.95
			var wall1 := Layout.stair_point(i, t1, 1.0).lerp(in1, 0.07) + up * 0.95
			_segment_box(_iron, wall0, wall1, (wall0 + wall1) * 0.5, Vector2(0.045, 0.045))
			if k % 6 == 0:
				var foot := Layout.stair_point(i, t0, 1.0) + up * 0.95
				_segment_box(_iron, foot, wall0, (foot + wall0) * 0.5, Vector2(0.03, 0.03))
		# The stringer: an iron beam along the open edge.
		_segment_box(_iron, in0, in1, (in0 + in1) * 0.5 + Vector3.DOWN * 0.13, Vector2(0.05, 0.3))

	# The steps: an iron tread and a riser each, and a baluster on the open side.
	var steps := maxi(roundi(rise / STEP_RISE), 1)
	var step_height := rise / steps
	for k in steps:
		var t := (k + 0.5) / steps
		var angle: float = lerpf(stair[0], stair[1], t)
		var top := lerpf(stair[2], stair[3], t)
		var radius := Layout.flat_distance(Layout.stair_point(i, t, 0.5))
		var depth := deg_to_rad(span / steps) * radius * 1.06
		var turn := Basis(Vector3.UP, deg_to_rad(angle))
		_box(_steps, Transform3D(turn, Layout.polar(angle, radius, top - 0.03)), Vector3(depth, 0.06, width))
		# A lip on the front edge of each tread.
		var front: float = lerpf(stair[0], stair[1], float(k) / steps)
		_box(_steps, Transform3D(Basis(Vector3.UP, deg_to_rad(front)), Layout.polar(front, radius, top - 0.02)),
			Vector3(0.04, 0.08, width))
		var bottom := maxf(top - step_height, floor_y)
		if top - bottom > 0.02:
			_box(_steps, Transform3D(Basis(Vector3.UP, deg_to_rad(front)), Layout.polar(front, radius, (top + bottom) * 0.5)),
				Vector3(0.03, top - bottom, width))
		var post_t := float(k) / steps
		if post_t >= rail_from and post_t <= rail_to:
			var foot := Layout.stair_point(i, post_t, 0.03)
			_box(_iron, Transform3D(Basis.IDENTITY, foot + up * 0.5), Vector3(0.03, RAIL_HEIGHT, 0.03))


## The hole in the floor above stair i, with a railing around it (open where you step off).
func _build_stairwell(i: int) -> void:
	var stair: Array = Layout.STAIRS[i]
	var span: float = stair[1] - stair[0]
	var top: float = stair[3]
	var open_t := Layout.stair_opening_t(i)
	var outer := Layout.inner_radius(top) + 0.5
	if top >= Layout.TOWER_TOP_Y - 0.1:
		outer = Layout.GLASS_RADIUS - 0.01  # the lantern: don't cut the gallery outside the glass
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
	var block := Vector3.UP * RAIL_BLOCK_HEIGHT
	var rail_to := 1.0 - ARRIVAL_DEGREES / span
	var pieces := 16
	for k in pieces:
		var t0 := lerpf(open_t, rail_to, float(k) / pieces)
		var t1 := lerpf(open_t, rail_to, float(k + 1) / pieces)
		var p0 := _edge_point(i, t0, -0.04, top)
		var p1 := _edge_point(i, t1, -0.04, top)
		_collide_quad(p0, p0 + block, p1 + block, p1)
		_segment_box(_iron, p0 + up, p1 + up, (p0 + p1) * 0.5 + up, Vector2(0.06, 0.05))
		_segment_box(_iron, p0 + up * 0.12, p1 + up * 0.12, (p0 + p1) * 0.5 + up * 0.12, Vector2(0.025, 0.025))
		for j in 3:
			var post := p0.lerp(p1, j / 3.0)
			_box(_iron, Transform3D(Basis.IDENTITY, post + up * 0.5), Vector3(0.03, RAIL_HEIGHT, 0.03))
	var last := _edge_point(i, rail_to, -0.04, top)
	_box(_iron, Transform3D(Basis.IDENTITY, last + up * 0.5), Vector3(0.05, RAIL_HEIGHT, 0.05))
	var corner := _edge_point(i, open_t, -0.04, top)
	var wall := Layout.polar(lerpf(stair[0], stair[1], open_t), outer - 0.02, top)
	if top >= Layout.TOWER_TOP_Y - 0.1:
		wall = Layout.polar(lerpf(stair[0], stair[1], open_t), Layout.GLASS_RADIUS - 0.1, top)
	_collide_quad(corner, corner + block, wall + block, wall)
	_segment_box(_iron, corner + up, wall + up, (corner + wall) * 0.5 + up, Vector2(0.06, 0.05))
	_segment_box(_iron, corner + up * 0.5, wall + up * 0.5, (corner + wall) * 0.5 + up * 0.5, Vector2(0.03, 0.03))
	_box(_iron, Transform3D(Basis.IDENTITY, corner + up * 0.5), Vector3(0.05, RAIL_HEIGHT, 0.05))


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


static func _material(texture: String, uv_scale: float, tint: Color, metal := 0.0) -> ORMMaterial3D:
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
	material.metallic = metal
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
