extends "res://src/sim/missions/recovery.gd"
## Black Hole: with the files safe, a hole opens. The Thousandth Crane guards the Master
## Disk inside: pay tribute, fight it, or fly away.

var hole: SimThings.Marker
var crane: Craft
var settled := false


func _asked_cost() -> int:
	return 30 + sim.threat * 10


func status() -> String:
	if hole and not settled:
		return "%d%%" % roundi(crane.health() * 100.0) if crane else "Enter"
	return super()


func steps() -> Array:
	var out: Array = [super()[0], {"text": "Enter the black hole", "done": crane != null or settled}]
	if crane != null and not settled:
		out.append({"text": "Defeat the Thousandth Crane", "done": false})
	out.append(gate_step(sim.gate_open))
	return out


func target() -> Dictionary:
	if sim.gate_open: return gate_target()
	if crane: return {"pos": crane.pos, "r": 260.0, "hold": false, "label": crane.name, "ship": crane}
	if hole: return {"pos": hole.pos, "r": 50.0, "hold": false, "label": "Black hole"}
	return _file_target()


func step(dt: float) -> void:
	var p := sim.player
	if hole == null and sim.files.is_empty() and not settled:
		hole = sim.add_marker("hole", sim._far_from([p.pos], 520.0, 1000.0, 200.0))
		hole.r = 62.0
		sim.tell("hole", {"pos": hole.pos})
		sim.note("A black hole has torn open. Something is awake inside.", "hole", 4.5)
	if hole == null:
		return
	hole.angle += dt
	hole.progress = minf(1.0, hole.progress + dt * 0.5)
	# everything nearby is drawn in
	var d := sim.to(p.pos, hole.pos)
	var far := d.length()
	if far < 520.0 and far > 1.0 and not p.dead and not settled:
		p.vel += d / far * 92.0 * (1.0 - far / 520.0) * dt * (1.5 if crane else 1.0)
	for h in sim.hazards:
		if h.kind == "rock":
			var e := sim.to(h.pos, hole.pos)
			if e.length() < 420.0:
				h.vel += e.normalized() * 30.0 * dt
	if crane == null and not settled and far < hole.r + 14.0 and not p.dead:
		sim.ask("crane", {"cost": _asked_cost(), "disk": sim.cfg.get("disk", false), "options": [
			{"id": "fight", "label": "Challenge it", "detail": "Win the Master Disk in a fight." if sim.cfg.get("disk", false) else "Fight for salvage.", "cost": 0},
			{"id": "tribute", "label": "Offer tribute", "detail": "It respects a gift.", "cost": _asked_cost()},
			{"id": "leave", "label": "Back away slowly", "detail": "The gate opens. The disk stays.", "cost": 0}]})
	elif crane and crane.dead:
		crane = null
		_settle("The Crane bows. The way is open.")


func answer(kind: String, id: String, data: Dictionary) -> bool:
	if kind != "crane":
		return true
	var p := sim.player
	p.vel = -sim.to(p.pos, hole.pos).normalized() * 190.0
	p.invuln = maxf(p.invuln, 1.2)
	match id:
		"tribute":
			if not sim.spend(int(data["cost"])):
				return false
			_prize(hole.pos)
			_settle("The Crane accepts your gift and folds its wings.")
		"fight":
			crane = Crane.spawn(sim, hole.pos)
		_:
			_settle("You back away. The hole closes behind you.")
	return true


func _prize(at: Vector2) -> void:
	if sim.cfg.get("disk", false):
		sim.add_pickup("disk", at, 1.0, sim.to(hole.pos, sim.player.pos).normalized() * 120.0)
	else:
		sim.add_pickup("circuits", at, 1.0, Vector2.from_angle(sim.rnd(0, TAU)) * 90.0)
		sim.add_pickup("data", at, 1.0, Vector2.from_angle(sim.rnd(0, TAU)) * 90.0)


func _settle(text: String) -> void:
	settled = true
	hole.done = true
	sim.tell("hole_shut", {"pos": hole.pos})
	sim.open_gate(text)


func on_wreck(s: Craft, _mine: bool) -> void:
	if s.boss == "crane":
		_prize(s.pos)


func farewell() -> String:
	return "The black hole is quiet."


func dispose() -> void:
	crane = null
