class_name Ocean
extends RefCounted
## The sea. shaders/sea.gdshader uses the same wave formula,
## so floating things bob along with the waves you see.

## 0 = calm, 1 = wild. The game sets this from the storm strength.
static var storm := 0.0
## Added to this computer's clock so every player sees the same waves at the same time
## (the host sends its clock, see game.gd).
static var clock_offset := 0.0
## How deep the ground floor of the tower is flooded after a rogue wave (metres, 0 = dry).
static var flood := 0.0


## This computer's clock (seconds since the game started).
static func local_clock() -> float:
	return Time.get_ticks_msec() / 1000.0


## The shared wave clock.
static func time() -> float:
	return fmod(local_clock() + clock_offset, 3600.0)


static func amplitude() -> float:
	return 0.35 + storm * 0.65


## Height of the water surface at a point.
static func height(x: float, z: float) -> float:
	var t := time()
	var w := sin(x * 0.35 + t * 1.3) * 0.5 + sin(z * 0.27 - t * 1.1) * 0.35 + sin((x + z) * 0.6 + t * 2.1) * 0.15
	return w * amplitude()


## Height of the water at a point, including the flooded ground floor of the tower.
static func surface(pos: Vector3) -> float:
	var sea := height(pos.x, pos.z)
	if flood > 0.0 and pos.y > Layout.GROUND_Y - 1.0 and pos.y < Layout.GROUND_Y + 3.0 \
			and Layout.flat_distance(pos) < Layout.inner_radius(Layout.GROUND_Y):
		return maxf(sea, Layout.GROUND_Y + flood)
	return sea
