extends Mission
## The Inkwell: the four Master Disks opened the way. Beat the Blot.

var blot: Craft
var dead_t := -1.0


func setup() -> void:
	sim.gate_pos = sim.wrapped(sim.player.pos + Vector2(0, 520))
	blot = Blot.spawn(sim, sim.wrapped(sim.player.pos + Vector2(0, -760)))


func status() -> String:
	return "%d%%" % roundi(blot.health() * 100.0) if blot else "Clear"


func steps() -> Array:
	var hint: String = ["Burst the Blot's skin", "Pop the splotches that shield it", "Finish it before it floods the sector"][clampi(blot.stage, 0, 2)] if blot else "The Blot is gone"
	return [{"text": hint, "done": blot == null}, gate_step(sim.gate_open)]


func target() -> Dictionary:
	if blot == null: return gate_target()
	if blot.shielded:
		var low := INF
		var best: Craft = null
		for s in sim.ships:
			if s.boss == "splotch" and not s.dead and sim.dist(s.pos, sim.player.pos) < low:
				low = sim.dist(s.pos, sim.player.pos)
				best = s
		if best:
			return {"pos": best.pos, "r": 250.0, "hold": false, "label": "Splotch", "ship": best}
	return {"pos": blot.pos, "r": 300.0, "hold": false, "label": "The Blot", "ship": blot}


func step(dt: float) -> void:
	if blot and blot.dead:
		blot = null
		dead_t = 0.0
		for h in sim.hazards.duplicate():
			if h.kind == "cloud":
				sim.hazards.erase(h)
				sim.tell("gone", {"id": h.id})
		for s in sim.ships:
			if s.boss == "splotch" and not s.dead:
				sim.wreck(s, sim.player)
		sim.shots.clear()
		for i in 14:
			sim.add_pickup("star", sim.player.pos + Vector2.from_angle(TAU * i / 14.0) * 130.0, 6.0)
	if dead_t >= 0.0:
		dead_t += dt
		if dead_t > 3.4 and not sim.gate_open:
			sim.open_gate("The Blot is gone. The sheet is clean again.")


func farewell() -> String:
	return "The Blot is gone. The system is clean."


func dispose() -> void:
	blot = null
