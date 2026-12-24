class_name FlightView
extends Node3D
## Shows a running SectorSim: steps it at 60 Hz, places every object relative to an
## unwrapped camera focus so the sector's wrap-around never shows, and turns simulation
## events into effects, sound and camera work.

signal told(e: Dictionary)          ## every simulation event, after the view handled it
signal finished(won: bool)

const TICK := SectorSim.TICK
const JET_WARM := Color("#ff9a3a")
const JET_ION := Color("#6fe4ff")

var sim: SectorSim
var stage: SectorStage
var cam: Camera3D
var fx: PaperFx
var field: ShotField
var quality := 2
var pilot: Callable                 ## fills a PilotInput before every tick
var inp := PilotInput.new()

var focus_u := Vector2.ZERO         ## camera focus in simulation pixels, never wraps
var focus_w := Vector2.ZERO         ## the same point on the wrapped sheet
var alpha := 1.0
var now := 0.0                      ## view clock, stops with the game
var held := false                   ## paused by a menu
var zoom := 1.16
var base_zoom := 1.16
var _shaded := 0.0
var reach := 1.0                        ## the player's own camera distance
var shake := 0.0
var shake_scale := 1.0
var time_scale := 1.0
var intro := 0.0                    ## 0..1 sector reveal
var intensity := 0.0                ## 0..1 how much trouble the pilot is in

var crafts := {}
var things := {}
var gate: Node3D
var _gate_parts := {}
var _gate_open := 0.0
var _accum := 0.0
var _freeze := 0.0
var _slow_t := 0.0
var _lead := Vector2.ZERO
var _p_prev := Vector2.ZERO
var _p_now := Vector2.ZERO
var _trail_t := 0.0
var _npc_trail_t := 0.0
var _smoke_t := 0.0
var _beam_pool: Array[MeshInstance3D] = []
var _ghosts: Array = []             ## afterimages: [MeshInstance3D, age]
var _ghost_t := 0.0
const PULL := 0.30                 ## how far the camera backs off at full speed
var _streaks: MultiMesh
var _thread: MultiMesh
var _thread_n := 0
var _livery: Array = []
var _over_t := -1.0
var _suck: Craft
var _hot := 0.0


func begin(simulation: SectorSim, sector: SectorStage, livery: Array, q: int) -> void:
	sim = simulation
	stage = sector
	quality = q
	_livery = livery
	fx = PaperFx.new()
	add_child(fx)
	fx.setup(q)
	field = ShotField.new()
	add_child(field)
	field.setup()
	cam = Camera3D.new()
	add_child(cam)
	focus_w = sim.player.pos
	focus_u = focus_w
	_p_prev = sim.player.pos
	_p_now = _p_prev
	_build_gate()
	_build_threads()
	_build_streaks()
	for i in 6:
		var g := MeshInstance3D.new()
		g.visible = false
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
		_ghosts.append([g, 9.0])
	if sim.kind == "boss":
		base_zoom = 1.34
	zoom = base_zoom
	Stage.frame(cam, place(focus_w), zoom)
	stage.reveal(0.0, place(focus_w))
	stage.follow(place(focus_w), 0.0)
	_sync(0.0)


# ------------------------------------------------------------------ space

## Simulation point to view position, always the copy nearest to the camera.
func place(p: Vector2, y := 0.0) -> Vector3:
	return Space.v3(focus_u + sim.to(focus_w, p), y)


func screen_of(p: Vector2, y := 0.0) -> Vector2:
	return cam.unproject_position(place(p, y))


## Where an object was `alpha` of the way through the current tick.
func _smooth(pos: Vector2, vel: Vector2) -> Vector2:
	return pos - vel * TICK * (1.0 - alpha)


func player_at() -> Vector2:
	return _p_prev + sim.to(_p_prev, _p_now) * alpha


# ------------------------------------------------------------------ main loop

func _process(dt: float) -> void:
	if sim == null:
		return
	dt = minf(dt, 0.1)
	var run := 0.0 if held or not sim.choice.is_empty() else dt
	if intro < 1.0 and not held:
		intro = minf(1.0, intro + dt / 1.5)
		stage.reveal(intro, place(sim.player.pos))
		if intro < 0.55:
			run = 0.0
	if _freeze > 0.0:
		_freeze -= dt
		run = 0.0
	if _slow_t > 0.0:
		_slow_t -= dt
		time_scale = lerpf(time_scale, 0.32, 1.0 - exp(-dt * 14.0))
	else:
		time_scale = move_toward(time_scale, 1.0, dt * 2.2)
	run *= time_scale
	_accum += run
	var guard := 0
	while _accum >= TICK and guard < 5:
		guard += 1
		_accum -= TICK
		inp.clear()
		if pilot.is_valid():
			pilot.call(inp)
		_p_prev = sim.player.pos
		sim.step(inp)
		_p_now = sim.player.pos
		if sim.over:
			break
	if guard >= 5:
		_accum = 0.0
	alpha = clampf(_accum / TICK, 0.0, 1.0)
	if not held:
		now += dt * time_scale
		fx.tick(dt * time_scale)
	_camera(dt)
	_drain()
	_sync(dt * time_scale if not held else 0.0)
	if sim.over:
		if _over_t < 0.0:
			_over_t = 0.0
		_over_t += dt
		if _over_t > 0.35:
			var s := sim
			set_process(false)
			finished.emit(s.won)


func _camera(dt: float) -> void:
	var p := sim.player
	var at := player_at()
	var want := Vector2.ZERO
	if not p.dead and sim.leaving <= 0.0:
		want = p.vel * 0.42 + p.facing() * 34.0 * clampf(1.0 - absf(p.spin) * 0.4, 0.0, 1.0)
		want.x = clampf(want.x, -300.0, 300.0)
		want.y = clampf(want.y, -165.0, 165.0)
	_lead = _lead.lerp(want, 1.0 - exp(-dt * 2.6))
	var target := at + _lead + Vector2(0, -8)
	if sim.leaving > 0.0:
		target = at + sim.to(at, sim.gate_pos) * 0.4
	var step := sim.to(focus_w, target)
	if step.length() > 900.0:                    # never happens in play; keeps restarts sane
		step = Vector2.ZERO
		focus_w = target
	focus_u += step
	focus_w = sim.wrapped(focus_w + step)
	var pace := clampf(p.vel.length() / maxf(1.0, p.max_speed), 0.0, 1.3)
	var wide := minf(1.72, base_zoom * reach)
	if wide != _shaded:                          # fixed while flying, so shadow edges never crawl
		_shaded = wide
		stage.sun.directional_shadow_max_distance = Stage.shade(wide * (1.0 + PULL))
	var z := wide * (1.0 + PULL * minf(pace, 1.0)) * (0.80 if sim.leaving > 0.0 else 1.0)
	z *= lerpf(0.72, 1.0, smoothstep(0.0, 1.0, intro))
	zoom = lerpf(zoom, z, 1.0 - exp(-dt * (1.4 if intro >= 1.0 else 6.0)))
	var f := Space.v3(focus_u)
	shake = maxf(0.0, shake - dt * 1.9)
	var amp := shake * shake * shake_scale
	if amp > 0.0:
		f += Vector3(sin(now * 61.0) * 0.55, 0.0, cos(now * 53.0) * 0.45) * amp
	Stage.frame(cam, f, zoom)
	if amp > 0.0:
		cam.rotate_object_local(Vector3.FORWARD, sin(now * 47.0) * 0.020 * amp)
	stage.follow(Space.v3(focus_u), dt)


func jolt(amount: float) -> void:
	shake = minf(1.0, maxf(shake, amount))
	if amount >= 0.3:
		Controls.rumble(amount * 0.5, amount, 0.06 + amount * 0.26)


# ------------------------------------------------------------------ gate and threads

func _build_gate() -> void:
	gate = Node3D.new()
	add_child(gate)
	var frame := MeshInstance3D.new()
	frame.mesh = ModelBank.thing("gate")
	gate.add_child(frame)
	_gate_parts["frame"] = frame
	for i in 3:
		var r: float = [1.72, 1.25, 0.80][i]
		var m := MeshInstance3D.new()
		m.mesh = ThingView.made("portal%d" % i, func():
			var k := BossKit.whirl(20 + i, r * 0.42, r * 0.74, 5 - i, [Color("#2e7fd6"), Color("#58c8f0"), Color("#d8fbff")][i], [Color("#58c8f0"), Color("#a8f0ff"), Color("#ffffff")][i])
			for j in k.cust.size() / 4:
				k.cust[j * 4 + 3] = PaperKit.LAMP
			return k)
		m.position.y = -0.24 - i * 0.12
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gate.add_child(m)
		_gate_parts["p%d" % i] = m
	var lid := MeshInstance3D.new()
	lid.mesh = ThingView.made("gatelid", func():
		var k := PaperKit.new(91)
		for i in 8:
			var a0 := TAU * (i - 0.5) / 8
			var a1 := TAU * (i + 0.5) / 8
			k.tri(Vector3(0, 0.10, 0), Vector3(cos(a0) * 1.72, -0.06, sin(a0) * 1.72), Vector3(cos(a1) * 1.72, -0.06, sin(a1) * 1.72), Color("#2c3a63") if i % 2 == 0 else Color("#384a7c"))
		GearKit._band(k, Vector3(0, 0.14, -0.22), 0.20, 0.34, PI, TAU, 6, 0.10, [Color("#d8e0ee")], HullKit.INKY)
		k.box(Vector3(0, 0.16, 0.10), Vector3(0.86, 0.14, 0.62), Color("#ffcf33"), Color("#ffdf6a"))
		k.box(Vector3(0, 0.24, 0.12), Vector3(0.12, 0.03, 0.28), HullKit.INKY)
		return k)
	gate.add_child(lid)
	_gate_parts["lid"] = lid
	gate.visible = sim.kind != "endless"


func _sync_gate(dt: float) -> void:
	if not gate.visible:
		return
	_gate_open = move_toward(_gate_open, 1.0 if sim.gate_open else 0.0, dt * 1.3)
	gate.position = place(sim.gate_pos)
	gate.position.y = 0.08 * sin(now * 1.1) - 0.25
	var k := ThingView._ease(_gate_open)
	var lid: MeshInstance3D = _gate_parts["lid"]
	lid.visible = _gate_open < 0.98
	lid.scale = Vector3.ONE * maxf(0.02, 1.0 - _gate_open)
	lid.rotation.y = _gate_open * 3.0
	(_gate_parts["frame"] as Node3D).rotation.y = now * 0.16 * _gate_open
	for i in 3:
		var m: Node3D = _gate_parts["p%d" % i]
		m.visible = _gate_open > 0.02
		m.rotation.y = -now * (0.8 + i * 0.9)
		m.scale = Vector3.ONE * maxf(0.02, k) * (1.0 + 0.04 * sin(now * 4.0 + i))


func _build_threads() -> void:
	var k := PaperKit.new(12)
	k.stock = PaperKit.LAMP
	k.quad(Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5), Color("#fff2cc"))
	_thread = MultiMesh.new()
	_thread.transform_format = MultiMesh.TRANSFORM_3D
	_thread.mesh = k.mesh(Skins.paper())
	_thread.instance_count = 220
	_thread.visible_instance_count = 0
	_thread.custom_aabb = AABB(Vector3(-90000, -60, -90000), Vector3(180000, 120, 180000))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _thread
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_streaks() -> void:
	var k := PaperKit.new(13)
	k.stock = PaperKit.LAMP
	k.tri(Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5), Vector3(0, 0, -0.5), Color("#e8f2ff"))
	_streaks = MultiMesh.new()
	_streaks.transform_format = MultiMesh.TRANSFORM_3D
	_streaks.mesh = k.mesh(Skins.paper())
	_streaks.instance_count = 90 if quality > 0 else 50
	_streaks.visible_instance_count = 0
	_streaks.custom_aabb = _thread.custom_aabb
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _streaks
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Paper dust that hangs in space. The faster the ship, the longer the scratches it leaves.
func _sync_streaks() -> void:
	var v := sim.player.vel
	var k := smoothstep(170.0, 620.0, v.length())
	_streaks.visible_instance_count = 0 if k <= 0.0 else _streaks.instance_count
	if k <= 0.0:
		return
	var room := Vector2(2300, 1500)
	var turn_ := Basis(Vector3.UP, Space.yaw(v.angle()))
	for i in _streaks.instance_count:
		var home := Vector2(fposmod(i * 0.754877, 1.0), fposmod(i * 0.569840, 1.0)) * room
		var at := focus_u + Vector2(fposmod(home.x - focus_u.x, room.x), fposmod(home.y - focus_u.y, room.y)) - room * 0.5
		var far := 0.4 + 0.6 * fposmod(i * 0.381966, 1.0)
		var form := turn_ * Basis.from_scale(Vector3(0.035 + 0.04 * far, 1.0, 0.1 + v.length() * 0.0042 * far * k))
		_streaks.set_instance_transform(i, Transform3D(form, Space.v3(at, -0.6 - 3.0 * (1.0 - far))))


## A running stitch between two points.
func stitch(a: Vector3, b: Vector3, gap := 0.42, width := 0.055, sag := 0.0) -> void:
	var d := b - a
	var far := d.length()
	if far < 0.05:
		return
	var n := mini(int(far / gap) + 1, 60)
	var yaw := atan2(d.x, d.z)
	for i in n:
		if _thread_n >= _thread.instance_count:
			return
		var t := (i + 0.5) / n
		var p := a + d * t
		p.y += sin(t * PI) * -sag + 0.05
		_thread.set_instance_transform(_thread_n, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(width, 1, far / n * 0.62)), p))
		_thread_n += 1


# ------------------------------------------------------------------ keeping nodes in step

func _sync(dt: float) -> void:
	_sync_gate(dt)
	_sync_things(dt)
	_sync_crafts(dt)
	_sync_shots()
	_sync_beams()
	_sync_threads()
	_sync_streaks()
	_sync_ghosts(dt)
	_trouble(dt)


func _sync_things(dt: float) -> void:
	var seen := {}
	for f in sim.files:
		var v: ThingView = things.get(f.id)
		if v == null:
			v = _new_thing(f.id)
			v.make_file(f)
		seen[f.id] = true
		if f.carrier and crafts.has(f.carrier.id):
			var cv: CraftView = crafts[f.carrier.id]
			var back := cv.position - Vector3(cos(f.carrier.a), 0, sin(f.carrier.a)) * ((f.carrier.r + 22.0) / Space.PX)
			v.position = v.position.lerp(back, 1.0 - exp(-dt * 12.0)) if v.position.distance_to(back) < 3.0 else back
		else:
			v.position = place(_smooth(f.pos, f.vel))
		v.sync_file(f, now, dt)
	for c in sim.pickups:
		var v: ThingView = things.get(c.id)
		if v == null:
			v = _new_thing(c.id)
			v.make_pickup(c)
		seen[c.id] = true
		v.position = place(_smooth(c.pos, c.vel))
		v.sync_pickup(c, now, dt)
	for h in sim.hazards:
		var v: ThingView = things.get(h.id)
		if v == null:
			v = _new_thing(h.id)
			v.make_hazard(h, _rock_tint(h.id))
		seen[h.id] = true
		v.position = place(_smooth(h.pos, h.vel) if h.kind != "sentry" else h.pos, 0.0 if h.kind != "cloud" else 0.0)
		v.sync_hazard(h, now, dt, sim.t)
	for m in sim.markers:
		var v: ThingView = things.get(m.id)
		if v == null:
			v = _new_thing(m.id)
			v.make_marker(m)
		if v.gone:
			continue
		seen[m.id] = true
		v.position = place(m.pos, -0.15)
		v.sync_marker(m, now, dt, sim)
	for id in things.keys():
		if not seen.has(id):
			(things[id] as Node).queue_free()
			things.erase(id)


func _new_thing(id: int) -> ThingView:
	var v := ThingView.new()
	add_child(v)
	things[id] = v
	return v


func _rock_tint(id: int) -> Color:
	var tints: Array = stage.biome.get("cosmos", {}).get("rock", ["#b7ab9c", "#a79aa6", "#d0c3a8"])
	return Color(str(tints[id % tints.size()])).lightened(0.12)


func _sync_crafts(dt: float) -> void:
	field.begin()
	var seen := {}
	var list: Array = sim.ships.duplicate()
	if not sim.player.dead:
		list.append(sim.player)
	_trail_t -= dt
	_npc_trail_t -= dt
	var lay := _trail_t <= 0.0 and dt > 0.0
	var lay_npc := _npc_trail_t <= 0.0 and dt > 0.0
	if lay: _trail_t = 0.036
	if lay_npc: _npc_trail_t = [0.16, 0.10, 0.07][quality]
	for c: Craft in list:
		var v: CraftView = crafts.get(c.id)
		if v == null:
			v = CraftView.new()
			add_child(v)
			v.setup(c, _livery)
			crafts[c.id] = v
			if sim.t < 0.2 and not c.is_player:
				v.birth = 1.0
		seen[c.id] = true
		var at: Vector2
		if c.is_player:
			at = player_at()
		else:
			var before: Vector2 = c.get_meta("p", c.pos)
			at = before + sim.to(before, c.pos) * alpha
		var pos := place(at)
		if c.is_player and sim.leaving > 0.0:
			var k := smoothstep(0.35, 1.1, sim.leaving)
			pos.y -= k * 1.6
			v.scale = Vector3.ONE * lerpf(1.0, 0.12, k)
			v.fold = k
		var look := sim.to(c.pos, sim.player.pos).normalized() if c.boss != "" else Vector2.ZERO
		v.refresh(pos, c.a, dt, now, look)
		if c.is_player:
			v.visible = c.invuln <= 0.0 or c.fold_t > 0.0 or sim.leaving > 0.0 or intro < 1.0 or fposmod(now, 0.18) < 0.13
		_jets(v, c, dt, lay if c.is_player else lay_npc)
	for id in crafts.keys():
		if not seen.has(id):
			(crafts[id] as Node).queue_free()
			crafts.erase(id)
	field_shots()
	field.finish()


func _jets(v: CraftView, c: Craft, _dt: float, lay: bool) -> void:
	var power := c.thrust
	if c.fold_t > 0.0:
		power = 1.4
	if c.is_player and c.fuel <= 0.0:
		power *= 0.5 if fposmod(now, 0.3) < 0.15 else 0.1
	var ion := c.is_player and c.fold_t > 0.0
	var tint := JET_WARM if not ion else JET_ION
	if not c.is_player and not c.angry and c.boss == "":
		tint = JET_WARM.lerp(Color("#ffd76a"), 0.5)
	for i in v.jets.size():
		var p: Vector3 = v.jets[i][0]
		var r: float = v.jets[i][1]
		var xf := v.body.global_transform * Transform3D(Basis.IDENTITY, p)
		field.flame(xf, r * 2.3, (0.45 + power * 1.25) * maxf(0.5, r * 5.0), tint, power, v.seed_ + i * 0.31)
		if lay and power > 0.25 and c.veil < 0.5:
			var back := Vector3(-cos(c.a), 0, -sin(c.a))
			var color := c.color.lerp(Color.WHITE, 0.45) if not c.is_player else (Color("#ffe9b8") if not ion else Color("#b8f6ff"))
			fx.emit(PaperFx.DASH, xf.origin + back * (0.25 + 0.3 * power), back * 0.8 + Space.v3(c.vel) * 0.10, Vector2(0.26 if c.is_player else 0.19, 0.06), 1.05 if c.is_player else 0.6, color, 0.35, 1.0, 0.0, 0.0, Space.yaw(c.a))


func field_shots() -> void:
	for b in sim.shots:
		var at := _smooth(b.pos, b.vel)
		var pos := place(at, 0.05)
		match b.kind:
			"dart":
				field.shot("dart", pos, b.vel.angle(), 1.15)
				var xf := Transform3D(Basis(Vector3.UP, Space.yaw(b.vel.angle())), pos) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.36))
				field.flame(xf, 0.22, 0.8, JET_WARM, 1.0, 0.4)
				if fposmod(b.age, 0.05) < 0.018 and not held:
					fx.emit(PaperFx.PUFF, pos, Vector3.ZERO, Vector2(0.10, 0.24), 0.5, Color("#f4e8d6"), 0.15, 0.0, 0.0, 0.5, b.age * 9.0)
			"glob": field.shot("glob", pos, b.vel.angle(), (0.9 + 0.12 * sin(now * 19.0 + b.pos.x)) * b.r / 10.0 * 1.12)
			"kite", "scrap", "stamp": field.shot(b.kind, pos, b.vel.angle(), 1.05, now * 9.0)
			"feather": field.shot("feather", pos, b.vel.angle(), 1.1, sin(now * 14.0 + b.pos.y) * 0.25)
			"strip": field.shot("strip", pos, b.vel.angle(), 1.1, sin(now * 11.0 + b.pos.x) * 0.5)
			_: field.shot(b.kind, pos, b.vel.angle(), 1.1)


func _sync_shots() -> void:
	pass


func _sync_beams() -> void:
	var n := 0
	for bm in sim.beams:
		if bm.owner == null or not crafts.has(bm.owner.id):
			continue
		_beam(n, bm.owner, bm.length, 0.62, clampf(bm.life * 4.0, 0.0, 1.0), Color("#a8f4ff") if not bm.owner.angry else Color("#ff9a8a"))
		n += 1
	for s in sim.ships:
		if s.beam_state == "charging" and crafts.has(s.id):
			var k := clampf(1.0 - s.beam_t / 1.3, 0.0, 1.0)
			_beam(n, s, 980.0, 0.05 + 0.05 * k, 0.35 + 0.5 * k, Color("#ff7a6a"))
			if fposmod(now, 0.07) < 0.03 and not held:
				var v: CraftView = crafts[s.id]
				var mouth := v.world(v.muzzles[0] if not v.muzzles.is_empty() else Vector3(0, 0, -1))
				var off := Vector3(fx.rnd(-1, 1), 0.1, fx.rnd(-1, 1)).normalized() * 1.1
				fx.emit(PaperFx.SPARK, mouth + off, -off * 3.0, Vector2(0.10, 0.22), 0.3, Color("#c8fbff"), 1.0, 0.0, 0.0, 0.0, atan2(off.x, off.z))
			n += 1
	for i in range(n, _beam_pool.size()):
		_beam_pool[i].visible = false


func _beam(i: int, owner_: Craft, length: float, width: float, strength: float, tint: Color) -> void:
	while _beam_pool.size() <= i:
		var mi := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(1, 1)
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/beam.gdshader")
		q.material = mat
		mi.mesh = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_beam_pool.append(mi)
	var mi := _beam_pool[i]
	mi.visible = true
	var v: CraftView = crafts[owner_.id]
	var mouth := v.world(v.muzzles[0] if not v.muzzles.is_empty() else Vector3(0, 0, -1))
	mouth.y = 0.12
	var dir := Vector3(cos(owner_.a), 0, sin(owner_.a))
	var l := length / Space.PX
	mi.position = mouth + dir * l * 0.5
	mi.rotation = Vector3(0, atan2(dir.x, dir.z), 0)
	mi.scale = Vector3(width * 2.0, 1, l)
	Skins.tune(mi, "tint", Vector4(tint.r, tint.g, tint.b, 1))
	Skins.tune(mi, "beam", Vector4(strength, l, 0, 0))


func _sync_threads() -> void:
	_thread_n = 0
	var m := sim.mission
	match sim.kind:
		"rescue":
			var a := place(player_at()) - Vector3(cos(sim.player.a), 0, sin(sim.player.a)) * 0.45
			for pod in m.towed:
				var b := place(pod.pos, 0.0)
				stitch(a, b, 0.26, 0.05, 0.18)
				a = b
		"courier":
			if m.linked and not m.delivered and m.ship and crafts.has(m.ship.id):
				stitch(place(player_at()), (crafts[m.ship.id] as CraftView).position, 0.34, 0.05, 0.15)
		"defrag":
			var last := Vector3.INF
			for b in m.blocks():
				if b.done:
					var p := place(b.pos, -0.25)
					if last != Vector3.INF and last.distance_to(p) < 45.0:
						stitch(last, p, 0.5, 0.09)
					last = p
			if m.next > 0 and m.next < 5 and last != Vector3.INF:
				stitch(last, place(player_at(), -0.05), 0.5, 0.06, 0.2)
	for s in sim.ships:
		if s.cargo and crafts.has(s.id) and things.has(s.cargo.id):
			stitch((crafts[s.id] as CraftView).position, (things[s.cargo.id] as Node3D).position, 0.2, 0.045)
	_thread.visible_instance_count = _thread_n


func _sync_ghosts(dt: float) -> void:
	var p := sim.player
	_ghost_t -= dt
	if p.fold_t > 0.0 and _ghost_t <= 0.0 and crafts.has(p.id):
		_ghost_t = 0.055
		var v: CraftView = crafts[p.id]
		var pick: Array = _ghosts[0]
		for g in _ghosts:
			if g[1] > pick[1]:
				pick = g
		var mi: MeshInstance3D = pick[0]
		mi.mesh = v.meshes[0].mesh
		mi.global_transform = v.body.global_transform
		pick[1] = 0.0
	for g in _ghosts:
		g[1] += dt
		var mi: MeshInstance3D = g[0]
		var k: float = g[1] / 0.42
		mi.visible = k < 1.0
		if mi.visible:
			Skins.tune(mi, "state", Vector4(1.0, 0, 0, 0.75 * (1.0 - k * 0.6)))
			Skins.tune(mi, "motion", Vector4(0, 0, 0.2, 0.25 + 0.75 * k))


## Rolling estimate of danger, used to mix the combat layer into the music.
func _trouble(dt: float) -> void:
	var want := 0.0
	for s in sim.ships:
		if PilotAI.is_hostile(sim, s):
			var d := sim.dist(s.pos, sim.player.pos)
			want += clampf(1.25 - d / 720.0, 0.0, 1.0) * (0.55 if s.boss == "" else 1.0)
	if sim.t - sim.player.hurt_at < 3.0:
		want += 0.4
	if sim.kind in ["boss", "duel"] or (sim.kind == "endless" and sim.mission.fighting):
		want = maxf(want, 0.75)
	want = minf(1.0, want)
	intensity = move_toward(intensity, want, dt * (0.9 if want > intensity else 0.22))
	# damage smoke
	var p := sim.player
	_smoke_t -= dt
	if not p.dead and p.health() < 0.42 and _smoke_t <= 0.0 and dt > 0.0:
		_smoke_t = 0.09 + 0.12 * p.health()
		fx.smoke(place(player_at()), 1, Color("#6a5a68"), 0.5, 0.34, 0.9)
		if p.health() < 0.22:
			fx.emit(PaperFx.SPARK, place(player_at(), 0.2), Vector3(fx.rnd(-2, 2), 1.0, fx.rnd(-2, 2)), Vector2(0.18, 0.05), 0.4, Color("#ff9a4a"), 1.0, 1.0)
	if p.jammed and dt > 0.0 and fposmod(now, 0.09) < dt:
		fx.smoke(place(player_at() + p.facing() * p.r, 0.15), 1, Color("#eef4f8"), 0.7, 0.26, 0.6, 0.25)


# ------------------------------------------------------------------ events

func _drain() -> void:
	if sim.events.is_empty():
		return
	var list := sim.events.duplicate()
	sim.events.clear()
	for e in list:
		_react(e)
		told.emit(e)


func _color_of(id: int) -> Array:
	if crafts.has(id):
		var c: Craft = (crafts[id] as CraftView).craft
		if c.is_player:
			return [Color(str(_livery[0])), Color(str(_livery[1])), Color(str(_livery[2]))]
		return [c.color, c.color.lightened(0.45), Color("#fbf0d8"), c.color.darkened(0.35)]
	return [Color("#fbf0d8"), Color("#d8c8a8")]


func _snd(id: String, pos: Vector2, vol := 1.0, pitch := 1.0) -> void:
	Sound.at(id, sim.to(focus_w, pos), vol, pitch)


func _react(e: Dictionary) -> void:
	var pos: Vector2 = e.get("pos", sim.player.pos)
	var at := place(pos)
	var pv: CraftView = crafts.get(sim.player.id)
	match str(e["k"]):
		"shot": _on_shot(e, pos)
		"hit":
			var v: CraftView = crafts.get(e["id"])
			if v: v.hit()
			var c: Color = e["color"]
			fx.confetti(at, 4 if e["n"] < 12 else 8, [c, c.lightened(0.5), Color("#fbf0d8")], 3.4, 0.16, Vector3.ZERO, 0.55)
			fx.sparks(at, 4, Color("#fff3c0"), 6.0, 0.24)
			_snd("hit", pos, 0.75 if e["mine"] else 0.4, fx.rnd(0.92, 1.1))
			if e["mine"] and e["n"] >= 24.0: jolt(0.16)
		"guard":
			fx.sparks(at, 6, Color("#e8a8ff"), 5.0, 0.26)
			var v: CraftView = crafts.get(e["id"])
			if v: v.shield_hit()
			_snd("shield", pos, 0.5, 1.25)
		"boom": _on_boom(e, pos, at)
		"hurt":
			jolt(0.24 + minf(0.45, float(e["n"]) * 0.028))
			if pv and e["hull"] > 0.4:
				pv.hit()
				fx.confetti(place(player_at()), 5 + int(e["hull"]), _color_of(sim.player.id), 3.6, 0.18, Vector3.ZERO, 0.8)
			if e["what"] != "beam" or fposmod(now, 0.12) < 0.03:
				_snd("hurt", pos, clampf(0.35 + float(e["hull"]) * 0.05, 0.3, 1.0), fx.rnd(0.94, 1.06))
			if float(e["n"]) >= 7.0: _freeze = maxf(_freeze, 0.035)
		"shield":
			if pv: pv.shield_hit(e["broke"])
			_snd("shield_down" if e["broke"] else "shield", pos, 0.9 if e["broke"] else 0.6, fx.rnd(0.96, 1.05))
			if e["broke"]:
				fx.ring(at, 0.6, 1.9, 0.35, Color("#8fe6ff"))
				fx.confetti(at, 12, [Color("#8fe6ff"), Color("#d8fbff")], 4.5, 0.2)
		"fold":
			if not e.get("npc", false):
				fx.ring(at, 0.3, 1.7, 0.30, Color("#b8f6ff"), 0.8)
				fx.sparks(at, 12, Color("#d8fbff"), 8.0, 0.4, Space.v3(sim.player.vel) * -0.2)
				_snd("fold", pos, 0.9, fx.rnd(0.97, 1.04))
				jolt(0.12)
			else:
				fx.ring(at, 0.3, 1.1, 0.25, Color("#ffe2b0"), 0.5)
				_snd("fold", pos, 0.35, 1.2)
		"crush":
			fx.star(at + Vector3(0, 0.4, 0), 1.1, 0.18, Color("#fff0c0"))
			_snd("heavy", pos, 0.8, 0.8)
			jolt(0.4)
			_freeze = 0.05
		"burst":
			var r: float = e["r"] / Space.PX
			fx.star(at + Vector3(0, 0.4, 0), r * 0.85, 0.22, Color("#ffd27a"), 0.9)
			fx.ring(at, r * 0.3, r, 0.30, Color("#fff0c8"), 0.6)
			fx.confetti(at, 9, [Color("#fbf0d8"), Color("#e0483a")], 6.0, 0.2)
			fx.smoke(at, 3, Color("#8a7a88"), 1.6, 0.5, 0.7)
			_snd("burst", pos, 0.8, fx.rnd(0.92, 1.08))
			if e["kind"] == "mine": jolt(0.35)
		"chip":
			fx.confetti(at, 3, [_rock_tint(int(e["id"])), Color("#fbf0d8")], 2.6, 0.13, Vector3.ZERO, 0.5)
			_snd("hit_rock", pos, 0.45, fx.rnd(0.9, 1.15))
		"crack":
			var r: float = e["r"] / Space.PX
			if e["kind"] == "rock":
				fx.confetti(at, int(12 + r * 8), [_rock_tint(int(e["id"])), _rock_tint(int(e["id"]) + 1), Color("#fbf0d8")], 4.2, 0.30, Vector3.ZERO, 1.0)
				fx.smoke(at, 4, Color("#b8aa9c"), 1.5, 0.6, 0.8)
				_snd("crack", pos, 0.8, fx.rnd(0.9, 1.1))
				if sim.dist(pos, sim.player.pos) < 260.0: jolt(0.22)
			elif e["kind"] == "sentry":
				fx.wreck(at, [Color("#d8453a"), Color("#55617d"), Color("#ffb347")], 1.0)
				_snd("boom_m", pos, 0.9)
				jolt(0.35)
		"file":
			if e["blotted"]:
				fx.smoke(at, 6, Color("#5a1a5e"), 2.2, 0.7, 0.8)
				fx.confetti(at, 12, [Color("#ff4f9a"), Color("#2a0a2e")], 4.5, 0.22)
				_snd("ink", pos, 1.0)
				jolt(0.4)
			else:
				fx.ring(at, 0.3, 1.5, 0.35, Color("#ffe19c"), 0.8)
				fx.confetti(at, 10, [Color("#fbf0d8"), Color("#ffe19c"), Color("#8fd8ea")], 3.6, 0.18)
				_snd("file", pos, 0.95, 1.0 + 0.035 * mini(8, sim.stats["files"]))
		"pickup": _on_pickup(e, pos, at)
		"scratch":
			fx.confetti(at, 3, [Color("#fbf0d8")], 2.4, 0.13)
			if things.has(e["id"]): (things[e["id"]] as ThingView).flash = 0.8
			_snd("scratch", pos, 0.5)
		"blot":
			fx.confetti(at, 4, [Color("#ff4f9a"), Color("#5a1a5e")], 2.8, 0.15)
			if things.has(e["id"]): (things[e["id"]] as ThingView).flash = 0.6
			_snd("hit", pos, 0.5, 0.8)
		"clean":
			fx.ring(at, 0.3, 1.6, 0.4, Color("#a8ffd8"), 0.8)
			fx.confetti(at, 14, [Color("#ff4f9a"), Color("#5a1a5e"), Color("#a8ffd8")], 4.0, 0.2)
			_snd("clean", pos, 0.9)
		"spread":
			fx.smoke(at, 4, Color("#5a1a5e"), 1.4, 0.5, 0.8)
			_snd("ink", pos, 0.6, 1.2)
		"shred":
			fx.ribbons(at, 9, [Color("#fbf0d8"), Color("#e8dcc0")], 4.5, 0.6)
			_snd("shred", pos, 0.9)
		"arrive":
			fx.ring(at, 1.5, 0.2, 0.42, Color("#d8fbff"), 0.6)
			fx.confetti(at, 6, [Color("#fbf0d8"), Color("#d8fbff")], 3.0, 0.16)
			_snd("arrive", pos, 0.5)
		"depart":
			fx.ring(at, 0.3, 1.8, 0.35, Color("#d8fbff"), 0.6)
			fx.sparks(at, 10, Color("#d8fbff"), 8.0, 0.35, Space.v3(Vector2.from_angle(e["a"])) * 200.0)
			_snd("depart", pos, 0.55)
		"gate":
			fx.ring(at, 0.8, 5.0, 0.7, Color("#a8f0ff"), 0.9)
			fx.confetti(at, 22, [Color("#a8f0ff"), Color("#ffcf33"), Color("#fbf0d8")], 6.0, 0.24)
			Sound.play("gate_open", 0.9)
		"leave":
			Sound.play("gate_enter", 1.0)
			fx.ring(place(sim.gate_pos), 3.0, 0.4, 0.6, Color("#d8fbff"), 0.9)
		"end":
			if e["won"]:
				fx.ring(place(sim.gate_pos), 0.3, 4.0, 0.5, Color("#ffffff"), 1.0)
		"pulse":
			fx.ring(at, 0.6, float(e["r"]) / Space.PX, 0.42, Color("#8fe6ff"), 1.0)
			fx.ring(at, 0.4, float(e["r"]) / Space.PX * 0.8, 0.50, Color("#ffffff"), 0.8)
			fx.sparks(at, 26, Color("#c8fbff"), 15.0, 0.5)
			Sound.play("pulse", 0.95)
			jolt(0.3)
		"fade":
			fx.confetti(at, 5, [Color("#dff2f4")], 2.5, 0.16)
		"jam": Sound.play("jam", 0.9)
		"cool": Sound.play("cool", 0.6)
		"dry": Sound.play("dry", 0.5)
		"bump":
			var hard := clampf(float(e.get("n", 150.0)) / 600.0, 0.0, 1.0)
			fx.sparks(at, 5 + int(20 * hard), Color("#ffe6b0"), 4.0 + 9.0 * hard, 0.22 + 0.2 * hard)
			_snd("bump", pos, 0.55 + 0.45 * hard, fx.rnd(1.05, 1.2) - 0.3 * hard)
			if hard > 0.45:
				fx.ring(at, 0.3, 1.4 + 1.4 * hard, 0.3, Color("#fff2cc"), 0.7)
				_freeze = maxf(_freeze, 0.045)
			jolt(0.2 + 0.6 * hard)
		"boing":
			fx.ring(at, 0.4, 2.2, 0.3, Color("#ffd23f"), 0.9)
			fx.sparks(at, 10, Color("#fff2b0"), 9.0, 0.3)
			_snd("bump", pos, 0.9, fx.rnd(1.5, 1.7))
			jolt(0.35)
		"tick": _snd("tick", pos, 0.6) if Sound.has("tick") else _snd("ui_move", pos, 0.8, 1.6)
		"ink":
			fx.smoke(at, 3, Color("#38195a"), 1.0, 0.5, 0.7)
			_snd("ink", pos, 0.7, 0.9)
		"splash":
			fx.smoke(at, 6, Color("#38195a"), 2.4, 0.8, 0.7)
			_snd("ink", pos, 0.8, 0.8)
		"fizzle": fx.confetti(at, 3, [Color("#ffe19c")], 1.6, 0.12)
		"found":
			fx.confetti(at, 20, [Color("#ffd23f"), Color("#fbf0d8"), Color("#8fd8ea")], 5.0, 0.22)
			fx.ring(at, 0.4, 2.0, 0.4, Color("#ffd98a"), 0.7)
			_snd("cache", pos, 0.9)
		"disk":
			fx.star(at + Vector3(0, 0.6, 0), 2.4, 0.5, Color("#ffe07a"), 1.0)
			fx.ring(at, 0.5, 4.0, 0.7, Color("#ffd23f"), 1.0)
			fx.confetti(at, 34, [Color("#ffd23f"), Color("#fff0b0"), Color("#e0483a")], 7.0, 0.26, Vector3.ZERO, 1.6)
			Sound.play("disk", 1.0)
			_slow_t = 0.45
		"hook":
			fx.ring(at, 0.3, 1.4, 0.35, Color("#ffd98a"), 0.7)
			Sound.play("hook", 0.9)
		"stitch": _snd("stitch", pos, 0.7)
		"mended":
			fx.ring(at, 0.6, 3.4, 0.55, Color("#a8ffc8"), 0.8)
			fx.confetti(at, 20, [Color("#a8ffc8"), Color("#fbf0d8"), Color("#8fb4ff")], 5.0, 0.22)
			Sound.play("mended", 0.9)
		"ping":
			fx.ring(at, 0.3, 3.2, 0.7, Color("#8ff0dc"), 0.7)
			_snd("ping", pos, 0.9)
		"scan": _snd("scan", pos, 0.8)
		"resolved":
			fx.ring(at, 3.0, 0.4, 0.4, Color("#8ff0dc"), 0.8)
			fx.confetti(at, 16, [Color("#8ff0dc"), Color("#fbf0d8")], 4.4, 0.2)
			Sound.play("cache" if e["what"] != "decoy" else "alert", 0.9)
		"link":
			fx.ring(at, 0.6, 2.6, 0.45, Color("#ffffff"), 0.8)
			fx.confetti(at, 16, [Color(GearKit.BLOCK_TINTS[(int(e["n"]) - 1) % 5]), Color("#fbf0d8")], 5.0, 0.22)
			Sound.play("link", 0.9, 1.0 + 0.10 * (int(e["n"]) - 1))
		"wrong": _snd("ui_deny", pos, 0.6)
		"count": Sound.play("count" if e["n"] > 0 else "go", 0.9)
		"ring":
			if things.has(e["id"]): (things[e["id"]] as ThingView).flash = 1.0
			fx.ring(at, 1.8, 3.6, 0.4, Color("#ffe19c"), 0.8)
			fx.confetti(at, 16, [Color("#e0483a"), Color("#ffd23f"), Color("#fbf0d8")], 6.0, 0.2, Space.v3(sim.player.vel) * 0.5)
			Sound.play("ring", 0.9, 1.0 + 0.04 * int(e["n"]))
		"hole":
			fx.ring(at, 4.5, 0.4, 0.9, Color("#ff9a6a"), 0.8)
			Sound.play("hole", 1.0)
			jolt(0.5)
		"hole_shut":
			fx.ring(at, 3.0, 0.2, 0.6, Color("#ff9a6a"), 0.9)
			Sound.play("gate_open", 0.7, 0.7)
		"champion":
			fx.ring(at, 0.5, 4.0, 0.6, Color("#ffd23f"), 0.8)
			Sound.play("horn", 0.95)
		"wave":
			Sound.play("wave", 0.9)
		"wave_clear":
			Sound.play("disk", 0.6, 1.15)
			fx.confetti(place(player_at()), 24, [Color("#ffd23f"), Color("#6fdcc0"), Color("#fbf0d8")], 6.0, 0.22)
		"boss_stage":
			fx.star(at + Vector3(0, 1.4, 0), 3.4, 0.35, Color("#ff7ab0"), 0.9)
			fx.ring(at, 1.5, 8.0, 0.8, Color("#ff4f9a"), 0.7)
			fx.smoke(at, 10, Color("#5a1a5e"), 4.0, 1.4, 1.1)
			Sound.play("roar", 1.0, 1.0 - 0.08 * int(e["stage"]))
			jolt(0.9)
			_freeze = 0.09
			_slow_t = 0.5
		"boss_shield": Sound.play("ink", 0.9, 0.7)
		"boss_open":
			fx.ring(at, 3.0, 0.5, 0.5, Color("#ffd0e4"), 0.8)
			Sound.play("cry", 0.9)
		"lunge": _snd("lunge", pos, 0.8)
		"poise": _snd("cry", pos, 0.9)
		"dive":
			_snd("lunge", pos, 1.0, 0.8)
			fx.ring(at, 0.6, 2.4, 0.3, Color("#ffe9b8"), 0.6)
		"brood": _snd("cry", pos, 0.6, 1.5)
		"suck": _snd("suck", pos, 1.0)
		"beam": _snd("beam", pos, 0.9)
		"charge": _snd("charge", pos, 0.7)
		"crime": Sound.play("crime", 0.9)
		"bought": Sound.play("ui_buy", 0.8)
		"deny": Sound.play("ui_deny", 0.8)
		"grab": _snd("hook", pos, 0.45, 1.3)
		"drop": fx.confetti(at, 6, [Color("#fbf0d8")], 2.4, 0.16)
		"say":
			var team := str(e["team"])
			Sound.play("say_law" if team == "Registry" else ("say_rough" if team in ["Tatterjacks", "Silverfish"] else ("say_odd" if team in ["Pulpkin", "Unbound"] else "say_soft")), 0.5, fx.rnd(0.94, 1.08))


func _on_shot(e: Dictionary, pos: Vector2) -> void:
	var by := str(e["by"])
	var kind := str(e["kind"])
	var a: float = e["a"]
	var dir := Vector3(cos(a), 0, sin(a))
	if by == "player":
		var v: CraftView = crafts.get(sim.player.id)
		if v == null: return
		var mouths: Array = v.muzzles if not v.muzzles.is_empty() else [Vector3(0, 0, -1)]
		var vel := Space.v3(sim.player.vel)
		for m in mouths:
			var w := v.world(m)
			fx.star(w + dir * 0.12, 0.42 if kind != "heavy" else 0.75, 0.075, Color("#c8fbff") if kind != "heavy" else Color("#ffe066"), 1.0)
		var tip := place(player_at() + sim.player.facing() * (sim.player.r + 8.0), 0.1)
		if kind == "dart":
			fx.smoke(tip, 3, Color("#f4e8d6"), 1.2, 0.4, 0.5, 0.2)
			Sound.play("dart", 0.85, fx.rnd(0.96, 1.05))
			jolt(0.12)
		else:
			# spent casings
			var side := dir.cross(Vector3.UP) * (1.0 if fx.rnd(0, 1) < 0.5 else -1.0)
			fx.emit(PaperFx.SHARD, tip - dir * 0.5, vel + side * 2.4 + Vector3(0, 2.0, 0), Vector2(0.12, 0.08), 0.6, Color("#ffe19c"), 0.2, 0.6, -9.0, 4.0, 0.0, 14.0)
			match kind:
				"rapid": Sound.play("punch", 0.55, fx.rnd(0.94, 1.08))
				"heavy":
					Sound.play("heavy", 0.85, fx.rnd(0.95, 1.05))
					jolt(0.18)
				_: Sound.play("staple", 0.62, fx.rnd(0.95, 1.06))
		return
	var from := pos + Vector2.from_angle(a) * 24.0
	fx.star(place(from, 0.15), 0.36, 0.08, Color("#ffd0a0"), 0.9)
	match kind:
		"glob": _snd("glob", pos, 0.8, fx.rnd(0.9, 1.1))
		"feather": _snd("feather", pos, 0.8)
		"strip": _snd("shred", pos, 0.6, 1.3)
		"lantern", "lance", "sentry": _snd("foe_heavy", pos, 0.55, fx.rnd(0.94, 1.08))
		_: _snd("foe_shot", pos, 0.45, fx.rnd(0.9, 1.12))


func _on_boom(e: Dictionary, pos: Vector2, at: Vector3) -> void:
	var size: float = clampf(e["size"], 0.45, 3.4)
	var vel := Space.v3(e.get("vel", Vector2.ZERO))
	var colors := _color_of(e["id"])
	var near := 1.0 - clampf(sim.dist(pos, sim.player.pos) / 900.0, 0.0, 1.0)
	fx.wreck(at, colors, size, vel)
	if size < 0.6:
		_snd("boom_s", pos, 0.6, fx.rnd(1.0, 1.2))
		return
	if e.get("player", false):
		fx.wreck(at + Vector3(0.4, 0.3, 0.2), colors, 1.3, vel * 0.3)
		fx.ribbons(at, 14, colors, 7.0, 0.9)
		Sound.play("boom_l", 1.0)
		jolt(1.0)
		_freeze = 0.11
		_slow_t = 1.3
		return
	_snd("boom_l" if size > 1.8 else "boom_m", pos, 0.95, fx.rnd(0.92, 1.08))
	jolt(0.18 + 0.5 * near * minf(1.4, size))
	if e.get("mine", false) and near > 0.3:
		_freeze = maxf(_freeze, 0.045)
	if str(e.get("boss", "")) in ["blot", "crane", "shredder"]:
		_slow_t = 1.4
		jolt(1.0)
		for i in 5:
			var o := Vector3(fx.rnd(-2, 2), fx.rnd(0, 0.8), fx.rnd(-2, 2))
			fx.wreck(at + o, colors + [Color("#ffd23f")], 1.4, o * 1.5)
		fx.ring(at, 1.0, 11.0, 1.1, Color("#ffffff"), 0.9)


func _on_pickup(e: Dictionary, pos: Vector2, at: Vector3) -> void:
	var c: Color = {"star": Color("#ffcb3a"), "fuel": Color("#5cc4ff"), "tape": Color("#ff8b7a"), "darts": Color("#e0483a"), "alloy": Color("#c4d3e8"),
		"circuits": Color("#58d890"), "data": Color("#a98af0"), "disk": Color("#ffd23f")}.get(e["kind"], Color.WHITE)
	fx.confetti(at, 5, [c, c.lightened(0.5)], 3.0, 0.15)
	fx.ring(at, 0.2, 0.95, 0.25, c, 0.8)
	match str(e["kind"]):
		"star": _snd("star", pos, 0.6, fx.rnd(0.96, 1.12))
		"fuel": _snd("fuel", pos, 0.8)
		"tape": _snd("tape", pos, 0.8)
		"darts": _snd("darts", pos, 0.8)
		"disk": pass
		_: _snd("salvage", pos, 0.85)
