extends Mission
## Defragment: touch five numbered memory blocks in order. A thread joins them as you go,
## and quick links pay extra.

const TOTAL := 5
const REACH := 66.0
const QUICK := 13.0
var next := 0
var last_at := -100.0
var streak := 0


func setup() -> void:
	var away: Array = [sim.player.pos]
	for i in TOTAL:
		var m := sim.add_marker("block", sim._far_from(away, 480.0), i)
		m.r = REACH
		m.label = str(i + 1)
		m.vel = Vector2.from_angle(sim.rnd(0, TAU)) * 12.0
		away.append(m.pos)


func blocks() -> Array:
	return sim.markers.filter(func(m: SimThings.Marker) -> bool: return m.kind == "block")


func status() -> String:
	return "%d/%d" % [next, TOTAL]


func steps() -> Array:
	return [{"text": "Link memory blocks 1 to 5 in order (%d of 5)" % next, "done": next >= TOTAL},
		{"text": "Quick links: +10 credits each (%d)" % streak, "done": streak >= TOTAL - 1}, gate_step(sim.gate_open)]


func target() -> Dictionary:
	if next >= TOTAL:
		return gate_target()
	var m: SimThings.Marker = blocks()[next]
	return {"pos": m.pos, "r": REACH * 0.7, "hold": false, "label": "Block %d" % (next + 1)}


func step(dt: float) -> void:
	var p := sim.player
	for m in blocks():
		m.angle += dt * (0.4 if not m.done else 0.0)
		if not m.done:
			m.pos = sim.wrapped(m.pos + m.vel * dt)
			m.active = m.index == next
			if sim.dist(p.pos, m.pos) < REACH and not p.dead:
				if m.index == next:
					m.done = true
					next += 1
					var quick := sim.t - last_at < QUICK
					last_at = sim.t
					sim.tell("link", {"id": m.id, "pos": m.pos, "n": next, "quick": quick})
					if quick:
						streak += 1
						sim.earn(10)
						sim.note("Block %d linked. Quick link: +10." % next, "blocks", 2.5)
					else:
						sim.note("Block %d linked." % next, "blocks", 2.5)
					if next == 2 or next == 4:
						ambush(p.pos, next / 2 + sim.threat / 3, next == 2)
					if next >= TOTAL:
						sim.open_gate("Path rebuilt. The fold gate is open.")
				elif sim.t - m.progress > 3.0:
					m.progress = sim.t
					sim.tell("wrong", {"id": m.id, "pos": m.pos, "want": next + 1})


func farewell() -> String:
	return "Memory is back in order."
