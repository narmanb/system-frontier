class_name Crane
extends RefCounted
## The Thousandth Crane, guardian of a black hole. Wheels around the pilot, looses fans of
## paper feathers, dives, and unfolds small cranes from its wings.

const BROOD := ["#ff8f7a", "#8fd6ff", "#ffd46b"]       ## paper colours of the small cranes


static func spawn(sim: SectorSim, at: Vector2) -> Craft:
	var s := Craft.new()
	s.id = sim._id()
	s.boss = "crane"
	s.mind = "boss"
	s.team = "Crane"
	s.name = "The Thousandth Crane"
	s.kit = "boss:crane"
	s.color = Color("#f4ead6")
	s.pos = sim.wrapped(at)
	s.r = 44.0
	s.max_hull = (300.0 + sim.threat * 34.0) * clampf(sim.difficulty, 0.8, 1.3)
	s.hull = s.max_hull
	s.accel = 260.0
	s.max_speed = 250.0
	s.turn = 2.2
	s.damage = 5.0 + sim.threat * 0.5
	s.phase = "wheel"
	s.timer = 2.2
	s.timer2 = 9.0
	s.phase_t = 5.0
	s.side = 1
	s.born = sim.t
	sim.ships.append(s)
	sim.tell("champion", {"id": s.id, "pos": s.pos, "name": s.name, "team": "Crane"})
	return s


static func step(sim: SectorSim, s: Craft, dt: float) -> void:
	var p := sim.player
	var d := sim.to(s.pos, p.pos)
	var far := d.length()
	s.timer -= dt
	s.timer2 -= dt
	s.phase_t -= dt
	var rage := 1.0 if s.health() > 0.4 else 1.35
	match s.phase:
		"wheel":
			var slot := p.pos + Vector2.from_angle((-d).angle() + s.side * 0.55) * 330.0
			PilotAI.steer(sim, s, slot, dt, 0.8 * rage)
			if s.timer <= 0.0 and far < 640.0 and not p.dead:
				s.timer = 2.3 / rage
				var aim := sim.to(s.pos, p.pos + p.vel * 0.5).angle()
				var n := 7 if s.health() > 0.4 else 9
				for i in n:
					var a := aim + (i - (n - 1) * 0.5) * 0.135
					sim.add_shot(s, "feather", s.pos + Vector2.from_angle(a) * 40.0, Vector2.from_angle(a) * 285.0, s.damage, 2.6, 5.0, Color("#ffe9b8"))
				sim.tell("shot", {"pos": s.pos, "a": aim, "by": "crane", "kind": "feather", "n": n})
			if s.phase_t <= 0.0:
				s.phase = "poise"
				s.phase_t = 0.85
				sim.tell("poise", {"id": s.id, "pos": s.pos, "t": 0.85})
		"poise":
			s.vel *= pow(0.92, dt * 60.0)
			PilotAI.head(s, sim.to(s.pos, p.pos + p.vel * 0.45).angle(), dt, 2.0)
			if s.phase_t <= 0.0:
				s.phase = "dive"
				s.phase_t = 0.95
				s.max_speed = 620.0
				s.vel = s.facing() * 600.0
				sim.tell("dive", {"id": s.id, "pos": s.pos, "a": s.a})
		"dive":
			s.thrust = 1.0
			s.vel = s.facing() * 600.0
			if s.phase_t <= 0.0:
				s.phase = "wheel"
				s.phase_t = sim.rnd(4.5, 6.5) / rage
				s.max_speed = 250.0
				s.side *= -1
	if s.timer2 <= 0.0 and not p.dead:
		s.timer2 = 11.0 / rage
		for i in 3:
			_chick(sim, s, i)
		sim.tell("brood", {"id": s.id, "pos": s.pos})


static func _chick(sim: SectorSim, s: Craft, i: int) -> void:
	var c := Craft.new()
	c.id = sim._id()
	c.boss = "chick"
	c.mind = "boss"
	c.team = "Crane"
	c.name = "Paper crane"
	c.kit = "boss:chick"
	c.color = Color(BROOD[i % 3])
	c.r = 13.0
	c.scale = 0.4
	c.max_hull = 9.0
	c.hull = 9.0
	c.a = s.a + (i - 1) * 1.2 + PI
	c.pos = sim.wrapped(s.pos + Vector2.from_angle(c.a) * 46.0)
	c.vel = Vector2.from_angle(c.a) * 150.0
	c.max_speed = 215.0
	c.turn = 2.4
	c.accel = 260.0
	c.timer = 9.0
	c.born = sim.t
	sim.ships.append(c)


static func chick(sim: SectorSim, s: Craft, dt: float) -> void:
	s.timer -= dt
	PilotAI.steer(sim, s, sim.player.pos + sim.player.vel * 0.3, dt, 0.8)
	if s.timer <= 0.0 or sim.dist(s.pos, sim.player.pos) < s.r + sim.player.r + 2.0:
		if s.timer > 0.0 and sim.player.fold_t <= 0.0:
			sim.hurt_player(6.0 * sim.difficulty, s.pos, "chick")
		sim.wreck(s, null)
