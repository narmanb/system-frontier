class_name Shredder
extends RefCounted
## The office shredder that turns up every fifth Recycle Bin wave: drags you towards its
## teeth, then coughs out strips.


static func spawn(sim: SectorSim, mark: int) -> Craft:
	var s := Craft.new()
	s.id = sim._id()
	s.boss = "shredder"
	s.mind = "boss"
	s.team = "Shredder"
	s.name = "SHREDDER Mk %d" % mark
	s.kit = "boss:shredder"
	s.color = Color("#ff9a3d")
	s.pos = sim._far_from([sim.player.pos], 640.0, 1000.0, 0.0)
	s.r = 42.0
	s.max_hull = 220.0 + 60.0 * mark
	s.hull = s.max_hull
	s.accel = 120.0
	s.max_speed = 135.0 + mark * 6.0
	s.turn = 1.5
	s.damage = 6.0 + mark
	s.phase = "chase"
	s.phase_t = 4.0
	s.timer = 1.5
	s.born = sim.t
	sim.ships.append(s)
	sim.tell("champion", {"id": s.id, "pos": s.pos, "name": s.name, "team": "Shredder"})
	sim.note("%s has been switched on." % s.name, "bin", 4.0)
	return s


static func step(sim: SectorSim, s: Craft, dt: float) -> void:
	var p := sim.player
	var d := sim.to(s.pos, p.pos)
	var far := d.length()
	s.timer -= dt
	s.phase_t -= dt
	match s.phase:
		"chase":
			PilotAI.steer(sim, s, p.pos, dt, 0.8)
			if s.timer <= 0.0 and far < 560.0 and not p.dead:
				s.timer = 1.5
				for i in 5:
					var a := s.a + (i - 2) * 0.16 + sim.rnd(-0.04, 0.04)
					sim.add_shot(s, "strip", s.pos + s.facing() * 40.0, Vector2.from_angle(a) * sim.rnd(270, 330), s.damage, 2.2, 6.0, Color("#ffe6c4"))
				sim.tell("shot", {"pos": s.pos, "a": s.a, "by": "shredder", "kind": "strip", "n": 5})
			if s.phase_t <= 0.0 and far < 520.0:
				s.phase = "suck"
				s.phase_t = 2.8
				sim.tell("suck", {"id": s.id, "pos": s.pos, "t": 2.8})
		"suck":
			s.vel *= pow(0.95, dt * 60.0)
			PilotAI.head(s, d.angle(), dt, 0.8)
			if far < 540.0 and absf(angle_difference(s.a, d.angle())) < 0.8 and not p.dead and p.fold_t <= 0.0:
				p.vel -= d / maxf(1.0, far) * 300.0 * (1.0 - far / 620.0) * dt
				if far < s.r + p.r + 16.0:
					sim.hurt_player(30.0 * dt * sim.difficulty, s.pos, "teeth")
			if s.phase_t <= 0.0:
				s.phase = "chase"
				s.phase_t = sim.rnd(4.0, 6.0)
				s.timer = 0.4
