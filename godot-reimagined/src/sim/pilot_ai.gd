class_name PilotAI
extends RefCounted
## Behaviour of every ship the player does not fly. Factions wage their own wars, steal
## files, hold grudges and run when it goes badly. All distances respect the wrap.

const FIGHTERS := ["hostile", "skirmisher", "beam", "enforcer", "boss"]
const KEEPS_MIND := ["carrier", "clip", "escort", "boss", "enforcer", "racer", "courier", "tinker"]


static func is_fighter(s: Craft) -> bool:
	return s.mind in FIGHTERS


static func at_war(a: Craft, b: Craft) -> bool:
	return a != b and not a.dead and not b.dead and a.team != b.team and a.team in SectorSim.RAIDERS and b.team != "Clips" and b.boss == ""


## Would this ship shoot at the player (and may the player's aim help lock on to it)?
static func is_hostile(sim: SectorSim, s: Craft) -> bool:
	if s.dead or s.mind == "escort" or s.team == sim.player.team:
		return false
	if s.boss != "":
		return true
	if s.mind == "clip":
		return sim.dist(s.pos, sim.player.pos) < 260.0
	if s.angry or s.mind == "enforcer":
		return true
	return s.team in SectorSim.RAIDERS and sim.relation(s.team) < 40.0 and s.mind != "carrier"


static func fighter_mind(s: Craft) -> String:
	if s.team == "Registry": return "enforcer"
	if s.archetype == "skirmisher" or s.archetype == "beam": return s.archetype
	return "hostile"


static func rouse(s: Craft) -> void:
	s.angry = true
	if not s.mind in KEEPS_MIND:
		s.mind = fighter_mind(s)
	s.cd = minf(s.cd, 0.6)


## Being shot at: remember who did it and shoot back.
static func provoke(sim: SectorSim, victim: Craft, by: Craft) -> void:
	if victim == null or by == null or victim.dead or by.dead or victim.team == by.team or victim.boss != "":
		return
	victim.grudge = by
	victim.grudge_t = 12.0
	if by.is_player:
		victim.angry = true
	if not victim.mind in KEEPS_MIND:
		victim.mind = fighter_mind(victim)
	victim.cd = minf(victim.cd, 0.20)
	if by.is_player and not victim.provoked and victim.mind != "clip":
		victim.provoked = true
		if victim.team in SectorSim.RAIDERS and victim.angry:
			sim.shift_relation(victim.team, -2.0)
		else:
			sim.shift_relation(victim.team, -6.0)
		sim.say(victim, "hurt")


static func _grudge_ok(sim: SectorSim, s: Craft) -> bool:
	var g := s.grudge
	return g != null and not g.dead and g.team != s.team and (g.is_player or g in sim.ships)


static func _worth(sim: SectorSim, s: Craft, o: Craft) -> float:
	var score := sim.dist(s.pos, o.pos)
	if o == s.grudge:
		score -= 1000.0
	if s.team == "Tatterjacks":
		if o.cargo: score -= 330.0
		if not o.is_player: score -= (1.0 - o.health()) * 110.0
	elif s.team == "Silverfish":
		score -= (1.0 - o.health()) * 430.0
		if o.cargo: score -= 130.0
	return score


static func choose(sim: SectorSim, s: Craft) -> Craft:
	if _grudge_ok(sim, s) and not (s.grudge.is_player and sim.calm > 0.0):
		return s.grudge
	var pool: Array[Craft] = []
	var p := sim.player
	if not p.dead and p.veil < 0.85 and sim.calm <= 0.0 and is_hostile(sim, s):
		pool.append(p)
	if s.team in SectorSim.RAIDERS or s.mind == "escort":
		for o in sim.ships:
			if (s.mind == "escort" and is_hostile(sim, o) and o.mind != "clip") or (s.mind != "escort" and at_war(s, o)):
				pool.append(o)
	var reach := 980.0 if s.team == "Silverfish" else (880.0 if s.team == "Tatterjacks" else 1200.0)
	var best: Craft = null
	var low := INF
	for o in pool:
		var d := sim.dist(s.pos, o.pos)
		if d > reach and o != s.grudge and not o.is_player:
			continue
		var w := _worth(sim, s, o)
		if w < low:
			low = w
			best = o
	return best


# ------------------------------------------------------------------ steering

static func steer(sim: SectorSim, s: Craft, target: Vector2, dt: float, power := 0.9) -> void:
	head(s, sim.to(s.pos, target).angle(), dt)
	s.vel += s.facing() * power * s.accel * dt
	s.thrust = lerpf(s.thrust, power, 1.0 - exp(-dt * 8.0))


static func head(s: Craft, want: float, dt: float, rate := 1.0) -> void:
	var d := clampf(angle_difference(s.a, want), -s.turn * rate * dt, s.turn * rate * dt)
	s.a = wrapf(s.a + d, -PI, PI)
	s.bank = lerpf(s.bank, clampf(d / maxf(0.0001, s.turn * dt), -1, 1), 1.0 - exp(-dt * 6.0))


static func away(sim: SectorSim, s: Craft, from: Vector2) -> Vector2:
	return s.pos - sim.to(s.pos, from)


static func keep_off(sim: SectorSim, s: Craft, pos: Vector2, r: float, dt: float, weight: float) -> void:
	var d := sim.to(pos, s.pos)
	var want := s.r + r + 34.0
	if absf(d.x) > want or absf(d.y) > want:
		return
	var far := maxf(1.0, d.length())
	if far < want:
		s.vel += d / far * s.accel * dt * 0.68 * (1.0 - far / want) * weight


static func wander(sim: SectorSim, s: Craft, dt: float, span := Vector2(330, 250)) -> Vector2:
	s.roam_t -= dt
	if not s.roam.is_finite() or s.roam_t <= 0.0 or sim.dist(s.pos, s.roam) < 48.0:
		s.roam_t = sim.rnd(1.8, 3.8)
		s.roam = sim.wrapped(s.pos + Vector2(sim.rnd(-span.x, span.x), sim.rnd(-span.y, span.y)))
	return s.roam


static func nearest_file(sim: SectorSim, s: Craft) -> LooseFile:
	var best: LooseFile = null
	var low := INF
	for f in sim.files:
		if f.carrier or f.blotted:
			continue
		var d := sim.dist(s.pos, f.pos)
		if d < low:
			low = d
			best = f
	return best


# ------------------------------------------------------------------ one ship, one tick

static func step(sim: SectorSim, s: Craft, dt: float) -> void:
	var p := sim.player
	s.cd -= dt
	s.think_t -= dt
	s.thrust = maxf(0.0, s.thrust - dt * 3.0)
	if s.grudge:
		s.grudge_t -= dt
		if s.grudge_t <= 0.0 or not _grudge_ok(sim, s):
			s.grudge = null
	if s.stun > 0.0:
		s.stun -= dt
		s.a = wrapf(s.a + (s.spin + sin(sim.t * 9.0 + s.id) * 1.5) * dt, -PI, PI)
		s.spin *= exp(-dt * 1.2)
		s.vel *= pow(0.985, dt * 60.0)
		s.pos = sim.wrapped(s.pos + s.vel * dt)
		return
	match s.mind:
		"clip":
			_clip(sim, s, dt)
			return
		"escort": _escort(sim, s, dt)
		"collector": _collector(sim, s, dt)
		"carrier": _carrier(sim, s, dt)
		"skirmisher": _skirmisher(sim, s, dt)
		"beam": _beam(sim, s, dt)
		"enforcer": _enforcer(sim, s, dt)
		"hostile": _hostile(sim, s, dt)
		"flee": _flee(sim, s, dt)
		"racer", "courier", "tinker", "boss": sim.mission.drive(s, dt)
	if s.dead:
		return
	if s.mind != "boss":
		for o in sim.ships:
			if o != s and not o.dead:
				keep_off(sim, s, o.pos, o.r, dt, 0.55 if s.mind == "skirmisher" else 0.20)
		keep_off(sim, s, p.pos, p.r, dt, 0.9 if s.mind == "collector" else 0.24)
		for h: SimThings.Hazard in sim.solid_near(s.pos, s.r):
			keep_off(sim, s, h.pos, h.r + 26.0, dt, 1.6)
	var drag := 0.992 if s.mind == "collector" else (0.989 if s.mind == "carrier" else 0.985)
	if s.mind == "racer": drag = p.coast_drag
	s.vel *= pow(drag, dt * 60.0)
	var sp := s.vel.length()
	if sp > s.max_speed:
		s.vel *= s.max_speed / sp
	s.pos = sim.wrapped(s.pos + s.vel * dt)
	_touch(sim, s, dt)
	_greet(sim, s)


static func _touch(sim: SectorSim, s: Craft, _dt: float) -> void:
	var p := sim.player
	if not s.cargo and s.mind != "boss":
		for f in sim.files:
			if f.carrier:
				continue
			var d := sim.to(f.pos, s.pos)
			var gap := f.r + s.r * 0.88
			if absf(d.x) < gap and absf(d.y) < gap and d.length() < gap and d.length() > 0.0:
				s.pos = sim.wrapped(s.pos + d.normalized() * (gap - d.length()))
				s.vel += d.normalized() * 10.0
				break
	if s.cargo:
		s.cargo.pos = s.pos
	var e := sim.to(p.pos, s.pos)
	if not p.dead and e.length() < s.r + p.r and p.fold_t <= 0.0 and s.mind != "escort":
		var out := e.normalized() if e.length() > 0.1 else Vector2.RIGHT
		var give := clampf(s.r * s.r / (s.r * s.r + p.r * p.r), 0.2, 0.95)
		var into := sim.bounce(-out, s.vel, give)
		s.pos = sim.wrapped(p.pos + out * (s.r + p.r + 0.5)) if s.boss == "" else s.pos
		if s.boss != "": p.pos = sim.wrapped(s.pos - out * (s.r + p.r + 0.5))
		else: s.vel += out * into * 1.82 * (1.0 - give)
		if into > 25.0 and sim.t - float(s.get_meta("bump", -9.0)) > 0.35:
			s.set_meta("bump", sim.t)
			var ram: bool = p.modules.get("defense", "") == "ram"
			sim.hurt_player((12.0 if s.boss != "" else (2.25 if s.mind in ["collector", "courier", "racer"] else 3.5)) * clampf(into / 260.0, 0.4, 1.8) * (0.25 if ram else 1.0), s.pos, "bump")
			sim.tell("bump", {"pos": p.pos + out * p.r, "n": into})
			if s.boss == "":
				if into > 130.0:                          # sent spinning, just like you
					s.spin = (1.0 if out.cross(p.vel) > 0.0 else -1.0) * minf(into * 0.018, 11.0)
					s.stun = maxf(s.stun, clampf(into / 480.0, 0.3, 1.2))
				if is_hostile(sim, s):
					sim.hurt_ship(s, 9.0 + into * 0.06 if ram else into * 0.02, p, s.pos)


static func _greet(sim: SectorSim, s: Craft) -> void:
	if s.greeted or s.mind in ["clip", "boss", "racer", "tinker", "escort"]:
		return
	var d := sim.dist(s.pos, sim.player.pos)
	if d < (430.0 if is_hostile(sim, s) else 250.0):
		s.greeted = true
		if is_hostile(sim, s):
			sim.say(s, "warn")
		elif sim.rng.randf() < 0.7:
			sim.say(s, "hail" if sim.rng.randf() < 0.55 else "gossip")


## Folds the ship out of the sector (with whatever it carries).
static func leave(sim: SectorSim, s: Craft) -> void:
	s.dead = true
	sim.tell("depart", {"id": s.id, "pos": s.pos, "a": s.a, "color": s.color, "size": s.scale})
	if s.cargo:
		var f := s.cargo
		s.cargo = null
		sim.files.erase(f)
		sim.stats["lost"] += 1
		sim.note("%s left with %s." % [s.name, f.get_meta("name")], "file", 4.0)
		sim.mission.on_file_gone(f, "stolen")


# ------------------------------------------------------------------ minds

static func _clip(sim: SectorSim, s: Craft, dt: float) -> void:
	if s.guard == null or not s.guard in sim.files:
		s.guard = null
		s.mind = "escort"
		s.team = sim.player.team
		s.set_meta("until", INF)
		s.set_meta("clip", true)
		sim.tell("adopt", {"id": s.id, "pos": s.pos})
		sim.note("A paperclip drone has joined you.", "clip", 3.0)
		return
	s.orbit += s.orbit_v * dt
	var want := s.guard.pos + Vector2.from_angle(s.orbit) * s.orbit_r
	s.vel = sim.to(s.pos, want) * 6.0
	s.pos = sim.wrapped(s.pos + s.vel * dt)
	var near := sim.dist(s.pos, sim.player.pos) < 245.0 and not sim.player.dead
	head(s, sim.to(s.pos, sim.player.pos).angle() if near else s.orbit + PI * 0.5, dt, 1.6)
	if near and sim.player.veil < 0.6 and sim.calm <= 0.0:
		sim.npc_fire(s, sim.player.pos, "clip")


static func _escort(sim: SectorSim, s: Craft, dt: float) -> void:
	var p := sim.player
	if sim.t > float(s.get_meta("until", INF)):
		s.mind = "flee"
		s.set_meta("fold_at", sim.t + 1.5)
		return
	if s.think_t <= 0.0:
		s.think_t = 0.35
		s.target = null
		var low := 620.0
		for o in sim.ships:
			if o != s and is_hostile(sim, o) and o.mind != "clip":
				var d := sim.dist(s.pos, o.pos)
				if d < low and sim.dist(o.pos, p.pos) < 760.0:
					low = d
					s.target = o
	if s.target and not s.target.dead:
		var d := sim.dist(s.pos, s.target.pos)
		if d > 150.0:
			steer(sim, s, s.target.pos + s.target.vel * 0.3, dt, 0.72)
		else:
			steer(sim, s, away(sim, s, s.target.pos).rotated(0.0), dt, 0.5)
		if d < 340.0:
			sim.npc_fire(s, s.target.pos + s.target.vel * minf(0.3, d / 1200.0), "clip" if s.has_meta("clip") else "")
	else:
		var slot := p.pos - p.facing() * 74.0 + p.facing().orthogonal() * (46.0 if s.id % 2 == 0 else -46.0)
		var gap := sim.dist(s.pos, slot)
		steer(sim, s, slot, dt, clampf(gap / 160.0, 0.0, 1.0))
		s.vel = s.vel.lerp(p.vel, 1.0 - exp(-dt * 0.9))
		if sim.dist(s.pos, p.pos) > 900.0:
			s.pos = sim.wrapped(p.pos - p.facing() * 420.0)
	keep_off(sim, s, p.pos, p.r, dt, 0.55)


static func _collector(sim: SectorSim, s: Craft, dt: float) -> void:
	var p := sim.player
	if sim.dist(s.pos, p.pos) < 150.0 and sim.relation(s.team) < 25.0 and s.team != p.team:
		steer(sim, s, away(sim, s, p.pos), dt, 0.88)
		return
	var f := nearest_file(sim, s)
	if f == null:
		steer(sim, s, wander(sim, s, dt, Vector2(700, 520)), dt, 0.30)
		if s.think_t <= -26.0 and sim.kind != "endless":
			s.mind = "flee"
			s.set_meta("fold_at", sim.t + 2.0)
		return
	s.think_t = maxf(s.think_t, 0.0)
	var d := sim.dist(s.pos, f.pos)
	if d < s.r + f.r + 30.0:
		s.cargo = f
		f.carrier = s
		f.vel = Vector2.ZERO
		s.mind = "carrier"
		s.roam_t = 0.0
		s.set_meta("grabbed", sim.t)
		sim.say(s, "grab")
		sim.tell("grab", {"id": s.id, "file": f.id, "pos": f.pos})
		if sim.dist(s.pos, p.pos) < 900.0:
			sim.note("%s took %s." % [s.name, f.get_meta("name")], "file", 3.0)
		return
	steer(sim, s, f.pos, dt, 0.32 if d < f.r + 60.0 else 0.46)


## Carrying a stolen file. Friends hand it over; everyone else eventually folds home with it.
static func _carrier(sim: SectorSim, s: Craft, dt: float) -> void:
	var p := sim.player
	if s.cargo == null:
		s.mind = fighter_mind(s) if s.angry else "collector"
		return
	var d := sim.dist(s.pos, p.pos)
	var held := sim.t - float(s.get_meta("grabbed", sim.t))
	var friendly := s.team == p.team or sim.relation(s.team) >= 25.0
	if friendly and not s.angry and d < 190.0:
		s.vel *= pow(0.94, dt * 60.0)
		head(s, sim.to(s.pos, p.pos).angle(), dt)
		s.inspected += dt
		if s.inspected > 0.5:
			sim._drop_cargo(s)
			s.mind = "collector"
			s.think_t = -20.0
			s.inspected = 0.0
			sim.say(s, "give", true)
		return
	if _grudge_ok(sim, s) and s.health() > 0.45:
		_dogfight(sim, s, dt, s.grudge)
		return
	if s.health() < 0.35 and s.angry and sim.rng.randf() < dt * 0.8:
		sim._drop_cargo(s)
		s.mind = "flee"
		s.set_meta("fold_at", sim.t + sim.rnd(3.0, 5.0))
		sim.say(s, "flee", true)
		return
	var patience := 78.0 / maxf(0.7, sim.difficulty)
	if held > patience and sim.difficulty > 0.8:
		if not s.has_meta("fold_at"):
			s.set_meta("fold_at", sim.t + 6.5)
			sim.tell("folding", {"id": s.id, "pos": s.pos})
			sim.note("%s is folding home with %s!" % [s.name, s.cargo.get_meta("name")], "alarm", 4.5)
		s.vel *= pow(0.975, dt * 60.0)
		s.a += dt * 0.8
		if sim.t > float(s.get_meta("fold_at")):
			leave(sim, s)
		return
	if d < 210.0:
		steer(sim, s, away(sim, s, p.pos), dt, 0.72)
	else:
		steer(sim, s, wander(sim, s, dt, Vector2(420, 320)), dt, 0.38)


static func _flee(sim: SectorSim, s: Craft, dt: float) -> void:
	var from := s.grudge.pos if _grudge_ok(sim, s) else sim.player.pos
	steer(sim, s, away(sim, s, from), dt, 1.0)
	var due := float(s.get_meta("fold_at", 0.0))
	if due <= 0.0:
		s.set_meta("fold_at", sim.t + 6.0)
	elif sim.t > due:
		leave(sim, s)


## Badly hurt pilots who are not cornered may cut and run.
static func _maybe_flee(sim: SectorSim, s: Craft, dt: float) -> bool:
	if s.champion or sim.kind in ["duel", "boss", "endless"] or s.health() > 0.3:
		return false
	if sim.rng.randf() < dt * 0.35:
		s.mind = "flee"
		s.set_meta("fold_at", sim.t + sim.rnd(4.5, 7.0))
		sim.say(s, "flee", true)
		return true
	return false


static func _hostile(sim: SectorSim, s: Craft, dt: float) -> void:
	if _maybe_flee(sim, s, dt):
		return
	if s.think_t <= 0.0 or s.target == null or s.target.dead:
		s.think_t = sim.rnd(0.25, 0.5)
		s.target = choose(sim, s)
	_dogfight(sim, s, dt, s.target)


## Slashing passes: close in, strafe across the target, peel off, come round again.
static func _dogfight(sim: SectorSim, s: Craft, dt: float, foe: Craft) -> void:
	if foe == null or foe.dead:
		steer(sim, s, wander(sim, s, dt, Vector2(520, 400)), dt, 0.30)
		return
	var d := sim.dist(s.pos, foe.pos)
	var aim := foe.pos + foe.vel * minf(0.36, d / 1200.0)
	s.phase_t -= dt
	match s.phase:
		"peel":
			var out := sim.to(foe.pos, s.pos).angle() + s.side * 0.9
			steer(sim, s, s.pos + Vector2.from_angle(out) * 300.0, dt, 0.8)
			if s.phase_t <= 0.0 or d > 420.0:
				s.phase = "close"
				if sim.rng.randf() < 0.5:
					s.side *= -1
		_:
			if d > 215.0:
				var flank := sim.to(s.pos, aim).orthogonal().normalized() * s.side * clampf(d * 0.35, 0.0, 130.0)
				steer(sim, s, aim + flank, dt, 0.66 if d < 520.0 else 0.85)
			else:
				s.phase = "peel"
				s.phase_t = sim.rnd(0.9, 1.6)
	if d < 380.0 and absf(angle_difference(s.a, sim.to(s.pos, aim).angle())) < 1.15:
		sim.npc_fire(s, aim)


static func _enforcer(sim: SectorSim, s: Craft, dt: float) -> void:
	var p := sim.player
	var d := sim.dist(s.pos, p.pos)
	if int(sim.wallet["warrant"]) < 20 and not s.provoked:
		s.mind = "flee"
		s.angry = false
		s.set_meta("fold_at", sim.t + 3.0)
		return
	var calm := p.vel.length() < 26.0 and p.quiet > 0.4
	if calm and d < 270.0:
		s.vel *= pow(0.93, dt * 60.0)
		head(s, sim.to(s.pos, p.pos).angle(), dt)
		s.inspected += dt
		sim.tell("inspect", {"id": s.id, "k01": clampf(s.inspected / 2.0, 0.0, 1.0)})
		if s.inspected >= 2.0:
			var fine := mini(int(sim.wallet["warrant"]) * 2, int(sim.wallet["credits"]))
			sim.wallet["credits"] = int(sim.wallet["credits"]) - fine
			sim.tally["spent"] += fine
			sim.wallet["warrant"] = 0
			s.angry = false
			s.provoked = false
			s.mind = "flee"
			s.set_meta("fold_at", sim.t + 3.0)
			sim.say(s, "thanks", true)
			sim.note("Warrant settled for %d credits." % fine, "law", 4.0)
			sim.tell("settled")
		return
	s.inspected = maxf(0.0, s.inspected - dt)
	# A cooperative pilot is given time; everyone else is shot at.
	if sim.t - s.born < 5.5 and not s.provoked:
		steer(sim, s, p.pos + p.vel * 0.4, dt, 0.8 if d > 260.0 else 0.2)
		return
	if d > 180.0:
		steer(sim, s, p.pos + p.vel * 0.3, dt, 0.80)
	else:
		steer(sim, s, away(sim, s, p.pos), dt, 0.4)
	if d < 410.0:
		sim.npc_fire(s, p.pos + p.vel * minf(0.4, d / 900.0))


static func _skirmisher(sim: SectorSim, s: Craft, dt: float) -> void:
	if s.think_t <= 0.0 or s.target == null or s.target.dead:
		s.think_t = 0.4
		s.target = choose(sim, s)
	var foe := s.target
	if foe == null:
		steer(sim, s, wander(sim, s, dt), dt, 0.36)
		return
	if s.phase == "" or s.phase == "close" or s.phase == "peel":
		s.phase = "approach"
	s.phase_t -= dt
	var gap := sim.to(s.pos, foe.pos)
	var d := gap.length()
	if s.health() < 0.30 and not s.cornered:
		if _maybe_flee(sim, s, 2.0):
			return
		s.cornered = true                 # one retreat; after that it turns and fights
		s.phase = "retreat"
		s.phase_t = 1.5 + sim.rnd(0.2, 0.6)
		s.side *= -1
	match s.phase:
		"retreat":
			steer(sim, s, s.pos + Vector2.from_angle(gap.angle() + PI + s.side * 0.48) * 430.0, dt, 1.0)
			if s.phase_t <= 0.0:
				s.phase = "reposition"
				s.phase_t = 1.0 + sim.rnd(0.25, 0.7)
		"break":
			steer(sim, s, s.pos + Vector2.from_angle(gap.angle() + PI + s.side * 0.78) * 390.0, dt, 0.96)
			if s.phase_t <= 0.0 or d > 520.0:
				s.phase = "reposition"
				s.phase_t = 0.85 + sim.rnd(0.25, 0.65)
				if sim.rng.randf() < 0.58:
					s.side *= -1
		"reposition":
			var point := foe.pos + Vector2.from_angle((-gap).angle() + s.side * 1.25) * 330.0
			steer(sim, s, point, dt, 0.84)
			if s.phase_t <= 0.0 or sim.dist(s.pos, point) < 85.0:
				s.phase = "approach"
				s.phase_t = 1.5
		"attack":
			var aim := foe.pos + foe.vel * 0.24
			steer(sim, s, aim, dt, 0.46)
			if s.volley > 0 and s.cd <= 0.0:
				sim.npc_fire(s, aim, "burst")
				s.volley -= 1
				if s.volley <= 0:
					s.cd = 0.72 + sim.rnd(0.12, 0.35)
					s.phase = "break"
					s.phase_t = 1.0 + sim.rnd(0.2, 0.55)
			if s.phase_t <= 0.0 and s.phase == "attack":
				s.phase = "break"
				s.phase_t = 0.8
		_:
			var heading := foe.vel.angle() if foe.vel.length() > 12.0 else foe.a
			var point := foe.pos + Vector2.from_angle(heading + PI + s.side * 0.92) * 285.0
			steer(sim, s, point, dt, 0.94 if d > 470.0 else 0.72)
			if d < 430.0 and d > 175.0 and absf(angle_difference(s.a, gap.angle())) < 0.72:
				s.phase = "attack"
				s.phase_t = 0.9
				s.volley = 3 if sim.rng.randf() < 0.32 else 2
				s.cd = minf(s.cd, 0.06)
			elif d < 165.0:
				s.phase = "break"
				s.phase_t = 0.8


static func _beam(sim: SectorSim, s: Craft, dt: float) -> void:
	s.beam_wait -= dt
	match s.beam_state:
		"firing":
			s.beam_t -= dt
			s.vel *= pow(0.86, dt * 60.0)
			if s.beam_mark and not s.beam_mark.dead:
				head(s, sim.to(s.pos, s.beam_mark.pos).angle(), dt, 0.10)     # the ray drags slowly after its mark
			if s.beam_t <= 0.0:
				s.beam_state = "recover"
				s.beam_t = 1.0
			return
		"recover":
			s.beam_t -= dt
			s.vel *= pow(0.95, dt * 60.0)
			if s.beam_t <= 0.0:
				s.beam_state = "idle"
				s.beam_wait = maxf(s.beam_wait, 0.8)
			return
		"charging":
			var m := s.beam_mark
			if m == null or m.dead or m.team == s.team or sim.dist(s.pos, m.pos) > 720.0:
				s.beam_state = "idle"
				s.beam_wait = 0.7
				return
			s.vel *= pow(0.82, dt * 60.0)
			var off := angle_difference(s.a, sim.to(s.pos, m.pos).angle())
			s.a = wrapf(s.a + clampf(off, -0.65, 0.65) * s.turn * dt * (0.95 if s.beam_t > 0.35 else 0.0), -PI, PI)
			s.beam_t -= dt
			if s.beam_t <= 0.0:
				sim.fire_beam(s, m)
				s.beam_wait = 3.0 + sim.rnd(0.3, 0.8)
			return
	if s.think_t <= 0.0 or s.target == null or s.target.dead:
		s.think_t = 0.5
		s.target = choose(sim, s)
	var foe := s.target
	if foe == null:
		steer(sim, s, wander(sim, s, dt), dt, 0.28)
		return
	var gap := sim.to(s.pos, foe.pos)
	var d := gap.length()
	if d > 560.0:
		steer(sim, s, foe.pos, dt, 0.6)
		return
	if d < 245.0:
		steer(sim, s, away(sim, s, foe.pos), dt, 0.9)
		return
	s.vel *= pow(0.90, dt * 60.0)
	s.vel += gap.orthogonal().normalized() * s.side * s.accel * 0.35 * dt
	head(s, gap.angle(), dt, 0.7)
	if s.beam_wait <= 0.0 and absf(angle_difference(s.a, gap.angle())) < 0.58:
		s.beam_state = "charging"
		s.beam_t = 1.25 + sim.rnd(0.12, 0.30)
		s.set_meta("charge", s.beam_t)
		s.beam_mark = foe
		sim.tell("charge", {"id": s.id, "pos": s.pos, "t": s.beam_t})
