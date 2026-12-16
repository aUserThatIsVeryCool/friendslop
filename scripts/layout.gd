class_name Layout
extends RefCounted
## Where things are on the island. Used by the rules, the creatures and floating props.
## If you move things around in game.tscn, update these numbers too.

## The island reaches out this far at most. Its shore is irregular (see shore_radius()):
## it curves in around the cove and the jetty, and the land rises into hills (see ground_y()).
const ISLAND_RADIUS := 23.5
const GROUND_Y := 2.5
## Floors: the ground floor (oil, storage, generator), the keepers' room, the watch room (fog horn),
## and on top the lamp room with the gallery around it.
## Each floor is 6.5 m tall, so the tower stands about 26 m over the island (with the lamp room and roof).
const MIDDLE_FLOOR_Y := 9.0
const UPPER_FLOOR_Y := 15.5
const TOWER_TOP_Y := 22.0
const FLOORS := [GROUND_Y, MIDDLE_FLOOR_Y, UPPER_FLOOR_Y]
## The tower is a slightly tapered stone cylinder. Angles in this file: 0 = the door side (+Z), 90 = +X.
const TOWER_RADIUS_BOTTOM := 5.2
const TOWER_RADIUS_TOP := 4.2
const WALL_THICKNESS := 0.3
const FLOOR_THICKNESS := 0.25
const GALLERY_RADIUS := 5.6
const GLASS_RADIUS := 4.0
const LAMP_POS := Vector3(0, 23.1, 0)
const HORN_POS := Vector3(-2.44, 16.2, 2.44)  # by the north-west window of the watch room (angle 315)
## Spiral stairs along the inside wall: [from angle, to angle (degrees), bottom y, top y].
## Ground floor -> keepers' room -> watch room -> lamp room, one turn after another.
const STAIRS := [[25.0, 235.0, GROUND_Y, MIDDLE_FLOOR_Y], [250.0, 435.0, MIDDLE_FLOOR_Y, UPPER_FLOOR_Y],
	[450.0, 655.0, UPPER_FLOOR_Y, TOWER_TOP_Y]]
const STAIR_WIDTH := 1.2
## Room to walk under a stair (the floor above has a hole where the stair is higher than this).
const HEADROOM := 2.05
## The land: flat around the tower and toward the cove, a bluff to the north-west, a knoll to the east.
const BLUFF_CENTER := Vector2(-11.5, -8.0)
const BLUFF_RADIUS := 7.5
const BLUFF_HEIGHT := 3.6
const KNOLL_CENTER := Vector2(13.0, -5.5)
const KNOLL_RADIUS := 5.5
const KNOLL_HEIGHT := 1.8
## Inside this distance from the tower the ground is flat.
const YARD_RADIUS := 8.5
## The cove is a channel on the +Z side where a ramp leads into the sea.
const COVE_HALF_WIDTH := 2.5
const COVE_START_Z := 9.0
const COVE_POINT := Vector3(0, 0, 15.5)
const RESCUE_POINT := Vector3(0, 3.5, 7.5)
## The wooden jetty next to the cove (deck top at JETTY_Y).
const JETTY_CENTER := Vector3(3.4, 2.5, 16.0)
const JETTY_HALF_SIZE := Vector2(0.8, 3.5)
const JETTY_Y := 2.5
## Where the rowboat waits (alongside the jetty, out of the cove's way), and where you step ashore.
const MOORING := Vector3(5.4, 0, 17.5)
const COVE_LANDING := Vector3(0, 1.0, 12.8)
const JETTY_LANDING := Vector3(3.4, 2.6, 18.8)
## The generator (it turns the lamp's lens) under the stairs on the ground floor, and the rain barrel by the door.
const GENERATOR_POS := Vector3(-1.368, 2.5, -3.759)  # angle 200, radius 4.0
const RAIN_BARREL_POS := Vector3(1.8, 2.5, 5.48)


static func flat_distance(pos: Vector3) -> float:
	return Vector2(pos.x, pos.z).length()


## Outer radius of the (slightly tapered) tower at a height.
static func tower_radius(y: float) -> float:
	return lerpf(TOWER_RADIUS_BOTTOM, TOWER_RADIUS_TOP, clampf((y - GROUND_Y) / (TOWER_TOP_Y - GROUND_Y), 0.0, 1.0))


## Radius of the inside of the wall at a height.
static func inner_radius(y: float) -> float:
	return tower_radius(y) - WALL_THICKNESS


## A point at an angle (degrees, 0 = door side) and distance from the tower's center.
static func polar(angle: float, radius: float, y: float) -> Vector3:
	return Vector3(sin(deg_to_rad(angle)) * radius, y, cos(deg_to_rad(angle)) * radius)


## Angle (degrees, 0..360) of a point around the tower.
static func angle_of(pos: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(pos.x, pos.z)), 360.0)


## A point on stair i: t goes from 0 (bottom) to 1 (top), across from 0 (inner edge) to 1 (the wall).
static func stair_point(i: int, t: float, across: float) -> Vector3:
	var stair: Array = STAIRS[i]
	var y := lerpf(stair[2], stair[3], t)
	var outer := inner_radius(y) - 0.02
	return polar(lerpf(stair[0], stair[1], t), outer - STAIR_WIDTH * (1.0 - across), y)


## How far up stair i (0..1) you can walk underneath it. From there on the floor above has a hole.
static func stair_opening_t(i: int) -> float:
	var stair: Array = STAIRS[i]
	return (stair[3] - FLOOR_THICKNESS - HEADROOM - stair[2]) / (stair[3] - stair[2])


## Can you stand on this spot of the floor at floor_y? (Inside the walls, not in a stairwell,
## not where a stair is too low to stand under.)
static func is_open_floor(pos: Vector3, floor_y: float) -> bool:
	var r := flat_distance(pos)
	if r > inner_radius(floor_y) - 0.35:
		return false
	var angle := angle_of(pos)
	for i in STAIRS.size():
		var stair: Array = STAIRS[i]
		var span: float = stair[1] - stair[0]
		var along := fposmod(angle - stair[0], 360.0)
		if along > span + 4.0:
			continue
		var t := clampf(along / span, 0.0, 1.0)
		if r < flat_distance(stair_point(i, t, 0.0)) - 0.15:
			continue  # further in than the stair's inner edge
		if absf(stair[2] - floor_y) < 0.1 and t < stair_opening_t(i) + 0.05:
			return false  # the stair is too low to stand under here
		if absf(stair[3] - floor_y) < 0.1 and t > stair_opening_t(i) - 0.02:
			return false  # the stairwell
	return true


static func in_cove(pos: Vector3) -> bool:
	return absf(pos.x) < COVE_HALF_WIDTH and pos.z > COVE_START_Z


## Height of the cove ramp (it slopes from the island down into the sea).
static func cove_ramp_y(z: float) -> float:
	return clampf(GROUND_Y - (z - COVE_START_Z) * 0.4, -1.5, GROUND_Y)


## True when a point is above the top of the island rock (not over the sea or in the cove).
static func is_on_island(pos: Vector3) -> bool:
	return flat_distance(pos) <= shore_radius(atan2(pos.x, pos.z)) and not in_cove(pos)


## How far the shore is from the tower's center in a direction (angle in radians, 0 = the cove side,
## like the creatures' approach_angle). The coast curves in to a bay around the cove and the jetty.
static func shore_radius(angle: float) -> float:
	var a := wrapf(angle, -PI, PI)
	var bay := exp(-pow(a / 0.8, 2.0))
	var wobble := 0.9 * sin(3.0 * a + 0.7) + 0.6 * sin(5.0 * a + 2.1) + 0.35 * sin(9.0 * a + 0.3)
	return 21.3 - 7.0 * bay + wobble * (1.0 - bay)


## The spot just inside the shore in a direction (angle in radians), at ground height:
## where creatures climbing out of the sea step onto the island.
static func shore_point(angle: float, inset: float) -> Vector3:
	var r := shore_radius(angle) - inset
	var point := Vector3(sin(angle) * r, 0.0, cos(angle) * r)
	var y := ground_y(point)
	point.y = y if y > -INF else GROUND_Y
	return point


## Height of the land at a point (ignoring the cove and the shore): flat near the tower, hills further out.
static func land_height(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var lift := _hill(x, z, BLUFF_CENTER, BLUFF_RADIUS, BLUFF_HEIGHT) + _hill(x, z, KNOLL_CENTER, KNOLL_RADIUS, KNOLL_HEIGHT)
	lift += 0.45 * sin(x * 0.43 + 1.0) * cos(z * 0.37 - 0.5) + 0.25 * sin(x * 0.9 - z * 0.7)
	# Flat yard around the tower, and flat toward the cove and the jetty (the +Z side).
	var away := smoothstep(YARD_RADIUS, YARD_RADIUS + 3.0, r)
	var side := smoothstep(deg_to_rad(28.0), deg_to_rad(48.0), absf(atan2(x, z)))
	return GROUND_Y + maxf(lift, -0.6) * away * side


static func _hill(x: float, z: float, center: Vector2, radius: float, height: float) -> float:
	var d := Vector2(x, z).distance_to(center) / radius
	if d >= 1.0:
		return 0.0
	var k := 0.5 + 0.5 * cos(d * PI)
	return height * k * k * (3.0 - 2.0 * k)


## Height of the ground (rock or cove ramp) below a point, or -INF over open water.
static func ground_y(pos: Vector3) -> float:
	if in_cove(pos):
		return cove_ramp_y(pos.z)
	if flat_distance(pos) <= shore_radius(atan2(pos.x, pos.z)):
		return land_height(pos.x, pos.z)
	return -INF


## Inside the tower or the lamp room: no wind or rain.
static func is_sheltered(pos: Vector3) -> bool:
	var r := flat_distance(pos)
	if pos.y < TOWER_TOP_Y - 0.2:
		return pos.y > GROUND_Y - 0.5 and r < inner_radius(pos.y) + 0.1
	return r < GLASS_RADIUS - 0.1 and pos.y < TOWER_TOP_Y + 2.6


## The sea current: carries floating things around the island and into the cove.
static func current_direction(pos: Vector3) -> Vector3:
	var flat := Vector3(pos.x, 0, pos.z)
	var angle := atan2(pos.x, pos.z)  # 0 = the cove side
	if absf(angle) < deg_to_rad(30.0):
		return (Vector3(COVE_POINT.x, 0, COVE_POINT.z) - flat).normalized()
	var radial := flat.normalized()
	var around := Vector3(-radial.z, 0, radial.x) * signf(angle)
	var keep_distance := radial * clampf((shore_radius(angle) + 5.0 - flat.length()) * 0.3, -1.0, 1.0)
	return (around + keep_distance).normalized()


static func on_jetty(pos: Vector3) -> bool:
	return absf(pos.x - JETTY_CENTER.x) < JETTY_HALF_SIZE.x + 0.3 and absf(pos.z - JETTY_CENTER.z) < JETTY_HALF_SIZE.y + 0.3 \
		and pos.y > JETTY_Y - 0.6


## "north-east" etc. (north = away from the cove).
static func compass(pos: Vector3) -> String:
	var names := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	var angle := atan2(pos.x, -pos.z)  # 0 = north (-Z), clockwise
	return names[posmod(roundi(angle / (TAU / 8.0)), 8)]
