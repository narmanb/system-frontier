class_name SectorStage
extends Node3D
## Builds one flyable place from a biome and a seed: either a planet's surface or a patch of
## deep space. Heavy data is computed off the main thread; `raise()` turns it into nodes.

signal progress(step: int, total: int, label: String)

const LEAN := 0.554                  ## how far the view centre slides per unit of depth (camera pitch)

var biome := {}
var biome_id := ""
var seed_value := 1
var size := Vector2(3600, 2520)
var field := LandField.new()
var ground: Terrain
var sun: DirectionalLight3D
var env: Environment
var is_space := false
var detail := 2                      ## 0 low, 1 medium, 2 high

var _data := {}
var _wrapped: Array = []             # [Node3D, home: Vector3]
var _drift_mats: Array[ShaderMaterial] = []
var _prop_mat: ShaderMaterial
var _spinners: Array = []            # [Node3D, axis, speed]
var _extent := Vector2.ONE
var _chart: Image


static func biomes() -> Dictionary:
	if _biomes.is_empty():
		_biomes = JSON.parse_string(FileAccess.get_file_as_string("res://data/biomes.json"))
	return _biomes

static var _biomes := {}


## Pure computation. Safe on a worker thread.
func compute(id: String, seed_: int, sector_size: Vector2, clearings: Array = [], quality := 2) -> void:
	biome_id = id
	biome = biomes()[id]
	seed_value = seed_
	size = sector_size
	detail = quality
	_extent = size / Space.PX
	is_space = biome["kind"] == "space"
	field.generate(seed_, size, biome, (18.0 if quality > 0 else 24.0) * (4.0 / 3.0 if size.x > 4000.0 else 1.0), [] if is_space else clearings)
	_print_chart()
	if is_space:
		_data["cut"] = Terrain.cut(field, 760.0, Space.SKY_BASE, Space.SKY_SHEET)
		_data["cosmos"] = _plan_cosmos(clearings)
	else:
		_data["cut"] = Terrain.cut(field)
		_data["groups"] = Scenery.scatter(field, biome, seed_, _data["cut"], [0.45, 0.8, 1.0][quality], clearings)


## Main thread: nodes, materials, light.
func raise() -> void:
	ground = Terrain.new()
	add_child(ground)
	ground.build(field, _data["cut"], Skins.sky(biome) if is_space else Skins.land(biome))
	var lit := Stage.light(self, biome)
	sun = lit["sun"]
	env = lit["env"]
	if is_space:
		for c in ground.chunks:
			(c.get_child(0) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_raise_cosmos(_data["cosmos"])
	else:
		_prop_mat = Scenery.material(biome)
		Scenery.plant(_data["groups"], ground, _prop_mat, detail > 0)
		_clouds()
	ground.add_twins()
	_dust()
	_data.clear()


# ------------------------------------------------------------------ deep space

func _plan_cosmos(clearings: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + 5
	var plan := {"globes": [], "places": [], "rocks": [], "stars": []}
	var cos_: Dictionary = biome.get("cosmos", {})
	var kinds: Array = cos_.get("globes", ["land", "bands"])
	var main_at := Vector3(rng.randf() * _extent.x, 0, rng.randf() * _extent.y)
	var sub := 5 if detail > 0 else 4
	var r := rng.randf_range(6.0, 8.6)
	main_at.y = -(r + rng.randf_range(3.2, 5.0))
	plan["globes"].append(_plan_globe(rng, main_at, r, kinds[rng.randi() % kinds.size()], sub, rng.randf() < 0.62))
	var room := size.x * size.y / (3600.0 * 2520.0)
	var n := (2 if detail > 0 else 1) + int(room > 2.0) * (1 + int(detail > 0))
	for i in n:
		var mr := rng.randf_range(1.5, 3.1)
		var p := main_at + Vector3(rng.randf_range(16, 40) * (1 if i % 2 == 0 else -1) * (1 + i / 2), 0, rng.randf_range(-22, 22) * (1 + i / 2))
		p.y = -(mr + rng.randf_range(3.0, 7.0))
		plan["globes"].append(_plan_globe(rng, p, mr, "crater" if i == 0 else str(kinds[rng.randi() % kinds.size()]), 4, false))
	# An asteroid belt curls round the big world.
	var belt: float = float(cos_.get("belt", 1.0)) * float([0.5, 0.8, 1.0][detail])
	var a0 := rng.randf() * TAU
	for i in int(120 * belt):
		var a := a0 + rng.randf_range(-1.7, 1.7)
		var d := rng.randf_range(17.0, 27.0) + rng.randfn() * 1.2
		var y := rng.randf_range(-13.0, -6.5)          # well below the ships: bright rocks up here are solid
		var s := pow(rng.randf(), 2.4) * 0.62 + 0.12
		plan["rocks"].append([Vector3(main_at.x + cos(a) * d * 1.25, y, main_at.z + sin(a) * d), s, rng.randf_range(0.05, 0.5) / (0.4 + s), rng.randf(), rng.randi() % 3])
	for i in int(26 * float([0.5, 0.8, 1.0][detail]) * room):
		plan["stars"].append([Vector3(rng.randf() * _extent.x, rng.randf_range(-12.0, -4.0), rng.randf() * _extent.y), rng.randf_range(0.35, 0.9), rng.randf_range(0.2, 0.7), rng.randf()])
	var spots: Array = cos_.get("places", ["station_hub", "satellite", "wreck"])
	if room > 2.0: spots = spots + spots
	for i in spots.size():
		var p := Vector3(rng.randf() * _extent.x, rng.randf_range(-7.5, -5.0), rng.randf() * _extent.y)
		for g in plan["globes"]:                      # keep structures out of the planets
			var gp: Vector3 = g["at"]
			var off := Vector2(wrapf(p.x - gp.x, -_extent.x * 0.5, _extent.x * 0.5), wrapf(p.z - gp.z, -_extent.y * 0.5, _extent.y * 0.5))
			var need := float(g["r"]) + 5.0
			if off.length() < need:
				off = off.normalized() * need if off.length() > 0.1 else Vector2(need, 0)
				p.x = gp.x + off.x
				p.z = gp.z + off.y
		plan["places"].append([str(spots[i]), p, rng.randf() * TAU, rng.randf_range(0.9, 1.25)])
	if rng.randf() < float(cos_.get("sun", 0.5)):
		plan["sun"] = [Vector3(main_at.x + _extent.x * 0.5, -13.0, main_at.z + _extent.y * 0.42), rng.randf_range(4.2, 5.6)]
	if rng.randf() < float(cos_.get("comet", 0.5)):
		plan["comet"] = [Vector3(main_at.x + _extent.x * rng.randf_range(0.3, 0.7), -8.0, main_at.z - _extent.y * 0.35), rng.randf() * TAU]
	return plan


func _plan_globe(rng: RandomNumberGenerator, at: Vector3, r: float, kind: String, sub: int, ringed: bool) -> Dictionary:
	var s := rng.randi() % 9999
	return {"at": at, "r": r, "kind": kind, "ring": ringed, "seed": s, "rot": Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.45, 0.45)),
		"data": Globe.cut(s, r, kind, sub, 0.022 * r + 0.02), "pal": rng.randi()}


func _raise_cosmos(plan: Dictionary) -> void:
	var pals: Array = biome.get("cosmos", {}).get("palettes", [])
	for i in plan["globes"].size():
		var g: Dictionary = plan["globes"][i]
		var colors: Array = biome["levels"].slice(1, 7)
		if g["kind"] == "crater":
			colors = ["#77717c", "#938c93", "#ada5a6", "#c6beb9", "#ddd5cb", "#f3ecdf"]
		elif not pals.is_empty():
			colors = pals[int(g["pal"]) % pals.size()]
		var mi := MeshInstance3D.new()
		mi.mesh = Globe.mesh(g["data"], Globe.material(colors, Color(str(biome["accent2"])), 0.12 if g["kind"] == "crater" else 0.55, 1.0 if g["kind"] == "land" else 0.0))
		var hold := Node3D.new()
		hold.rotation = g["rot"]
		hold.add_child(mi)
		if g["ring"]:
			var ring_ := MeshInstance3D.new()
			ring_.mesh = Globe.rings(g["r"] * 1.38, g["r"] * rng_ring(g["seed"]), [biome["accent"], biome["levels"][0], biome["accent2"], colors[1], colors[4 % colors.size()]], g["seed"], Skins.paper())
			hold.add_child(ring_)
		_add_wrapped(hold, g["at"])
		_spinners.append([mi, Vector3.UP, 0.02 + 0.03 / float(g["r"])])
	for p in plan["places"]:
		var hold := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = ModelBank.thing(p[0], Color(str(biome["accent"])))
		hold.add_child(mi)
		hold.rotation = Vector3(0.10, p[2], 0.08)
		hold.scale = Vector3.ONE * float(p[3])
		_add_wrapped(hold, p[1])
		if p[0] in ["station_hub", "satellite", "wreck", "die"]:
			_spinners.append([mi, Vector3.UP if p[0] == "station_hub" else Vector3(0.3, 1.0, 0.2).normalized(), 0.05])
	if plan.has("sun"):
		var hold := Node3D.new()
		var c := Color(str(biome["accent"]))
		for j in 3:
			var mi := MeshInstance3D.new()
			var rr: float = plan["sun"][1] * [1.0, 0.80, 0.58][j]
			mi.mesh = ThingKit.sun_disc(rr, [22, 18, 14][j], c.lerp(Color("#fff3c4"), j * 0.42), c.lerp(Color("#ffe08a"), 0.25 + j * 0.3), 0.26).mesh(Skins.paper())
			mi.position.y = j * 0.55
			hold.add_child(mi)
			_spinners.append([mi, Vector3.UP, 0.05 * (1 if j % 2 == 0 else -1)])
		_add_wrapped(hold, plan["sun"][0])
	if plan.has("comet"):
		var mi := MeshInstance3D.new()
		mi.mesh = ModelBank.thing("comet", Color.WHITE)
		mi.rotation.y = plan["comet"][1]
		_add_wrapped(mi, plan["comet"][0])
	for v in 3:
		var list: Array = plan["rocks"].filter(func(q): return q[4] == v)
		if list.is_empty():
			continue
		var tint: Array = biome.get("cosmos", {}).get("rock", ["#b7ab9c", "#8f8794", "#d0c3a8"])
		var mm := _multimesh(ThingKit.rock(v + 1, Color(str(tint[v])).lerp(Color(str(biome["levels"][1])), 0.72).darkened(0.25)).mesh(null), list.size())
		for i in list.size():
			var q: Array = list[i]
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(q[1])), q[0]))
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(q[2], q[3], 0, 0))
		_drifters(mm, _drift_material(1.0), true)
	var sl: Array = plan["stars"]
	var sm := _multimesh(ThingKit.hung_star().mesh(null), sl.size())
	for i in sl.size():
		sm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, sl[i][3] * TAU).scaled(Vector3.ONE * float(sl[i][1])), sl[i][0]))
		sm.set_instance_color(i, Color.WHITE if i % 3 != 0 else Color("#cfe4ff"))
		sm.set_instance_custom_data(i, Color(0, 0, 0, 0))
	var star_mat := _drift_material(0.0)
	star_mat.set_shader_parameter("glow", 0.35)
	_drifters(sm, star_mat, false)


static func rng_ring(s: int) -> float:
	return 1.85 + 0.35 * fposmod(sin(s * 12.9) * 43758.5, 1.0)


# ------------------------------------------------------------------ shared dressing

func _add_wrapped(n: Node3D, home: Vector3) -> void:
	n.position = home
	add_child(n)
	_wrapped.append([n, home])


func _multimesh(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.custom_aabb = AABB(Vector3(-4000, -40, -4000), Vector3(8000, 80, 8000))
	return mm


func _drift_material(tumble: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/drift.gdshader")
	m.set_shader_parameter("grain", Skins.grain())
	m.set_shader_parameter("wrap_extent", _extent)
	m.set_shader_parameter("tumble", tumble)
	_drift_mats.append(m)
	return m


func _drifters(mm: MultiMesh, mat: ShaderMaterial, shadow: bool) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and detail > 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Cut-paper clouds that slide between the land and the flight plane.
func _clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 77
	var n := int(float(biome.get("clouds", 10)) * float([0.4, 0.8, 1.0][detail]) * size.x * size.y / (3600.0 * 2520.0))
	if n <= 0:
		return
	var kinds := 2
	for v in kinds:
		var mm := _multimesh(PropKit.cloud(v + 1).mesh(null), n / kinds + 1)
		for i in mm.instance_count:
			var s := rng.randf_range(0.8, 1.7)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)).scaled(Vector3(s, 1.0, s)), Vector3(rng.randf() * _extent.x, rng.randf_range(-1.75, -1.15), rng.randf() * _extent.y)))
			mm.set_instance_color(i, Color(str(biome.get("cloud", "#ffffff"))))
			mm.set_instance_custom_data(i, Color(0, 0, rng.randf(), 0))
		var mat := _drift_material(0.0)
		mat.set_shader_parameter("wind", Vector2(0.35, 0.12))
		_drifters(mm, mat, true)


## Paper flecks near the flight plane: they sell speed when nothing else is close.
func _dust() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 901
	var k := PaperKit.new(3)
	k.stock = PaperKit.NOCREASE
	k.quad(Vector3(-0.06, 0, -0.04), Vector3(0.05, 0.02, -0.05), Vector3(0.06, 0, 0.04), Vector3(-0.05, 0.015, 0.05), Color.WHITE)
	var n := int([240, 480, 760][detail] * sqrt(size.x * size.y / (3600.0 * 2520.0)))
	var mm := _multimesh(k.mesh(null), n)
	var tones := [Color(str(biome["edge"])), Color(str(biome["accent"])), Color(str(biome["accent2"])), Color("#ffffff")]
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.5, 1.35)), Vector3(rng.randf() * _extent.x, rng.randf_range(-4.5, 0.6), rng.randf() * _extent.y)))
		mm.set_instance_color(i, tones[rng.randi() % tones.size()])
		mm.set_instance_custom_data(i, Color(rng.randf_range(0.6, 2.4), rng.randf(), rng.randf(), 0))
	var mat := _drift_material(1.0)
	mat.set_shader_parameter("wind", Vector2(0.10, 0.05) if is_space else Vector2(0.55, 0.25))
	mat.set_shader_parameter("glow", 0.45 if is_space else 0.1)
	_drifters(mm, mat, false)


# ------------------------------------------------------------------ every frame

## `focus` is the unwrapped camera target on the flight plane, in view units.
func follow(focus: Vector3, dt: float) -> void:
	ground.recentre(focus + Vector3(0, 0, Space.SKY_BASE * 0.62 * LEAN if is_space else -4.0 * LEAN))
	for w in _wrapped:
		var home: Vector3 = w[1]
		var n: Node3D = w[0]
		var fz := focus.z + LEAN * home.y
		n.position.x = home.x + roundf((focus.x - home.x) / _extent.x) * _extent.x
		n.position.z = home.z + roundf((fz - home.z) / _extent.y) * _extent.y
	for m in _drift_mats:
		m.set_shader_parameter("wrap_focus", focus)
	for s in _spinners:
		(s[0] as Node3D).rotate_object_local(s[1], float(s[2]) * dt)


## Sector intro. t runs 0..1: planets pop up like a book, space lights up like a lamp.
func reveal(t: float, centre: Vector3) -> void:
	if is_space:
		ground.material.set_shader_parameter("dawn", smoothstep(0.0, 0.8, t))
		for w in _wrapped:
			(w[0] as Node3D).visible = t > 0.05
		var k := smoothstep(0.1, 1.0, t)
		for m in _drift_mats:
			m.set_shader_parameter("appear", k)
	else:
		var r := lerpf(-8.0, 64.0, t * t) if t < 1.0 else 9999.0
		ground.material.set_shader_parameter("pop_centre", centre)
		ground.material.set_shader_parameter("pop_radius", r)
		_prop_mat.set_shader_parameter("pop_centre", centre)
		_prop_mat.set_shader_parameter("pop_radius", r)
		for m in _drift_mats:
			m.set_shader_parameter("appear", smoothstep(0.45, 1.0, t))


## A small printed chart of the sector for the radar.
func chart() -> ImageTexture:
	return ImageTexture.create_from_image(_print_chart())


func _print_chart(width := 300) -> Image:
	if _chart: return _chart
	var h := int(width * size.y / size.x)
	var img := Image.create(width, h, false, Image.FORMAT_RGB8)
	var cols: Array[Color] = []
	for i in 8:
		cols.append(Color(str(biome["levels"][i])))
	var last := PackedInt32Array()
	last.resize(width)
	for j in h:
		var left := -1
		for i in width:
			var k := field.level_at(Vector2((i + 0.5) * size.x / width, (j + 0.5) * size.y / h))
			var c := cols[k].darkened(0.42 if is_space else 0.30)
			if (left >= 0 and k != left) or (j > 0 and k != last[i]):
				c = c.lightened(0.16)
			left = k
			last[i] = k
			img.set_pixel(i, j, c)
	_chart = img
	return img
