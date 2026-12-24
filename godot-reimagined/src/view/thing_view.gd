class_name ThingView
extends Node3D
## One loose object in the sector: a file, a pickup, a hazard or a mission marker.

var kind := ""
var parts := {}
var meshes: Array[MeshInstance3D] = []
var seed_ := 0.0
var veil := 0.0
var flash := 0.0
var pop := 0.0                     ## 0..1 pop-up on arrival
var ring: MeshInstance3D
var gone := false
var shut := 0.0

static var _ring_mesh: Mesh
static var _made := {}
const TINTS := {"pod": Color("#ff9a4a"), "relay": Color("#8fb4ff"), "signal": Color("#8ff0dc"), "terminal": Color("#ffd23f"), "block": Color("#ffffff"), "gate": Color("#8ff0ff")}


static func made(key: String, make: Callable, ink := false) -> ArrayMesh:
	if not _made.has(key):
		_made[key] = (make.call() as PaperKit).mesh(CraftView.ink_material() if ink else Skins.paper())
	return _made[key]


func _add(mesh: Mesh, parent: Node3D = null, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mi)
	meshes.append(mi)
	return mi


## A range circle of radius `r` pixels.
func add_ring(r: float, tint: Color, dashes := 24.0, width := 0.03) -> void:
	if _ring_mesh == null:
		var q := PlaneMesh.new()
		q.size = Vector2(2, 2)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/range.gdshader")
		q.material = m
		_ring_mesh = q
	ring = MeshInstance3D.new()
	ring.mesh = _ring_mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.scale = Vector3.ONE * r / Space.PX
	ring.top_level = false
	add_child(ring)
	Skins.tune(ring, "tint", Vector4(tint.r, tint.g, tint.b, 1))
	Skins.tune(ring, "look", Vector4(0, 1, dashes, width))
	parts["dashes"] = dashes
	parts["width"] = width


func set_ring(progress: float, strength: float) -> void:
	if ring:
		ring.visible = strength > 0.01
		Skins.tune(ring, "look", Vector4(progress, strength, parts["dashes"], parts["width"]))


# ------------------------------------------------------------------ files

func make_file(f: LooseFile) -> void:
	kind = "file"
	seed_ = fposmod(f.id * 0.377, 1.0)
	var tilt := Node3D.new()
	add_child(tilt)
	parts["tilt"] = tilt
	_add(ModelBank.thing(ThingKit.FILES[f.kind]), tilt)
	var hoops := Node3D.new()
	add_child(hoops)
	parts["hoops"] = hoops
	for i in 2:
		var h := _add(ModelBank.thing("hoop", Color("#ffe19c")), hoops, false)
		h.rotation = Vector3(0.5, i * 1.2, 0.35 - i * 0.7)
	meshes.resize(1)                     # hoops keep their own state
	if f.blotted:
		_blot_file()


func _blot_file() -> void:
	if parts.has("ink"):
		return
	var ink := Node3D.new()
	add_child(ink)
	parts["ink"] = ink
	for i in 3:
		var m := MeshInstance3D.new()
		var row: Array = [[21, 0.62, 7, 0.6, "#2a0a2e"], [22, 0.40, 6, 0.55, "#8c1660"], [23, 0.20, 5, 0.5, "#ff4f9a"]][i]
		m.mesh = made("fileblot%d" % i, func(): return BossKit.splat(row[0], row[1], row[2], row[3], Color(row[4]), 0.10), true)
		m.position = Vector3(0.06 * i, 0.14 + i * 0.12, 0.04 * i)
		Skins.tune(m, "motion", Vector4(0, 0, seed_, 0))
		ink.add_child(m)
	(parts["hoops"] as Node3D).visible = false


func sync_file(f: LooseFile, now: float, dt: float) -> void:
	pop = minf(1.0, pop + dt * 3.0)
	flash = maxf(0.0, flash - dt * 6.0)
	var tilt: Node3D = parts["tilt"]
	tilt.rotation = Vector3(0.34 * sin(now * 0.9 + seed_ * 6.0), f.spin * 0.7 + seed_ * 6.0, 0.30 * cos(now * 0.7 + seed_ * 9.0))
	tilt.position.y = 0.10 * sin(now * 1.7 + seed_ * 6.0)
	var hoops: Node3D = parts["hoops"]
	hoops.rotation.y = now * 0.8 + seed_ * 6.0
	hoops.visible = not f.blotted and f.carrier == null
	if f.blotted:
		_blot_file()
		(parts["ink"] as Node3D).rotation.y = now * 0.4
	elif parts.has("ink"):
		(parts["ink"] as Node3D).queue_free()
		parts.erase("ink")
	scale = Vector3.ONE * (_ease(pop) * (0.72 if f.carrier else 1.0))
	Skins.tune(meshes[0], "state", Vector4(0, clampf(1.0 - f.hp / 25.0, 0, 1) * 0.6, 0, flash))
	Skins.tune(meshes[0], "motion", Vector4(0, 0.6, seed_, 0))


static func _ease(t: float) -> float:
	var u := t - 1.0
	return 1.0 + 2.7 * u * u * u + 1.7 * u * u


# ------------------------------------------------------------------ pickups

func make_pickup(c: SimThings.Pickup) -> void:
	kind = c.kind
	seed_ = fposmod(c.id * 0.377, 1.0)
	match c.kind:
		"star": _add(ModelBank.thing("credit_star"))
		"fuel": _add(ModelBank.thing("fuel_can"))
		"tape": _add(ModelBank.thing("repair_roll"))
		_: _add(made("gear:" + c.kind, Callable(GearKit, c.kind)))
	if c.kind == "disk":
		add_ring(46.0, Color("#ffd23f"), 12.0, 0.06)


func sync_pickup(c: SimThings.Pickup, now: float, dt: float) -> void:
	pop = minf(1.0, pop + dt * 4.0)
	var m := meshes[0]
	match kind:
		"star": m.rotation = Vector3(0.25 * sin(now * 3.0 + seed_ * 6.0), now * 2.4 + seed_ * 6.0, 0.5 * sin(now * 4.4 + seed_ * 9.0))
		"disk":
			m.rotation = Vector3(0.18 * sin(now * 1.3), 0.35 * sin(now * 0.8), 0.18 * cos(now * 1.1))
			set_ring(0.0, 0.9)
		"fuel": m.rotation = Vector3(0.3, now * 0.9 + seed_ * 6.0, 0.35)
		_: m.rotation = Vector3(0.25 * sin(now + seed_ * 6.0), now * 1.2 + seed_ * 6.0, 0.2)
	position.y = 0.10 * sin(now * 2.2 + seed_ * 6.0)
	var s := {"star": 0.95, "disk": 1.2, "fuel": 1.35, "tape": 1.2, "darts": 1.2}.get(kind, 1.25) as float
	scale = Vector3.ONE * _ease(pop) * s
	visible = c.life > 3.0 or fposmod(now, 0.24) < 0.15


# ------------------------------------------------------------------ hazards

func make_hazard(h: SimThings.Hazard, rock_tint: Color) -> void:
	kind = h.kind
	seed_ = fposmod(h.id * 0.377, 1.0)
	match h.kind:
		"sentry":
			_add(ModelBank.fleet("sentry_base"))
			var g := _add(ModelBank.fleet("sentry_gun"))
			parts["gun"] = g
		"mine":
			_add(ModelBank.thing("mine"))
			parts["lamp"] = _add(made("minelamp", func(): return GearKit.lamp_ball(Color("#ff4a3a"), 0.13)), null, false)
			(parts["lamp"] as Node3D).position = Vector3(0, 0.58, 0)
		"bumper": _add(made("bumper", GearKit.bumper))
		"rock":
			var v := h.id % 4
			_add(made("rock%d%s" % [v, rock_tint.to_html(false)], func(): return ThingKit.rock(v + 1, rock_tint)))
		"cloud":
			for i in 3:
				var tone: Color = [Color("#1a0d2c"), Color("#38195a"), Color("#5c2c86")][i]
				var m := _add(made("cloud%d" % i, func(): return GearKit.cloud_layer(i, 1.18 - i * 0.22, tone), true), null, false)
				m.position.y = -0.62 + i * 0.22
				parts["l%d" % i] = m


func sync_hazard(h: SimThings.Hazard, now: float, dt: float, t: float) -> void:
	pop = minf(1.0, pop + dt * 2.5)
	flash = maxf(0.0, 1.0 - (t - h.hit_at) * 7.0)
	match kind:
		"sentry":
			(parts["gun"] as Node3D).rotation.y = Space.yaw(h.a)
			scale = Vector3.ONE * _ease(pop)
			Skins.tune(meshes[0], "state", Vector4(0, 0, 0, flash))
			Skins.tune(meshes[1], "state", Vector4(0, clampf(1.0 - h.hp / 40.0, 0, 1) * 0.5, 0, flash))
		"mine":
			rotation = Vector3(0.2 * sin(now), h.a, 0.2 * cos(now * 0.8))
			var hot := h.cd < 1.0
			(parts["lamp"] as Node3D).visible = fposmod(now, 0.16 if hot else 0.9) < (0.08 if hot else 0.45)
			(parts["lamp"] as Node3D).scale = Vector3.ONE * (1.8 if hot else 1.0)
			scale = Vector3.ONE * _ease(pop) * 1.05
		"bumper":
			var hit := h.bump / 0.4
			rotation.y = h.a
			scale = Vector3.ONE * (h.r / Space.PX) * _ease(pop) * (1.0 + 0.30 * hit * absf(cos(hit * 9.0)))
			Skins.tune(meshes[0], "state", Vector4(0, 0, 0, maxf(flash, hit) * 0.7))
		"rock":
			basis = Basis(Vector3(0.35, 1.0, 0.25).normalized(), h.a) * Basis(Vector3.RIGHT, h.a * 0.6 + seed_ * 6.0)
			scale = Vector3.ONE * (h.r / Space.PX * 1.06) * _ease(pop)
			Skins.tune(meshes[0], "state", Vector4(0, 0, 0, flash * 0.6))
		"cloud":
			var k := h.r / Space.PX * _ease(pop)
			if h.life < 1.5:
				k *= maxf(0.05, h.life / 1.5)
			scale = Vector3(k, 1.0, k)
			for i in 3:
				var m: Node3D = parts["l%d" % i]
				m.rotation.y = h.a * (0.5 + i * 0.35) * (1 if i % 2 == 0 else -1) + i
				Skins.tune(meshes[i], "motion", Vector4(0, 0, seed_ + i * 0.2, [0.0, 0.10, 0.30][i]))


# ------------------------------------------------------------------ mission markers

func make_marker(m: SimThings.Marker) -> void:
	kind = m.kind
	seed_ = fposmod(m.id * 0.377, 1.0)
	match m.kind:
		"pod":
			_add(made("pod", GearKit.pod))
			add_ring(72.0, TINTS["pod"], 18.0, 0.035)
		"relay":
			for i in 2:
				var h := Node3D.new()
				h.rotation.y = PI * i
				add_child(h)
				_add(made("relay_half", GearKit.relay_half), h)
				parts["half%d" % i] = h
			parts["core"] = _add(made("relay_core", GearKit.relay_core))
			parts["lamp"] = _add(made("lampred", func(): return GearKit.lamp_ball(Color("#ff5a4a"), 0.17)), null, false)
			parts["lamp_ok"] = _add(made("lampgreen", func(): return GearKit.lamp_ball(Color("#7dff9a"), 0.20)), null, false)
			for q in ["lamp", "lamp_ok"]:
				(parts[q] as Node3D).position.y = 0.92
			add_ring(m.r, TINTS["relay"], 28.0, 0.022)
		"signal":
			var mesh: Mesh
			match m.label:
				"satellite": mesh = ModelBank.thing("satellite")
				"wreck": mesh = ModelBank.thing("wreck")
				"fossil": mesh = made("moth", GearKit.moth)
				_: mesh = made("decoy", GearKit.decoy)
			_add(mesh)
			add_ring(m.r, TINTS["signal"], 30.0, 0.02)
		"block":
			var tint := Color(GearKit.BLOCK_TINTS[m.index % 5])
			_add(made("block%d" % (m.index % 5), func(): return GearKit.block(tint)))
			var l := Label3D.new()
			l.text = m.label
			l.font = load("res://art/fonts/scissor.ttf")
			l.font_size = 160
			l.outline_size = 0
			l.pixel_size = 0.0052
			l.modulate = tint.darkened(0.35)
			l.rotation.x = -PI / 2
			l.position.y = 0.632
			l.double_sided = false
			l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
			add_child(l)
			parts["label"] = l
			add_ring(m.r + 10.0, tint.lightened(0.3), 20.0, 0.035)
		"terminal":
			_add(made("terminal", GearKit.terminal))
			add_ring(150.0, TINTS["terminal"], 32.0, 0.018)
		"ring":
			_add(ModelBank.thing("race_ring", ThingKit.RED))
			_add(ModelBank.thing("race_ring", Color("#ffd23f")))
			var l := Label3D.new()
			l.text = m.label
			l.font = load("res://art/fonts/scissor.ttf")
			l.font_size = 150
			l.outline_size = 22
			l.outline_modulate = Color("#1c2340")
			l.pixel_size = 0.0075
			l.modulate = Color("#fff3cf")
			l.rotation.x = -PI / 2
			l.position = Vector3(0, -0.30, 0)
			l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
			add_child(l)
			parts["label"] = l
		"hole": _hole()
		"vendor":
			parts["body"] = _add(ModelBank.fleet("tinker"))
			add_ring(70.0, Color("#6fdcc0"), 14.0, 0.05)
		_:
			parts["body"] = _add(made("gear:" + m.kind, Callable(GearKit, m.kind)))
			add_ring(70.0, {"cache": Color("#ffd98a"), "lost": Color("#a8d8ff"), "quarantine": Color("#ff7fb0")}.get(m.kind, Color.WHITE), 14.0, 0.05)


func _hole() -> void:
	const TONES := [["#ffd98a", "#ff8a4a"], ["#ff8a4a", "#e0406a"], ["#d8386e", "#8a2a86"], ["#8a2a86", "#46206e"], ["#40206a", "#1c1040"]]
	for i in 5:
		var r1: float = [2.3, 1.85, 1.42, 1.02, 0.66][i]
		var m := _add(made("whirl%d" % i, func(): return BossKit.whirl(i, r1 * 0.55, r1, 3 + i % 2, Color(TONES[i][0]), Color(TONES[i][1]))), null, false)
		m.position.y = -0.25 - i * 0.30
		parts["w%d" % i] = m
	var k := made("holecore", func():
		var c := PaperKit.new(690)
		c.stock = PaperKit.NOCREASE
		c.jitter = 0.0
		c.poly(PaperKit.ring(Vector3.ZERO, 0.62, 0.62, 24, Vector3.AXIS_Y), Color("#03020a"))
		return c)
	var core := _add(k, null, false)
	core.position.y = -1.30
	add_ring(130.0, Color("#ffb27a"), 40.0, 0.02)


func sync_marker(m: SimThings.Marker, now: float, dt: float, sim: SectorSim) -> void:
	pop = minf(1.0, pop + dt * 1.8)
	flash = maxf(0.0, flash - dt * 3.0)
	var k := _ease(pop)
	match kind:
		"pod":
			rotation = Vector3(0.14 * sin(now * 1.4 + seed_ * 6.0), Space.yaw(m.angle), 0.14 * cos(now * 1.1 + seed_ * 3.0))
			scale = Vector3.ONE * k * 1.05
			ring.rotation = -rotation
			set_ring(0.0, 0.0 if m.done else 0.75)
		"relay":
			var p := m.progress / maxf(0.01, m.need)
			var gap := (1.0 - (1.0 if m.done else p * 0.85))
			for i in 2:
				var h: Node3D = parts["half%d" % i]
				h.position = Vector3((0.42 if i == 0 else -0.42) * gap, -0.16 * gap * (1 if i == 0 else -1), 0.10 * gap)
				h.rotation = Vector3(0.16 * gap * (1 if i == 0 else -1), PI * i + 0.10 * gap, 0.10 * gap)
			rotation.y = seed_ * TAU + (now * 0.25 if m.done else 0.0)
			(parts["core"] as Node3D).rotation.y = now * (1.6 if m.done else 0.2)
			(parts["lamp"] as Node3D).visible = not m.done and fposmod(now, 0.8) < 0.5
			(parts["lamp_ok"] as Node3D).visible = m.done
			ring.rotation.y = -rotation.y
			scale = Vector3.ONE * k
			set_ring(p if not m.done else 0.0, 0.0 if m.done else (1.0 if m.active else 0.55))
		"signal":
			var p := m.progress / maxf(0.01, m.need)
			var see := 1.0 if m.done else (0.0 if m.hidden else 0.25 + 0.75 * p)
			veil = move_toward(veil, 1.35 - see * 1.35, dt * 2.0)
			visible = not m.hidden
			Skins.tune(meshes[0], "motion", Vector4(0, 0, seed_, clampf(veil, 0.0, 1.0)))
			meshes[0].rotation = Vector3(0.12, now * 0.22 + seed_ * 6.0, 0.10)
			set_ring(p if not m.done else 0.0, 0.0 if m.done else (1.0 if m.active else 0.6))
		"block":
			var next := m.active and not m.done
			meshes[0].rotation = Vector3(0, 0.35 * sin(m.angle), 0) if not m.done else Vector3.ZERO
			(parts["label"] as Label3D).rotation.y = meshes[0].rotation.y
			position.y = (0.18 * absf(sin(now * 3.2)) if next else 0.0) - (0.35 if m.done else 0.0)
			scale = Vector3.ONE * k * (1.0 if not m.done else 0.92)
			set_ring(0.0, 0.95 if next else 0.0)
		"terminal":
			scale = Vector3.ONE * k
			set_ring(0.0, 1.0 if m.active and not m.done else 0.0)
		"ring":
			var next := m.active
			meshes[0].visible = next
			meshes[1].visible = not next
			rotation.y = now * (0.5 if next else 0.12)
			(parts["label"] as Label3D).rotation.y = -rotation.y
			var s := 1.0 + (0.06 * sin(now * 7.0) if next else 0.0) + flash * 0.35
			scale = Vector3.ONE * k * s * m.r / 74.0
			Skins.tune(meshes[1], "motion", Vector4(0, 0, seed_, 0.55))
		"hole":
			shut = minf(1.0, shut + dt * 0.8) if m.done else 0.0
			var open := m.progress * (1.0 - shut)
			for i in 5:
				(parts["w%d" % i] as Node3D).rotation.y -= dt * (0.7 + i * 0.75)
			scale = Vector3(maxf(0.01, open), 1.0, maxf(0.01, open)) * (1.0 + 0.03 * sin(now * 3.0))
			visible = open > 0.01
			set_ring(0.0, 0.8)
		_:
			if m.done:
				gone = true
			rotation.y = 0.35 * sin(now * 0.7 + seed_ * 6.0)
			position.y = 0.10 * sin(now * 1.6 + seed_ * 4.0)
			scale = Vector3.ONE * k * (1.25 if kind == "vendor" else 1.05)
			ring.rotation.y = -rotation.y
			set_ring(0.0, 0.8)
