extends Mission
## Deep Survey: four hidden signatures. The radar only knows roughly where to look.

const TOTAL := 4
const REACH := 118.0
const NEED := 1.5
const FINDS := ["satellite", "wreck", "fossil", "decoy"]
var done := 0


func setup() -> void:
	var away: Array = [sim.player.pos]
	var order := FINDS.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := sim.rng.randi_range(0, i)
		var swap: String = order[i]
		order[i] = order[j]
		order[j] = swap
	for i in TOTAL:
		var m := sim.add_marker("signal", sim._far_from(away, 560.0), i)
		m.r = REACH
		m.need = NEED
		m.hidden = true
		m.label = order[i]
		# the rough area shown on the radar
		m.vel = Vector2.from_angle(sim.rnd(0, TAU)) * sim.rnd(20, 130)
		away.append(m.pos)


func _signals() -> Array:
	return sim.markers.filter(func(m: SimThings.Marker) -> bool: return m.kind == "signal")


func status() -> String:
	return "%d/%d" % [done, TOTAL]


func steps() -> Array:
	return [{"text": "Resolve hidden signatures (%d of %d)" % [done, TOTAL], "done": done >= TOTAL}, gate_step(sim.gate_open)]


func target() -> Dictionary:
	if done >= TOTAL:
		return gate_target()
	var best := {}
	var low := INF
	for m in _signals():
		var guess: Vector2 = m.pos if not m.hidden else m.pos + m.vel
		var d := sim.dist(sim.player.pos, guess)
		if not m.done and d < low:
			low = d
			best = {"pos": guess, "true_pos": m.pos, "r": REACH * 0.7, "hold": true, "label": "Signature"}
	return best


func step(dt: float) -> void:
	var p := sim.player
	for m in _signals():
		m.active = false
		if m.done:
			continue
		var d := sim.dist(p.pos, m.pos)
		if m.hidden and d < 340.0 * p.radar:
			m.hidden = false
			sim.tell("ping", {"id": m.id, "pos": m.pos})
		if d < REACH and not p.dead:
			m.active = true
			if m.progress <= 0.0:
				sim.tell("scan", {"id": m.id, "pos": m.pos})
			m.progress += dt
			if m.progress >= m.need:
				m.done = true
				m.active = false
				done += 1
				_resolve(m)
				if done >= TOTAL:
					sim.open_gate("Survey complete. The fold gate is open.")
		else:
			m.progress = maxf(0.0, m.progress - dt * 0.5)


func _resolve(m: SimThings.Marker) -> void:
	sim.tell("resolved", {"id": m.id, "pos": m.pos, "what": m.label})
	match m.label:
		"satellite":
			sim.note("An old survey satellite. Its log is worth something. (+12)", "lens", 3.5)
			sim.earn(12)
		"wreck":
			sim.note("A drifting wreck. Salvage recovered: +1 alloy.", "box", 3.5)
			sim.earn_salvage("alloy")
		"fossil":
			sim.note("A pressed star-moth, thousands of years old. Data logged. (+1 data)", "lens", 3.5)
			sim.earn_salvage("data")
		_:
			sim.note("It's a decoy!", "alarm", 3.0)
			ambush(m.pos, 2 + sim.threat / 3)


func farewell() -> String:
	return "The survey is on file."
