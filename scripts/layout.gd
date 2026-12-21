class_name Layout
extends RefCounted
## Where things are on the island. Used by the rules, the creatures and floating props.
## If you move things around in game.tscn, update these numbers too.

## The island reaches out this far at most. Its shore is irregular (see shore_radius()):
## it curves in around the cove and the jetty, and the land rises into hills (see ground_y()).
const ISLAND_RADIUS := 23.5
const GROUND_Y := 2.5
## The tower, like a real one: a slender, tapered stone column with thick walls. Inside, one iron
## spiral stair winds up around an open well (the clockwork's weight hangs down it) to the
## watch room. From there a short stair leads up into the lantern: a 12-sided iron and glass
## room with the lens, a dome on top, and the gallery (the balcony) around it.
## Angles in this file: 0 = the door side (+Z), 90 = +X.
const WATCH_ROOM_Y := 23.5
## The lantern floor and the gallery deck.
const TOWER_TOP_Y := 26.5
const FLOORS := [GROUND_Y, WATCH_ROOM_Y]
const TOWER_RADIUS_BOTTOM := 3.8
const TOWER_RADIUS_TOP := 2.9
## The wall is thicker at the bottom.
const WALL_BOTTOM := 0.6
const WALL_TOP := 0.5
const FLOOR_THICKNESS := 0.25
## The stone base course around the foot of the tower.
const PLINTH_RADIUS := 4.15
## The lantern: the glass (12 flat panes, this is the distance to their middle), the gallery around it,
## the top of the glass, and the lens in the middle.
const GLASS_RADIUS := 2.4
const GALLERY_RADIUS := 3.8
const LANTERN_TOP_Y := 30.0
const LAMP_POS := Vector3(0, 28.3, 0)
const LENS_RADIUS := 0.75
## The clockwork (it turns the lens) stands in the middle of the watch room.
const CLOCKWORK_POS := Vector3(0, WATCH_ROOM_Y, 0)
## Stairs: [from angle, to angle (degrees, can be more than one turn), bottom y, top y, width].
## The spiral stair turns three times on its way up the tower; the short one goes up into the lantern.
const STAIRS := [[40.0, 1120.0, GROUND_Y, WATCH_ROOM_Y, 1.35], [65.0, 215.0, WATCH_ROOM_Y, TOWER_TOP_Y, 1.15]]
## Room to walk under a stair (the floor above has a hole where the stair is higher than this).
const HEADROOM := 2.05
## The keeper's cottage (oil store, salvage, bunks) and the fog signal house (the fog horn) next to
## the tower: [center (x, z), half size (x, z)]. The land under them is flat.
const COTTAGE_CENTER := Vector2(-9.0, 3.0)
const COTTAGE_HALF := Vector2(3.0, 4.5)
const FOG_HOUSE_CENTER := Vector2(10.5, 1.5)
const FOG_HOUSE_HALF := Vector2(1.8, 2.0)
const BUILDINGS := [[COTTAGE_CENTER, COTTAGE_HALF], [FOG_HOUSE_CENTER, FOG_HOUSE_HALF]]
const BUILDING_WALL := 0.3
const BUILDING_HEIGHT := 3.0
## The fog horn machine inside the fog signal house (its trumpets point out to sea).
const HORN_POS := Vector3(11.3, 3.4, 1.5)
## Where keepers wake up: the middle of the cottage.
## Where keepers appear: two short rows in the cottage, in front of the crew board (west half,
## so the way from the oil store to the door stays free).
const SPAWN_POS := Vector3(-9.55, GROUND_Y, 2.0)
## The keeper's logbook on the cottage table (sign it to start the night) and the crew board above it.
const LOGBOOK_POS := Vector3(-10.6, GROUND_Y + 0.8, 2.68)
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
## The rain barrels by the tower door.
const RAIN_BARREL_POS := Vector3(1.8, 2.5, 5.48)


static func flat_distance(pos: Vector3) -> float:
	return Vector2(pos.x, pos.z).length()


## Outer radius of the tapered tower at a height.
static func tower_radius(y: float) -> float:
	return lerpf(TOWER_RADIUS_BOTTOM, TOWER_RADIUS_TOP, _tower_t(y))


## Radius of the inside of the wall at a height (the wall gets thinner toward the top).
static func inner_radius(y: float) -> float:
	return tower_radius(y) - lerpf(WALL_BOTTOM, WALL_TOP, _tower_t(y))


static func _tower_t(y: float) -> float:
	return clampf((y - GROUND_Y) / (TOWER_TOP_Y - GROUND_Y), 0.0, 1.0)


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
	return polar(lerpf(stair[0], stair[1], t), outer - float(stair[4]) * (1.0 - across), y)


## Up to here (0..1) stair i is too low to walk under: it is closed off underneath.
static func stair_low_t(i: int) -> float:
	var stair: Array = STAIRS[i]
	return (FLOOR_THICKNESS + HEADROOM) / (stair[3] - stair[2])


## From here on (0..1) stair i passes through the floor above it: that floor has a hole.
static func stair_opening_t(i: int) -> float:
	var stair: Array = STAIRS[i]
	return 1.0 - (FLOOR_THICKNESS + HEADROOM) / (stair[3] - stair[2])


## Can you stand on this spot of the floor at floor_y? (Inside the walls, not in a stairwell,
## not where a stair is too low to stand under, not in the clockwork.)
static func is_open_floor(pos: Vector3, floor_y: float) -> bool:
	var r := flat_distance(pos)
	if r > inner_radius(floor_y) - 0.35:
		return false
	if absf(floor_y - WATCH_ROOM_Y) < 0.1 and r < 0.75:
		return false  # the clockwork
	var angle := angle_of(pos)
	for i in STAIRS.size():
		var stair: Array = STAIRS[i]
		var span: float = stair[1] - stair[0]
		if absf(stair[2] - floor_y) < 0.1:
			# The bottom of the stair (measured from where it starts).
			var t := fposmod(angle - stair[0], 360.0) / span
			if t < stair_low_t(i) + 0.4 / (stair[3] - stair[2]) and r > flat_distance(stair_point(i, t, 0.0)) - 0.15:
				return false  # the stair is too low to stand under here
		if absf(stair[3] - floor_y) < 0.1:
			# The top of the stair (measured back from where it ends).
			var t := 1.0 - fposmod(stair[1] - angle, 360.0) / span
			if t > stair_opening_t(i) - 0.02 and r > flat_distance(stair_point(i, t, 0.0)) - 0.15:
				return false  # the stairwell
	return true


# --- The keeper's cottage and the fog signal house -------------------------------------------------------

## Is the point (seen from above) on a building's footprint, or within margin of it?
static func on_building(pos: Vector3, margin := 0.0) -> bool:
	return building_distance(pos.x, pos.z) <= margin

## Is the point inside one of the buildings (between the walls, below the roof)?
static func in_building(pos: Vector3, margin := 0.0) -> bool:
	if pos.y < GROUND_Y - 0.5 or pos.y > GROUND_Y + BUILDING_HEIGHT + 0.2:
		return false
	for building: Array in BUILDINGS:
		var center: Vector2 = building[0]
		var half: Vector2 = building[1]
		if absf(pos.x - center.x) < half.x - BUILDING_WALL + margin and absf(pos.z - center.y) < half.y - BUILDING_WALL + margin:
			return true
	return false


## How far a point is from a building's footprint (0 inside it). Used to keep the land flat there.
static func building_distance(x: float, z: float) -> float:
	var best := INF
	for building: Array in BUILDINGS:
		var center: Vector2 = building[0]
		var half: Vector2 = building[1]
		var outside := Vector2(maxf(absf(x - center.x) - half.x, 0.0), maxf(absf(z - center.y) - half.y, 0.0))
		best = minf(best, outside.length())
	return best


## Creatures walk straight in from the sea toward the tower. This moves a direction (radians,
## 0 = the cove side) out of the way of the buildings, so nothing walks through their walls.
static func clear_approach(angle: float) -> float:
	var a := wrapf(angle, -PI, PI)
	for building: Array in BUILDINGS:
		var center: Vector2 = building[0]
		var half: Vector2 = building[1]
		var middle := atan2(center.x, center.y)
		var low := 0.0
		var high := 0.0
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
			var point := center + half * corner
			var corner_off := angle_difference(middle, atan2(point.x, point.y))
			low = minf(low, corner_off)
			high = maxf(high, corner_off)
		var margin := deg_to_rad(9.0)
		var off := angle_difference(middle, a)
		if off > low - margin and off < high + margin:
			a = middle + (low - margin if off - low < high - off else high + margin)
	return wrapf(a, -PI, PI)


## One swimming step for a creature heading in to the shore along its approach angle (radians).
## If it is off to the side of that line (say it fell in next to a building), it first swims out
## and around, clear of the shore, instead of cutting across the island. Returns the new position
## (y unchanged); it has arrived once arrived_at_shore() says so.
static func swim_step(pos: Vector3, approach_angle: float, target_radius: float, step: float) -> Vector3:
	var angle := atan2(pos.x, pos.z)
	var radius := flat_distance(pos)
	var off := angle_difference(angle, approach_angle)
	if absf(off) < 0.001:
		radius -= minf(step, maxf(radius - target_radius, 0.0))
		angle = approach_angle
	else:
		var safe := 0.0
		for i in 5:
			safe = maxf(safe, shore_radius(angle + off * i / 4.0) + 3.0)
		if radius < safe - 0.05:
			radius = minf(radius + step, safe)
		else:
			angle += signf(off) * minf(absf(off), step / maxf(radius, 1.0))
	return Vector3(sin(angle) * radius, pos.y, cos(angle) * radius)


static func arrived_at_shore(pos: Vector3, approach_angle: float, target_radius: float) -> bool:
	return flat_distance(pos) <= target_radius + 0.05 and absf(angle_difference(atan2(pos.x, pos.z), approach_angle)) < 0.03


## A creature that ended up at pos (after a fall, or dropped by keepers) walks straight in to the
## tower from there. If a building is in the way, it starts from the nearest clear path instead.
## Returns [approach angle (radians), start position].
static func clear_start(pos: Vector3) -> Array:
	var angle := atan2(pos.x, pos.z)
	var tower := Vector3(sin(angle), 0.0, cos(angle)) * TOWER_RADIUS_BOTTOM
	var blocked := false
	for k in 25:
		if on_building(Vector3(pos.x, 0.0, pos.z).lerp(tower, k / 24.0), 0.4):
			blocked = true
			break
	if not blocked:
		return [angle, pos]
	var clear := clear_approach(angle)
	var r := minf(flat_distance(pos), shore_radius(clear) - 0.6)
	var start := Vector3(sin(clear) * r, pos.y, cos(clear) * r)
	var ground := ground_y(start)
	if ground > -INF:
		start.y = ground
	return [clear, start]


static func in_cove(pos: Vector3) -> bool:
	return absf(pos.x) < COVE_HALF_WIDTH and pos.z > COVE_START_Z


## Height of the cove ramp (it slopes from the island down into the sea). It runs on deep under the
## water, below a swimmer's feet even in the lowest wave trough, so swimmers always meet the slope
## (and walk up it) instead of bumping into the end of the ramp.
const COVE_RAMP_BOTTOM := -3.0
static func cove_ramp_y(z: float) -> float:
	return clampf(GROUND_Y - (z - COVE_START_Z) * 0.4, COVE_RAMP_BOTTOM, GROUND_Y)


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
	var pads := smoothstep(0.8, 3.0, building_distance(x, z))  # flat under (and around) the buildings
	return GROUND_Y + maxf(lift, -0.6) * away * side * pads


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


## Inside the tower, the lantern or a building: no wind or rain.
static func is_sheltered(pos: Vector3) -> bool:
	var r := flat_distance(pos)
	if in_building(pos, 0.1):
		return true
	if pos.y < TOWER_TOP_Y - 0.2:
		return pos.y > GROUND_Y - 0.5 and r < inner_radius(pos.y) + 0.1
	return r < GLASS_RADIUS - 0.1 and pos.y < LANTERN_TOP_Y + 1.0


## Where a rogue wave's water comes in: the tower's ground floor and the buildings.
static func floods(pos: Vector3) -> bool:
	if pos.y < GROUND_Y - 1.0 or pos.y > GROUND_Y + 3.0:
		return false
	return flat_distance(pos) < inner_radius(GROUND_Y) or in_building(pos)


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
