class_name Space
extends RefCounted
## Conversions between simulation space (pixels, y down, wrapping) and view space
## (metres-ish units, x/z ground plane, y up). The simulation never uses these.

const PX := 40.0            ## simulation pixels per view unit
const FLIGHT_Y := 0.0       ## altitude of the flight plane
const LAND_BASE := -7.4     ## altitude of the lowest paper sheet
const SHEET := 0.74         ## thickness of one landscape sheet
const SKY_BASE := -21.0     ## altitude of the glowing heart of a deep-space sector
const SKY_SHEET := 1.7      ## distance between two sheets of the light box


static func v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x / PX, y, p.y / PX)


static func v2(v: Vector3) -> Vector2:
	return Vector2(v.x * PX, v.z * PX)


static func len(px: float) -> float:
	return px / PX


## Yaw (radians about +Y) that points a -Z-forward model along simulation heading `a`.
static func yaw(a: float) -> float:
	return -a - PI * 0.5


static func sheet_y(level: float) -> float:
	return LAND_BASE + level * SHEET
