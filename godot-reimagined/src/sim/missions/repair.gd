extends Mission
## Relay Repair: hover next to each torn relay while the ship stitches it shut.

const TOTAL := 3
const REACH := 84.0
const NEED := 2.2
var done := 0


func setup() -> void:
	var away: Array = [sim.player.pos]
	for i in TOTAL:
		var m := sim.add_marker("relay", sim._far_from(away, 640.0), i)
		m.r = REACH
		m.need = NEED
		m.label = "Relay %s" % ["A", "B", "C"][i]
		away.append(m.pos)


func _relays() -> Array:
	return sim.markers.filter(func(m: SimThings.Marker) -> bool: return m.kind == "relay")


func status() -> String:
	return "%d/%d" % [done, TOTAL]


func steps() -> Array:
	var out := []
	for m in _relays():
		var pc := "" if m.done or m.progress <= 0.0 else " (%d%%)" % roundi(m.progress / m.need * 100.0)
		out.append({"text": "Stitch %s%s" % [m.label, pc], "done": m.done})
	out.append(gate_step(sim.gate_open))
	return out


func target() -> Dictionary:
	if done >= TOTAL:
		return gate_target()
	var best := {}
	var low := INF
	for m in _relays():
		var d := sim.dist(sim.player.pos, m.pos)
		if not m.done and d < low:
			low = d
			best = {"pos": m.pos, "r": REACH * 0.6, "hold": true, "label": m.label}
	return best


func step(dt: float) -> void:
	var p := sim.player
	for m in _relays():
		m.active = false
		if m.done:
			continue
		if sim.dist(p.pos, m.pos) < REACH and not p.dead:
			m.active = true
			if m.progress <= 0.0:
				sim.tell("stitch", {"id": m.id, "pos": m.pos})
			m.progress += dt
			if m.progress >= m.need:
				m.progress = m.need
				m.done = true
				m.active = false
				done += 1
				sim.stats["helped"] += 1
				sim.tell("mended", {"id": m.id, "pos": m.pos})
				sim.note("%s is holding. %d of %d." % [m.label, done, TOTAL], "wrench", 3.0)
				if done < TOTAL:
					ambush(p.pos, done + sim.threat / 2, done == 1)
				if done >= TOTAL:
					sim.shift_relation(sim._host_team(), 6.0)
					sim.open_gate("All relays are holding. The fold gate is open.")
		else:
			m.progress = maxf(0.0, m.progress - dt * 0.28)


func farewell() -> String:
	return "The relays are humming again."
