extends Mission
## Pilot Rescue: three escape pods are towed on a thread behind the ship to the gate.

const TOTAL := 3
var pods: Array[SimThings.Marker] = []
var towed: Array[SimThings.Marker] = []
var _names := {}


func setup() -> void:
	var teams := ["Menders", "Pulpkin", "Vellum", "Unbound", "Comet Post"]
	for i in TOTAL:
		var away: Array = [sim.player.pos]
		for m in pods:
			away.append(m.pos)
		var m := sim.add_marker("pod", sim._far_from(away, 620.0), i)
		m.r = 30.0
		var team: String = teams[(sim.rng.randi() + i) % teams.size()]
		m.label = str(sim.pick(Book.factions()[team]["pilots"]))
		_names[m.id] = team
		m.vel = Vector2.from_angle(sim.rnd(0, TAU)) * 7.0
		pods.append(m)


func status() -> String:
	return "%d/%d" % [towed.size(), TOTAL]


func steps() -> Array:
	return [{"text": "Hook the escape pods (%d of %d)" % [towed.size(), TOTAL], "done": towed.size() >= TOTAL},
		{"text": "Tow them to the fold gate", "done": sim.leaving > 0.0}]


func target() -> Dictionary:
	if towed.size() >= TOTAL:
		return gate_target()
	var best := {}
	var low := INF
	for m in pods:
		if not m.done:
			var d := sim.dist(sim.player.pos, m.pos)
			if d < low:
				low = d
				best = {"pos": m.pos, "r": 50.0, "hold": false, "label": "Escape pod"}
	return best


func step(dt: float) -> void:
	var p := sim.player
	for m in pods:
		m.angle += dt * 0.5
		if m.done:
			continue
		m.pos = sim.wrapped(m.pos + m.vel * dt)
		if sim.dist(p.pos, m.pos) < p.r + m.r + 14.0 and not p.dead:
			m.done = true
			m.follow = true
			towed.append(m)
			var team: String = _names[m.id]
			sim.shift_relation(team, 6.0)
			sim.stats["helped"] += 1
			sim.tell("hook", {"id": m.id, "pos": m.pos})
			sim.tell("say", {"who": m.label, "team": team, "text": sim.pick(["You came! You actually came!", "Air's thin in here. Go, go!", "I counted nine hundred stars. Thank you.", "Got the thread! Hold on tight!"]), "id": m.id, "topic": "thanks"})
			sim.note("%s is on the line. %d of %d." % [m.label, towed.size(), TOTAL], "person", 3.0)
			if towed.size() >= 2:
				ambush(p.pos, towed.size() - 1 + sim.threat / 2, towed.size() == 2)
			if towed.size() >= TOTAL:
				sim.open_gate("Everyone is on the line. Get them through the gate.")
	# the tow line: each pod hangs behind the one before it
	var lead := p.pos - p.facing() * p.r
	for m in towed:
		var d := sim.to(lead, m.pos)
		var far := d.length()
		const ROPE := 46.0
		if far > ROPE:
			var fix := d.normalized() * (far - ROPE)
			m.vel -= fix * 26.0 * dt
			m.pos = sim.wrapped(m.pos - fix * minf(1.0, dt * 9.0))
		m.vel *= exp(-dt * 1.4)
		m.pos = sim.wrapped(m.pos + m.vel * dt)
		m.angle = (-d).angle()
		lead = m.pos


func farewell() -> String:
	return "Three pilots are going home."
