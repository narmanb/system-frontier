class_name Stage
extends RefCounted
## Light rig and camera framing shared by every 3D screen.

const FOV := 32.0
const PITCH := 61.0          ## degrees below the horizon
const VIEW_H := 15.0         ## view units visible vertically at the flight plane when zoom = 1


static func light(parent: Node3D, biome: Dictionary) -> Dictionary:
	var sun := DirectionalLight3D.new()
	var d: Array = biome["sun_dir"]
	var dir := Vector3(-d[0], d[1], -d[2]).normalized()
	sun.basis = Basis.looking_at(dir, Vector3.UP)
	sun.light_color = Color(str(biome["sun"]))
	sun.light_energy = float(biome["sun_energy"]) * 0.74
	sun.shadow_enabled = Recorder.safe < 2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 52.0
	sun.directional_shadow_fade_start = 1.0
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 7.0
	sun.shadow_blur = 1.0
	parent.add_child(sun)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(str(biome["haze"]))
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(str(biome["ambient"]))
	e.ambient_light_energy = float(biome["ambient_energy"]) * 0.52
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = e
	parent.add_child(we)
	return {"sun": sun, "env": e}


static func distance(zoom := 1.0) -> float:
	return VIEW_H * zoom / (2.0 * tan(deg_to_rad(FOV * 0.5)))


## How far shadows must reach to cover the deepest sheet at the top edge of the picture.
static func shade(zoom: float) -> float:
	var steep := deg_to_rad(PITCH - FOV * 0.5)
	return (distance(zoom) * sin(deg_to_rad(PITCH)) + 11.8) / sin(steep) * cos(deg_to_rad(FOV * 0.5))


static func frame(cam: Camera3D, focus: Vector3, zoom := 1.0) -> void:
	cam.fov = FOV
	cam.near = 1.0
	cam.far = 90.0
	var back := Vector3(0, sin(deg_to_rad(PITCH)), cos(deg_to_rad(PITCH)))
	cam.position = focus + back * distance(zoom)
	cam.look_at(focus, Vector3.UP)
