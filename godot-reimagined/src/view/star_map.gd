class_name StarMap
extends Node3D
## A drive as a paper orrery: a layered star, four printed orbits and twelve places to fly.
## The same scene is the desktop's wallpaper, with the title hanging in front of it.

signal picked(index: int)

const SKY := Vector2(7200, 5040)
const ORBITS := [9.0, 15.2, 21.8, 29.0]
const FLAT := 0.72
const ANGLES := [205.0, 322.0, 82.0, 152.0, 262.0, 22.0, 112.0, 214.0, 336.0, 58.0, 180.0, 291.0]
const TITLE_PITCH := 52.0

var drive := "SYSTEM"
var camp := {}                          ## the campaign on show; empty behind the desktop
var quality := 2
var cam: Camera3D
var fx: PaperFx
var bodies: Array = []                  ## Dictionary per sector: node, at, r, ink, spin...
var selected := -1
var title: TitleSign
var on_title := true
var overview := false
var free := Vector4(0, 0, 0, 0)         ## share of the screen covered: left, top, right, bottom
var ship: Node3D
var now := 0.0

var _data := {}
var _sky: Terrain
var _biome := {}
var _sun: Array = []
var _focus := Vector3.ZERO
var _zoom := 2.4
var _pitch := TITLE_PITCH
var _off := Vector2.ZERO
var _pan := Vector3.ZERO
var _user_zoom := 1.0
var _ship_at := Vector3.ZERO
var _ship_v := Vector3.ZERO
var _ship_mesh: MeshInstance3D
var _ship_jets: Array = []
var _traffic: Array = []
var _drift: Array[ShaderMaterial] = []
var _dawn := 0.0
var _dash_t := 0.0
var _blot: CraftView
var _lit := {}
var _drag := {}                         ## touch index -> position
var _drag_moved := 0.0
var _pinch := 0.0


static func spot(i: int) -> Vector3:
	var a := deg_to_rad(ANGLES[i])
	var r: float = ORBITS[i / 3]
	return Vector3(cos(a) * r, 0.0, sin(a) * r * FLAT)


## Heavy geometry. Safe on a worker thread.
func compute(drive_id: String, dirs: Array, q: int) -> void:
	drive = drive_id
	quality = q
	var info: Dictionary = Book.campaign()["drives"][drive]
	_biome = (SectorStage.biomes()[info["sky"]] as Dictionary).duplicate(true)
	_biome["frequency"] = float(_biome.get("frequency", 0.0013)) * 0.55
	_biome["warp"] = float(_biome.get("warp", 0.0)) * 1.8
	var f := LandField.new()
	f.generate(drive.hash() % 9973, SKY, _biome, 34.0 if q > 0 else 44.0)
	_data["field"] = f
	_data["cut"] = Terrain.cut(f, 1200.0, Space.SKY_BASE, Space.SKY_SHEET)
	var globes := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = drive.hash()
	for i in dirs.size():
		var r := rng.randf_range(1.55, 2.25)
		if dirs[i]["place"] == "planet":
			var kind := "crater" if dirs[i]["biome"] == "blackmoon" else "land"
			globes[i] = [Globe.cut(rng.randi() % 9999, r, kind, 5 if q > 1 else 4, 0.030 * r + 0.02), r]
		else:
			globes[i] = [{}, r]
	_data["globes"] = globes
	_data["dirs"] = dirs


## Main thread: turns the computed geometry into nodes.
func raise() -> void:
	_sky = Terrain.new()
	add_child(_sky)
	_sky.build(_data["field"], _data["cut"], Skins.sky(_biome))
	_sky.material.set_shader_parameter("chart_centre", Vector2.ZERO)
	_sky.material.set_shader_parameter("chart_amount", 0.10)
	for c in _sky.chunks:
		(c.get_child(0) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.add_twins()
	_lit = Stage.light(self, _biome)
	(_lit["sun"] as DirectionalLight3D).directional_shadow_max_distance = 130.0
	cam = Camera3D.new()
	add_child(cam)
	fx = PaperFx.new()
	add_child(fx)
	fx.setup(0)
	_make_sun()
	_make_orbits()
	_make_dust()
	for i in (_data["dirs"] as Array).size():
		_make_body(i, _data["dirs"][i], _data["globes"][i])
	_make_traffic()
	title = TitleSign.make()
	title.visible = false
	add_child(title)
	_data.clear()
	_place_camera(1.0)


## The set, piece by piece, in the order a careful start should try it: [what, node].
func pieces() -> Array:
	var out := [["sky", _sky], ["light and shadows", _lit["sun"]]]
	var plain := 0
	for n in get_children():
		if not n is VisualInstance3D and not n is Node3D: continue
		if n in [_sky, _lit["sun"], cam, title]: continue
		plain += 1
		out.append(["map piece %d" % plain, n])
	for i in bodies.size():
		for row in out:
			if row[1] == bodies[i]["node"]: row[0] = "place %d, %s" % [i + 1, bodies[i]["kind"]]
	return out


# ------------------------------------------------------------------ the set

func _make_sun() -> void:
	var c := Color(str(_biome["accent"]))
	var hold := Node3D.new()
	hold.position = Vector3(0, -2.2, 0)
	add_child(hold)
	for j in 4:
		var mi := MeshInstance3D.new()
		var r: float = [4.3, 3.5, 2.7, 1.8][j]
		mi.mesh = ThingKit.sun_disc(r, [26, 22, 18, 14][j], c.lerp(Color("#fff3c4"), j * 0.30), c.lerp(Color("#ffe08a"), 0.2 + j * 0.24), 0.30).mesh(Skins.paper())
		mi.position.y = j * 0.62
		hold.add_child(mi)
		_sun.append([mi, 0.06 * (1 if j % 2 == 0 else -1)])


func _make_orbits() -> void:
	var k := PaperKit.new(41)
	k.stock = PaperKit.LAMP
	k.jitter = 0.0
	var c := Color(str(_biome["print"])).darkened(0.25)
	for o in ORBITS.size():
		var r: float = ORBITS[o]
		var n := int(r * 7.0)
		for i in n:
			if i % 2 == 1: continue
			var a0 := TAU * i / n
			var a1 := TAU * (i + 0.9) / n
			var w := 0.035 + 0.012 * o
			var q := []
			for p in [[a0, r - w], [a0, r + w], [a1, r + w], [a1, r - w]]:
				q.append(Vector3(cos(p[0]) * p[1], 0, sin(p[0]) * p[1] * FLAT))
			k.quad(q[0], q[1], q[2], q[3], c)
	var mi := MeshInstance3D.new()
	mi.mesh = k.mesh(Skins.paper())
	mi.position.y = -2.4
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _drifters(mesh: Mesh, list: Array, tumble: float, glow: float, shadow := false) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	mm.custom_aabb = AABB(Vector3(-400, -40, -400), Vector3(800, 80, 800))
	for i in list.size():
		var q: Array = list[i]                 # position, scale, colour, spin
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3.ONE * float(q[1])), q[0]))
		mm.set_instance_color(i, q[2])
		mm.set_instance_custom_data(i, Color(q[3], fposmod(i * 0.377, 1.0), 0, 0))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/drift.gdshader")
	m.set_shader_parameter("grain", Skins.grain())
	m.set_shader_parameter("wrap_extent", SKY / Space.PX)
	m.set_shader_parameter("tumble", tumble)
	m.set_shader_parameter("glow", glow)
	_drift.append(m)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and quality > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _make_dust() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var rocks := []
	var tint: Array = _biome.get("cosmos", {}).get("rock", ["#b7ab9c", "#8f8794", "#d0c3a8"])
	for i in int(150 * float([0.4, 0.7, 1.0][quality])):       # the belt between the second and third orbit
		var a := rng.randf() * TAU
		var r := 18.4 + rng.randfn() * 0.75
		var s := pow(rng.randf(), 2.2) * 0.55 + 0.12
		rocks.append([Vector3(cos(a) * r, rng.randf_range(-3.0, -1.6), sin(a) * r * FLAT), s, Color(str(tint[i % 3])), rng.randf_range(0.1, 0.6)])
	_drifters(ThingKit.rock(2, Color.WHITE).mesh(null), rocks, 1.0, 0.0, true)
	var stars := []
	for i in int(70 * float([0.5, 0.8, 1.0][quality])):
		stars.append([Vector3(rng.randf_range(-90, 90), rng.randf_range(-13, -5), rng.randf_range(-63, 63)), rng.randf_range(0.35, 1.0), Color.WHITE if i % 3 else Color("#cfe4ff"), 0.0])
	_drifters(ThingKit.hung_star().mesh(null), stars, 0.0, 0.35)


func _make_body(i: int, d: Dictionary, cut: Array) -> void:
	var at := spot(i)
	var r: float = cut[1]
	var node := Node3D.new()
	node.position = at
	add_child(node)
	var b := {"node": node, "at": at, "r": r, "kind": d["kind"], "spin": [], "ink": [], "clean": 0.0, "pop": 0.0}
	bodies.append(b)
	var accent := Color(str(_biome["accent"]))
	if d["place"] == "planet":
		var bio: Dictionary = SectorStage.biomes()[d["biome"]]
		var cols: Array = (bio["levels"] as Array).slice(1, 7)
		var mi := MeshInstance3D.new()
		var skin := Globe.material(cols, Color(str(bio["ambient"])), 0.5, 1.0)
		mi.mesh = Globe.mesh(cut[0], skin)
		b["skin"] = skin
		var hold := Node3D.new()
		hold.rotation = Vector3(0.3, i * 1.1, 0.25 - (i % 3) * 0.2)
		hold.add_child(mi)
		node.add_child(hold)
		b["spin"].append([mi, Vector3.UP, 0.10])
		if i in [0, 6]:
			var ring_ := MeshInstance3D.new()
			ring_.mesh = Globe.rings(r * 1.36, r * 1.95, [bio["accent"], bio["levels"][2], bio["accent2"], cols[4]], i + 3, Skins.paper())
			hold.add_child(ring_)
	else:
		match str(d["kind"]):
			"race":
				for q in 3:
					var mi := MeshInstance3D.new()
					mi.mesh = ModelBank.thing("race_ring", [ThingKit.RED, Color("#ffd23f"), ThingKit.TEAL][q])
					mi.position = Vector3([-1.5, 0.3, 1.7][q], [0.3, 0.0, 0.4][q], [0.5, -0.8, 0.5][q])
					mi.scale = Vector3.ONE * 0.62
					node.add_child(mi)
					b["spin"].append([mi, Vector3.UP, 0.5 + q * 0.2])
			"blackhole":
				b["r"] = 2.1
				for q in 5:
					var tones: Array = [["#ffd98a", "#ff8a4a"], ["#ff8a4a", "#e0406a"], ["#d8386e", "#8a2a86"], ["#8a2a86", "#46206e"], ["#40206a", "#1c1040"]][q]
					var rr: float = [2.3, 1.85, 1.42, 1.02, 0.66][q]
					var mi := MeshInstance3D.new()
					mi.mesh = ThingView.made("whirl%d" % q, func(): return BossKit.whirl(q, rr * 0.55, rr, 3 + q % 2, Color(tones[0]), Color(tones[1])))
					mi.position.y = -0.25 - q * 0.30
					node.add_child(mi)
					b["spin"].append([mi, Vector3.UP, -0.5 - q * 0.6])
			"boss": pass
			_:
				var id: String = {"repair": "station_yard", "duel": "station_depot", "defrag": "station_hub", "scan": "satellite", "rescue": "wreck", "courier": "station_depot"}.get(str(d["kind"]), "station_hub")
				var mi := MeshInstance3D.new()
				mi.mesh = ModelBank.thing(id, accent)
				mi.scale = Vector3.ONE * (0.62 if id != "satellite" else 1.5)
				node.rotation = Vector3(0.12, i * 0.9, 0.08)
				node.add_child(mi)
				b["r"] = 1.9
				b["spin"].append([mi, Vector3.UP, 0.12])
	if d["kind"] == "boss":
		var c := Craft.new()
		c.kit = "boss:blot"
		c.boss = "blot"
		c.max_hull = 1.0
		c.hull = 1.0
		_blot = CraftView.new()
		node.add_child(_blot)
		_blot.setup(c)
		_blot.scale = Vector3.ONE * 0.92
		b["r"] = 2.5
	else:
		_add_ink(b, i)


## Uncleared places are stained. The stain shrinks away when the sector is won.
func _add_ink(b: Dictionary, i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 31 + 7
	if b.has("skin"):
		return                                       # planets carry their stain in the shader
	for j in 2:
		var d := Vector3(rng.randf_range(-0.75, 0.75), rng.randf_range(0.55, 1.0), rng.randf_range(-0.2, 0.9)).normalized()
		var hold := Node3D.new()
		var side := d.cross(Vector3.FORWARD).normalized()
		hold.basis = Basis(side, d, side.cross(d))
		hold.position = d * float(b["r"]) * (1.06 if b["kind"] != "blackhole" else 0.75)
		var s := float(b["r"]) * rng.randf_range(0.15, 0.24)
		for q in 2:
			var row: Array = [[21, 1.0, 7, 0.6, "#1c0a26"], [22, 0.62, 6, 0.55, "#9c1a68"]][q]
			var mi := MeshInstance3D.new()
			mi.mesh = ThingView.made("mapblot%d" % q, func(): return BossKit.splat(row[0], row[1], row[2], row[3], Color(row[4]), 0.14), true)
			mi.position.y = q * 0.16
			mi.set_instance_shader_parameter("motion", Vector4(0, 0, rng.randf(), 0))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hold.add_child(mi)
		(b["node"] as Node3D).add_child(hold)
		b["ink"].append([hold, s])


func _make_traffic() -> void:
	var teams := ["Comet Post", "Pulpkin", "Unbound", "Menders", "Vellum"]
	for i in [2, 4, 5][quality]:
		var mi := MeshInstance3D.new()
		mi.mesh = ModelBank.fleet(str(Book.factions()[teams[i]]["kit"]), false)
		mi.scale = Vector3.ONE * 0.72
		add_child(mi)
		var a := randi() % 11
		_traffic.append({"node": mi, "from": spot(a), "to": spot((a + 3 + i) % 11), "t": i * 0.21, "color": Book.faction_color(teams[i])})


# ------------------------------------------------------------------ state

## Shows a campaign (or nothing but scenery when `c` is empty).
func show_campaign(c: Dictionary, livery: Array = [], animate := -1) -> void:
	camp = c
	for i in bodies.size():
		var clean: bool = not c.is_empty() and c["dirs"][i]["cleared"]
		if i != animate:
			bodies[i]["clean"] = 1.0 if clean else 0.0
	if not c.is_empty():
		_make_ship(c["ship"], livery)


func _make_ship(spec: Dictionary, livery: Array) -> void:
	if ship == null:
		ship = Node3D.new()
		add_child(ship)
		_ship_mesh = MeshInstance3D.new()
		ship.add_child(_ship_mesh)
	var bits := str(spec["kit"]).split(":")
	var info := {}
	if bits[0] == "hull":
		_ship_mesh.mesh = ModelBank.hull(bits[1], Color(str(livery[0])), Color(str(livery[1])), Color(str(livery[2])))
		info = ModelBank.hull_info(bits[1], Color(str(livery[0])), Color(str(livery[1])), Color(str(livery[2])))
	else:
		_ship_mesh.mesh = ModelBank.fleet(bits[1], false)
		info = ModelBank.fleet_info(bits[1], false)
	_ship_jets = info["jets"]
	ship.scale = Vector3.ONE * 1.05


func select(i: int, jump := false) -> void:
	selected = i
	overview = false
	_pan = Vector3.ZERO
	_user_zoom = 1.0
	if jump:
		_ship_at = _berth(i)
		_ship_v = Vector3.ZERO


func _berth(i: int) -> Vector3:
	var b: Dictionary = bodies[i]
	return (b["at"] as Vector3) + Vector3(-float(b["r"]) - 1.15, 1.1, float(b["r"]) * 0.45 + 0.4)


func share_cleared() -> float:
	if camp.is_empty(): return 0.35
	return float(Campaign.cleared(camp)) / bodies.size()


# ------------------------------------------------------------------ frame

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	now += dt
	fx.tick(dt)
	_dawn = move_toward(_dawn, 0.72 + 0.28 * share_cleared(), dt * 0.7)
	_sky.material.set_shader_parameter("dawn", _dawn)
	for s in _sun: (s[0] as Node3D).rotate_y(float(s[1]) * dt)
	for i in bodies.size(): _body_frame(i, dt)
	_ship_frame(dt)
	_traffic_frame(dt)
	if title.visible:
		title.refresh(dt, now)
		if title.leaving >= 1.0: title.visible = false
	_place_camera(1.0 - exp(-dt * 3.4))


func _body_frame(i: int, dt: float) -> void:
	var b: Dictionary = bodies[i]
	for s in b["spin"]: (s[0] as Node3D).rotate_object_local(s[1], float(s[2]) * dt)
	b["pop"] = minf(1.0, float(b["pop"]) + dt * 1.6)
	(b["node"] as Node3D).scale = Vector3.ONE * ThingView._ease(clampf(float(b["pop"]) * 1.6 - i * 0.05, 0.0, 1.0))
	(b["node"] as Node3D).position.y = 0.16 * sin(now * 0.7 + i * 1.9)
	var clean: bool = not camp.is_empty() and camp["dirs"][i]["cleared"]
	var was := float(b["clean"])
	b["clean"] = move_toward(was, 1.0 if clean else 0.0, dt * 0.55)
	if clean and was < 1.0:
		_dash_t += dt
		if _dash_t > 0.05:
			_dash_t = 0.0
			fx.confetti((b["at"] as Vector3) + Vector3(0, float(b["r"]), 0), 3, [Color("#c21a5c"), Color("#ffd23f"), Color("#fff8e6")], 5.0, 0.4)
		if float(b["clean"]) >= 1.0:
			fx.ring(b["at"], float(b["r"]) * 0.8, float(b["r"]) * 2.4, 0.8, Color("#fff0b0"), 0.9)
	var left := 1.0 - float(b["clean"])
	if b.has("skin"):
		(b["skin"] as ShaderMaterial).set_shader_parameter("stain", left * (0.68 + 0.04 * sin(now * 0.8 + i)))
	for k in b["ink"]:
		var n: Node3D = k[0]
		n.visible = left > 0.01
		n.scale = Vector3.ONE * maxf(0.001, float(k[1]) * left * (1.0 + 0.05 * sin(now * 2.0 + i)))
	if i == bodies.size() - 1 and _blot:
		var look := _focus - (b["at"] as Vector3)
		var d := Vector2(look.x, look.z).normalized() if look.length() > 1.0 else Vector2(0, 0.6)
		_blot.craft.stage = 0
		_blot.refresh(Vector3.ZERO, 0.0, dt, now, d)
		_blot.scale = Vector3.ONE * 0.92 * (1.0 - 0.96 * float(b["clean"]))
		_blot.visible = float(b["clean"]) < 0.99


func _ship_frame(dt: float) -> void:
	if ship == null: return
	ship.visible = not camp.is_empty() and selected >= 0
	if not ship.visible: return
	var want := _berth(selected)
	var to := want - _ship_at
	var v := to.limit_length(1.0) * minf(17.0, to.length() * 2.6)
	_ship_v = _ship_v.lerp(v, 1.0 - exp(-dt * 4.0))
	_ship_at += _ship_v * dt
	ship.position = _ship_at + Vector3(0, 0.10 * sin(now * 1.8), 0)
	var fast := clampf(_ship_v.length() / 9.0, 0.0, 1.0)
	var home := PI * 0.25 - 0.9
	var a := atan2(-_ship_v.x, -_ship_v.z) if _ship_v.length() > 0.7 else home
	ship.rotation.y = lerp_angle(ship.rotation.y, a, 1.0 - exp(-dt * 5.0))
	ship.rotation.z = lerpf(ship.rotation.z, clampf(angle_difference(ship.rotation.y, a) * 0.7, -0.6, 0.6), 1.0 - exp(-dt * 5.0))
	_ship_mesh.set_instance_shader_parameter("motion", Vector4(-ship.rotation.z, 0.3 + fast, 0.4, 0))
	if fast > 0.12 and fposmod(now, 0.05) < dt:
		for j in _ship_jets:
			var p: Vector3 = ship.global_transform * (j as Vector3)
			fx.emit(PaperFx.DASH, p, -_ship_v * 0.12, Vector2(0.24, 0.10), 0.9, Color("#ffb060"), 0.7, 1.0, 0.0, 0.0, a)


func _traffic_frame(dt: float) -> void:
	for t in _traffic:
		var from: Vector3 = t["from"]
		var to: Vector3 = t["to"]
		t["t"] = float(t["t"]) + dt * 3.2 / maxf(4.0, from.distance_to(to))
		var n: Node3D = t["node"]
		if float(t["t"]) >= 1.0:
			t["from"] = to
			var k := randi() % 11
			t["to"] = spot(k)
			t["t"] = 0.0
			if (t["to"] as Vector3).distance_to(to) < 2.0: t["to"] = spot((k + 4) % 11)
			continue
		var side := (to - from).cross(Vector3.UP).normalized()
		var u := float(t["t"])
		var p := from.lerp(to, u) + side * sin(u * PI) * 3.6 + Vector3(0, 0.7 + sin(u * PI) * 0.9, 0)
		var q := from.lerp(to, u + 0.02) + side * sin((u + 0.02) * PI) * 3.6
		n.position = p
		n.rotation.y = lerp_angle(n.rotation.y, atan2(-(q.x - p.x), -(q.z - p.z)), 1.0 - exp(-dt * 4.0))
		n.scale = Vector3.ONE * 0.72 * smoothstep(0.0, 0.06, u) * smoothstep(1.0, 0.94, u)
		if fposmod(now + u, 0.22) < dt:
			fx.emit(PaperFx.DASH, p, Vector3.ZERO, Vector2(0.20, 0.06), 1.6, (t["color"] as Color).lightened(0.2), 0.3, 0.0, 0.0, 0.0, n.rotation.y)


# ------------------------------------------------------------------ camera and picking

## Centre and zoom that keep every sector and its caption inside the part of the screen that
## no window covers.
func _fit(vp: Vector2) -> Array:
	var room := Vector2((1.0 - free.x - free.z) * vp.x / vp.y, 1.0 - free.y - free.w) * Stage.VIEW_H
	var tilt := deg_to_rad(Stage.PITCH)
	var focus := Vector3.ZERO
	var zoom := 2.8
	for n in 4:                                             # nearer sectors look larger, so close in on it
		var far := Stage.distance(zoom)
		var lo := Vector2.INF
		var hi := -Vector2.INF
		for b in bodies:
			for side: float in [-1.0, 1.0]:
				var p: Vector3 = (b["at"] as Vector3) + Vector3(side * (float(b["r"]) + 0.7), 0, side * float(b["r"])) - focus
				var at := Vector2(p.x, p.z * sin(tilt) + (1.5 if side > 0.0 else -0.4)) * far / (far - p.z * cos(tilt))
				lo = lo.min(at)
				hi = hi.max(at)
		focus += Vector3((lo.x + hi.x) * 0.5, 0, (lo.y + hi.y) * 0.5 / sin(tilt))
		zoom = maxf((hi.x - lo.x) / room.x, (hi.y - lo.y) / room.y)
	return [focus, zoom]


func _place_camera(k: float) -> void:
	var vp := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
	var focus := Vector3(0, 0, 0.7)
	var zoom := 2.86
	var pitch := Stage.PITCH
	if on_title:
		focus = Vector3(1.4 * sin(now * 0.10), 0, 2.4 + 0.8 * cos(now * 0.13))
		zoom = 1.86
		pitch = TITLE_PITCH
	elif selected >= 0 and not overview:
		focus = bodies[selected]["at"]
		zoom = 1.02 + float(bodies[selected]["r"]) * 0.10
	elif not bodies.is_empty():
		var fit := _fit(vp)
		focus = fit[0]
		zoom = fit[1]
	focus += _pan
	zoom = clampf(zoom * _user_zoom, 0.75, maxf(3.1, zoom))
	_focus = _focus.lerp(focus, k)
	_zoom = lerpf(_zoom, zoom, k)
	_pitch = lerpf(_pitch, pitch, k)
	var c := Vector2((free.x + 1.0 - free.z) * 0.5 - 0.5, (free.y + 1.0 - free.w) * 0.5 - 0.5)
	_off = _off.lerp(c, k)
	cam.fov = Stage.FOV
	cam.near = 1.0
	cam.far = 190.0
	var p := deg_to_rad(_pitch)
	cam.position = _focus + Vector3(0, sin(p), cos(p)) * Stage.distance(_zoom)
	cam.look_at(_focus, Vector3.UP)
	var h := Stage.VIEW_H * _zoom
	cam.h_offset = -_off.x * h * vp.x / vp.y
	cam.v_offset = _off.y * h
	_sky.recentre(_focus + Vector3(0, 0, Space.SKY_BASE * 0.62 * 0.554))
	for m in _drift: m.set_shader_parameter("wrap_focus", _focus)
	if title:
		# the sign faces the lens and floats well above the orbits
		title.rotation.x = -p
		var up := Vector3(0, cos(p), -sin(p))
		var back := Vector3(0, sin(p), cos(p))
		var near := 9.0 / Stage.distance(_zoom)             # the sign hangs closer, so it needs only part of the shift
		title.position = _focus + Vector3(cam.h_offset * near, 0, 0) + up * (cam.v_offset * near + Stage.VIEW_H * _zoom * 0.20) + back * 9.0


func open_title() -> void:
	on_title = true
	title.visible = true
	title.age = 0.0
	title.leaving = 0.0


func close_title() -> void:
	on_title = false
	if title.visible: title.leaving = 0.01


## Screen position of a body's caption, and its radius in pixels.
func caption(i: int) -> Array:
	var b: Dictionary = bodies[i]
	var at: Vector3 = b["at"]
	var foot := cam.unproject_position(at + Vector3(0, 0, float(b["r"]) * 1.02 + 0.25))
	var mid := cam.unproject_position(at)
	var edge := cam.unproject_position(at + Vector3(float(b["r"]), 0, 0))
	return [foot, mid, absf(edge.x - mid.x)]


func body_at(p: Vector2) -> int:
	var best := -1
	var low := INF
	for i in bodies.size():
		var c := caption(i)
		var d: float = minf((c[1] as Vector2).distance_to(p), ((c[0] as Vector2) + Vector2(0, 14)).distance_to(p) * 1.2)
		if d < maxf(float(c[2]) * 1.15, 52.0) and d < low:
			low = d
			best = i
	return best


func _unhandled_input(e: InputEvent) -> void:
	if on_title or camp.is_empty():
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_drag[e.index] = e.position
			_drag_moved = 0.0
			_pinch = 0.0
		else:
			_drag.erase(e.index)
			if _drag.is_empty() and _drag_moved < 14.0:
				_tap(e.position)
	elif e is InputEventScreenDrag and _drag.has(e.index):
		_drag[e.index] = e.position
		_drag_moved += e.relative.length()
		if _drag.size() == 1: _slide(e.relative)
		elif _drag.size() == 2:
			var v: Array = _drag.values()
			var d := (v[0] as Vector2).distance_to(v[1])
			if _pinch > 0.0: _user_zoom = clampf(_user_zoom * _pinch / maxf(1.0, d), 0.6, 2.9)
			_pinch = d
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: _user_zoom = clampf(_user_zoom * 0.9, 0.6, 2.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: _user_zoom = clampf(_user_zoom * 1.1, 0.6, 2.9)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed: _drag_moved = 0.0
			elif _drag_moved < 10.0: _tap(e.position)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_drag_moved += e.relative.length()
		_slide(e.relative)


func _slide(d: Vector2) -> void:
	if _drag_moved < 10.0: return
	var k := Stage.VIEW_H * _zoom / get_viewport().get_visible_rect().size.y
	_pan += Vector3(-d.x * k, 0, -d.y * k / 0.875)
	var there := (bodies[selected]["at"] as Vector3 if selected >= 0 and not overview else Vector3.ZERO) + _pan
	there = Vector3(clampf(there.x, -32, 32), 0, clampf(there.z, -24, 24))
	_pan = there - (bodies[selected]["at"] as Vector3 if selected >= 0 and not overview else Vector3.ZERO)


func _tap(p: Vector2) -> void:
	var i := body_at(p)
	if i >= 0: picked.emit(i)
