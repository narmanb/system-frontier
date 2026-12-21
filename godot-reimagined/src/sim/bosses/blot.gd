class_name Blot
extends RefCounted
## The Blot, source of the infection. Three stages: it spits globs and spills ink; it hides
## behind splotches that must be popped; then it floods the sector with spiralling ink.


static func spawn(sim: SectorSim, at: Vector2) -> Craft:
	var s := Craft.new()
	s.id = sim._id()
	s.boss = "blot"
	s.mind = "boss"
	s.team = "Blot"
	s.name = "The Blot"
	s.kit = "boss:blot"
	s.color = Color("#ff2f6e")
	s.pos = sim.wrapped(at)
	s.r = 62.0
	s.scale = 1.0
	s.max_hull = 900.0 * clampf(sim.difficulty, 0.8, 1.3)
	s.hull = s.max_hull
	s.accel = 60.0
	s.max_speed = 95.0
	s.turn = 1.2
	s.damage = 6.5
	s.timer = 2.4
	s.timer2 = 5.0
	s.born = sim.t
	sim.ships.append(s)
	return s


static func step(sim: SectorSim, s: Craft, dt: float) -> void:
	var p := sim.player
	var d := sim.to(s.pos, p.pos)
	var far := d.length()
	s.a = rotate_toward(s.a, d.angle() + sin(sim.t / 0.9) * 0.4, dt * s.turn)
	var want := d.normalized() if far > 330.0 else (d.orthogonal().normalized() * (1.0 if sin(sim.t * 0.21) > 0.0 else -1.0))
	s.vel += want * s.accel * dt * (1.4 if s.stage == 2 else 1.0)
	s.timer -= dt
	s.timer2 -= dt
	if s.stage == 0 and s.health() < 0.66:
		s.stage = 1
		s.timer = 1.6
		_shield(sim, s, 4)
		_spill(sim, s)
		sim.tell("boss_stage", {"id": s.id, "stage": 1, "pos": s.pos})
	elif s.stage == 1 and s.health() < 0.33:
		s.stage = 2
		s.shielded = false
		s.timer = 1.4
		s.phase_t = 0.0
		_spill(sim, s)
		sim.tell("boss_stage", {"id": s.id, "stage": 2, "pos": s.pos})
	if s.stage == 1:
		var alive := 0
		for o in sim.ships:
			if o.boss == "splotch" and not o.dead:
				alive += 1
		if s.shielded and alive == 0:
			s.shielded = false
			s.cd = 13.0
			s.stun = 0.0
			sim.tell("boss_open", {"id": s.id, "pos": s.pos})
			sim.note("Its skin is thin. Now!", "blot", 3.0)
		elif not s.shielded and s.cd <= 0.0:
			_shield(sim, s, 3)
	if s.timer <= 0.0 and far < 1100.0 and not p.dead:
		match s.stage:
			0: _spit(sim, s, 3, 0.22, 1.9)
			1: _spit(sim, s, 2 if s.shielded else 5, 0.28, 2.3)
			2: _spiral(sim, s)
	if s.timer2 <= 0.0 and not p.dead:
		s.timer2 = [6.0, 7.5, 5.0][s.stage]
		var n := 0
		for h in sim.hazards:
			if h.kind == "cloud": n += 1
		if n < 9:
			var at := p.pos + p.vel * 1.1 + Vector2.from_angle(sim.rnd(0, TAU)) * sim.rnd(40, 150)
			var h := sim.add_hazard("cloud", at, sim.rnd(46, 70))
			h.life = 16.0
			sim.tell("splash", {"pos": h.pos, "r": h.r})
	if s.stage == 2 and far < 760.0 and far > 1.0 and not p.dead:
		p.vel -= d / far * 74.0 * (1.0 - far / 760.0) * dt      # the drain


## Each time its skin bursts, supplies it has swallowed fall out towards the pilot.
static func _spill(sim: SectorSim, s: Craft) -> void:
	var out := sim.to(s.pos, sim.player.pos).normalized()
	var load := [["tape", sim.player.max_hull * 0.22], ["fuel", 30.0], ["darts", 2.0]]
	for i in load.size():
		var way := out.rotated((i - 1) * 0.42)
		sim.add_pickup(load[i][0], s.pos + way * (s.r + 14.0), load[i][1], way * 85.0, 45.0)


static func _shield(sim: SectorSim, s: Craft, n: int) -> void:
	s.shielded = true
	s.cd = 13.0
	for i in n:
		var m := Craft.new()
		m.id = sim._id()
		m.boss = "splotch"
		m.mind = "boss"
		m.team = "Blot"
		m.name = "Splotch"
		m.kit = "boss:splotch"
		m.color = Color("#b03cff")
		m.r = 22.0
		m.scale = 0.8
		m.max_hull = 58.0 * clampf(sim.difficulty, 0.8, 1.3)
		m.hull = m.max_hull
		m.orbit = TAU * i / n
		m.orbit_r = 130.0
		m.timer = sim.rnd(2.0, 5.0)
		m.accel = 200.0
		m.max_speed = 260.0
		m.pos = s.pos
		m.target = s
		m.born = sim.t
		sim.ships.append(m)
	sim.tell("boss_shield", {"id": s.id, "pos": s.pos, "n": n})


static func _spit(sim: SectorSim, s: Craft, n: int, spread: float, wait: float) -> void:
	s.timer = wait
	var aim := sim.to(s.pos, sim.player.pos + sim.player.vel * 0.45).angle()
	for i in n:
		var a := aim + (i - (n - 1) * 0.5) * spread
		sim.add_shot(s, "glob", s.pos + Vector2.from_angle(a) * s.r, Vector2.from_angle(a) * 265.0, s.damage, 3.4, 10.0, s.color)
	sim.tell("shot", {"pos": s.pos, "a": aim, "by": "blot", "kind": "glob", "n": n})


static func _spiral(sim: SectorSim, s: Craft) -> void:
	s.timer = 0.27
	s.phase_t += 0.34
	if fmod(s.phase_t, 9.0) > 6.4:
		s.timer = 0.4                # breathing space between spirals
		if fmod(s.phase_t, 9.0) < 6.8:
			_spit(sim, s, 5, 0.18, 0.4)
		return
	for i in 3:
		var a := s.phase_t + TAU * i / 3.0
		sim.add_shot(s, "glob", s.pos + Vector2.from_angle(a) * s.r, Vector2.from_angle(a) * 215.0, s.damage * 0.8, 3.6, 9.0, s.color)
	sim.tell("shot", {"pos": s.pos, "a": s.phase_t, "by": "blot", "kind": "glob", "n": 1})


## Splotches circle their parent and take turns lunging at the pilot.
static func splotch(sim: SectorSim, s: Craft, dt: float) -> void:
	var boss := s.target
	if boss == null or boss.dead:
		sim.wreck(s, sim.player)
		return
	s.timer -= dt
	s.orbit += dt * 1.1
	if s.timer > 0.0:
		var slot := boss.pos + Vector2.from_angle(s.orbit) * s.orbit_r
		s.vel = s.vel.lerp(sim.to(s.pos, slot) * 3.0 + boss.vel, 1.0 - exp(-dt * 5.0))
		if s.timer < 0.5 and s.timer + dt >= 0.5:
			sim.tell("lunge", {"id": s.id, "pos": s.pos})
	elif s.timer > -1.5:
		var d := sim.to(s.pos, sim.player.pos)
		s.vel += d.normalized() * 420.0 * dt
		s.a = s.vel.angle()
	else:
		s.timer = sim.rnd(3.2, 5.5)
	s.a = rotate_toward(s.a, s.vel.angle(), dt * 5.0)
