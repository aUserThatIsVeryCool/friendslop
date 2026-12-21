class_name IslandGround
extends Node3D
## The island's ground, built from Layout when the level loads (so the rules, the creatures and the
## looks all agree): a flat yard around the tower, a bluff and a knoll, rocky cliffs down into the sea,
## and the cove's ramp, which runs on under the water so swimmers can walk out.
##
## Everything under the child node "OnGround" is set onto the ground: its y is read as a height above it.

## Rings from the center out to the shore, and slices around the island.
const RINGS := 52
const SEGMENTS := 200
## The cliff below the shore: [how far out (m), how far down (0 = the top, 1 = the sea floor)].
## The last steps carry the sea floor (and, in the cove, the ramp) further out, so the cove's ramp
## reaches its deepest point (Layout.COVE_RAMP_BOTTOM) before it ends.
const CLIFF := [[0.3, 0.2], [0.75, 0.5], [1.5, 0.8], [3.0, 1.0], [6.5, 1.0], [10.0, 1.0]]
const SEA_FLOOR := -6.0

@export var ground_material: Material


func _ready() -> void:
	var rows := RINGS + 1 + CLIFF.size()
	var points := PackedVector3Array()
	for k in SEGMENTS + 1:
		var angle := float(k) / SEGMENTS * TAU
		var direction := Vector2(sin(angle), cos(angle))
		var shore := Layout.shore_radius(angle)
		var top := 0.0
		for j in RINGS + 1:
			var flat := direction * shore * float(j) / RINGS
			top = _height(flat.x, flat.y, Layout.land_height(flat.x, flat.y))
			points.append(Vector3(flat.x, top, flat.y))
		# Rugged cliffs: each slice reaches out a little differently (except in the cove, so its
		# ramp has a straight end).
		var rough := 0.75 + 0.5 * absf(sin(angle * 23.0) * cos(angle * 7.0))
		rough = lerpf(1.0, rough, smoothstep(0.15, 0.3, absf(wrapf(angle, -PI, PI))))
		for step: Array in CLIFF:
			var flat := direction * (shore + float(step[0]) * rough)
			var y := lerpf(top, SEA_FLOOR, step[1])
			points.append(Vector3(flat.x, _height(flat.x, flat.y, y), flat.y))

	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in points:
		tool.add_vertex(point)
	var faces := PackedVector3Array()
	for k in SEGMENTS:
		for j in rows - 1:
			var a := k * rows + j
			var b := (k + 1) * rows + j
			_triangle(tool, faces, points, a, b, b + 1)
			_triangle(tool, faces, points, a, b + 1, a + 1)
	tool.generate_normals()
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = tool.commit()
	visual.material_override = ground_material
	add_child(visual)

	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(collision)
	add_child(body)

	var on_ground := get_node_or_null("OnGround")
	if on_ground != null:
		for child in on_ground.get_children():
			var thing := child as Node3D
			if thing != null:
				var ground := Layout.ground_y(thing.global_position)
				thing.global_position.y += ground if ground > -INF else Layout.GROUND_Y


## The cove channel and its ramp cut through everything else (with a short slope at its sides).
## Under the water the ramp would be a ridge with steep sides, so there it gets gentle, walkable
## sides instead: a swimmer coming in at an angle walks up onto it rather than getting stuck.
func _height(x: float, z: float, other: float) -> float:
	if z <= Layout.COVE_START_Z:
		return other
	var outside := absf(x) - Layout.COVE_HALF_WIDTH  # how far beside the channel
	var ramp := Layout.cove_ramp_y(z)
	var height := lerpf(other, ramp, 1.0 - smoothstep(0.0, 1.0, outside))
	if outside > 0.0:
		height = maxf(height, ramp - outside * 0.5)
	return height


## Adds one triangle, facing up (or outward on the cliffs).
func _triangle(tool: SurfaceTool, faces: PackedVector3Array, points: PackedVector3Array, a: int, b: int, c: int) -> void:
	var pa := points[a]
	var pb := points[b]
	var pc := points[c]
	if (pb - pa).cross(pc - pa).length_squared() < 0.000001:
		return  # squashed flat at the center
	var outward := Vector3(pa.x + pb.x + pc.x, 0.0, pa.z + pb.z + pc.z).normalized() * 0.3 + Vector3.UP
	# Godot treats clockwise triangles as the front; Plane(a, b, c) points out of the front.
	if Plane(pa, pb, pc).normal.dot(outward) < 0.0:
		var swap := b
		b = c
		c = swap
	tool.add_index(a)
	tool.add_index(b)
	tool.add_index(c)
	faces.append(points[a])
	faces.append(points[b])
	faces.append(points[c])
