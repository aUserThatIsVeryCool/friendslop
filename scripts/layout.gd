class_name Layout
extends RefCounted
## Where things are on the island. Used by the rules, the creatures and floating props.
## If you move things around in game.tscn, update these numbers too.

const ISLAND_RADIUS := 14.0
const GROUND_Y := 2.5
const TOWER_TOP_Y := 11.5
const TOWER_RADIUS_BOTTOM := 3.6
const TOWER_RADIUS_TOP := 2.8
const GALLERY_RADIUS := 4.0
const GLASS_RADIUS := 2.5
const LAMP_POS := Vector3(0, 12.6, 0)
const HORN_POS := Vector3(0, 7.7, -2.0)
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
## The generator (it turns the lamp's lens) on the ground floor, and the rain barrel by the door.
const GENERATOR_POS := Vector3(2.15, 2.5, 1.35)
const RAIN_BARREL_POS := Vector3(2.2, 2.5, 3.5)


static func flat_distance(pos: Vector3) -> float:
	return Vector2(pos.x, pos.z).length()


## Outer radius of the (slightly tapered) tower at a height.
static func tower_radius(y: float) -> float:
	return lerpf(TOWER_RADIUS_BOTTOM, TOWER_RADIUS_TOP, clampf((y - GROUND_Y) / (TOWER_TOP_Y - GROUND_Y), 0.0, 1.0))


static func in_cove(pos: Vector3) -> bool:
	return absf(pos.x) < COVE_HALF_WIDTH and pos.z > COVE_START_Z


## Height of the cove ramp (it slopes from the island down into the sea).
static func cove_ramp_y(z: float) -> float:
	return clampf(GROUND_Y - (z - COVE_START_Z) * 0.4, -1.5, GROUND_Y)


## True when a point is above the flat top of the island rock.
static func is_on_island(pos: Vector3) -> bool:
	return flat_distance(pos) <= ISLAND_RADIUS and not in_cove(pos)


## Height of the ground (rock or cove ramp) below a point, or -INF over open water.
static func ground_y(pos: Vector3) -> float:
	if in_cove(pos):
		return cove_ramp_y(pos.z)
	if flat_distance(pos) <= ISLAND_RADIUS:
		return GROUND_Y
	return -INF


## Inside the tower or the lamp room: no wind or rain.
static func is_sheltered(pos: Vector3) -> bool:
	var r := flat_distance(pos)
	if pos.y < TOWER_TOP_Y - 0.2:
		return pos.y > GROUND_Y - 0.5 and r < tower_radius(pos.y) - 0.2
	return r < GLASS_RADIUS - 0.1 and pos.y < TOWER_TOP_Y + 2.6


## The sea current: carries floating things around the island and into the cove.
static func current_direction(pos: Vector3) -> Vector3:
	var flat := Vector3(pos.x, 0, pos.z)
	var angle := atan2(pos.x, pos.z)  # 0 = the cove side
	if absf(angle) < deg_to_rad(30.0):
		return (Vector3(COVE_POINT.x, 0, COVE_POINT.z) - flat).normalized()
	var radial := flat.normalized()
	var around := Vector3(-radial.z, 0, radial.x) * signf(angle)
	var keep_distance := radial * clampf((21.0 - flat.length()) * 0.3, -1.0, 1.0)
	return (around + keep_distance).normalized()


static func on_jetty(pos: Vector3) -> bool:
	return absf(pos.x - JETTY_CENTER.x) < JETTY_HALF_SIZE.x + 0.3 and absf(pos.z - JETTY_CENTER.z) < JETTY_HALF_SIZE.y + 0.3 \
		and pos.y > JETTY_Y - 0.6


## "north-east" etc. (north = away from the cove).
static func compass(pos: Vector3) -> String:
	var names := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	var angle := atan2(pos.x, -pos.z)  # 0 = north (-Z), clockwise
	return names[posmod(roundi(angle / (TAU / 8.0)), 8)]
