extends Mission
## Recycle Bin: endless waves. Between waves the pilot picks one of three updates.

const BREAK := 8.0
const PERKS := [
	{"id": "power", "label": "Sharper staples", "detail": "+15% gun damage"},
	{"id": "rate", "label": "Oiled spring", "detail": "+12% fire rate"},
	{"id": "cool", "label": "Second fan", "detail": "+25% cooling"},
	{"id": "hull", "label": "Extra ply", "detail": "+25 hull, fully patched"},
	{"id": "shield", "label": "Bubble wrap", "detail": "+20 shield"},
	{"id": "fold", "label": "Pre-creased frame", "detail": "Fold recharges 25% faster"},
	{"id": "magnet", "label": "Bigger magnet", "detail": "+50% pickup reach"},
	{"id": "darts", "label": "Crate of darts", "detail": "+5 darts, +15% dart damage"},
	{"id": "speed", "label": "Waxed hull", "detail": "+8% top speed and thrust"},
	{"id": "fan", "label": "Fanfold barrel", "detail": "One more shot per volley", "once": true},
	{"id": "ram", "label": "Letterpress edge", "detail": "Folds crush what they pass through", "once": true},
	{"id": "tape", "label": "Self-mending seams", "detail": "Repairs 1.2 hull per second when quiet"}]
var wave := 0
var fighting := false
var rest := 4.0
var score := 0
var _kills := 0
var _files := 0
var _picked := false


func setup() -> void:
	_picked = true
	sim.wallet["missiles"] = maxi(5, int(sim.wallet["missiles"]))


func left() -> int:
	var n := 0
	for s in sim.ships:
		if not s.dead and PilotAI.is_hostile(sim, s):
			n += 1
	return n


func status() -> String:
	if not fighting:
		return "Next %ds" % ceili(rest)
	return "%d left" % left()


func steps() -> Array:
	return [{"text": "Wave %d" % wave if wave > 0 else "Get ready", "done": false},
		{"text": ("1 hostile ship left" if left() == 1 else "%d hostile ships left" % left()) if fighting else "Next wave in %d s" % ceili(rest), "done": false},
		{"text": "Score %d" % score, "done": false}]


func target() -> Dictionary:
	var best := {}
	var low := INF
	for s in sim.ships:
		if not s.dead and PilotAI.is_hostile(sim, s):
			var d := sim.dist(sim.player.pos, s.pos)
			if d < low:
				low = d
				best = {"pos": s.pos, "r": 240.0, "hold": false, "label": s.name, "ship": s}
	if best.is_empty():
		for f in sim.files:
			var d := sim.dist(sim.player.pos, f.pos)
			if d < low:
				low = d
				best = {"pos": f.pos, "r": 40.0, "hold": false, "label": "Loose file", "ship": f.carrier}
	return best


func can_leave() -> bool: return false


func step(dt: float) -> void:
	if int(sim.stats["kills"]) > _kills:
		score += (int(sim.stats["kills"]) - _kills) * 25 * maxi(1, wave)
		_kills = sim.stats["kills"]
	if int(sim.stats["files"]) > _files:
		score += (int(sim.stats["files"]) - _files) * (20 + wave * 10)
		_files = sim.stats["files"]
	if sim.player.dead:
		return
	if fighting:
		if left() == 0:
			fighting = false
			rest = BREAK
			_picked = false
			score += 100 * wave
			var p := sim.player
			p.hull = minf(p.max_hull, p.hull + p.max_hull * 0.25)
			sim.wallet["missiles"] = int(sim.wallet["missiles"]) + 2
			for i in 2:
				sim.add_pickup("fuel", sim._far_from([p.pos], 240.0, 700.0, 0.0), 30.0)
			sim.tell("wave_clear", {"n": wave, "bonus": 100 * wave})
			sim.note("Wave %d cleared: +%d points, hull patched, +2 darts." % [wave, 100 * wave], "bin", 4.0)
		return
	rest -= dt
	if not _picked and rest < BREAK - 1.6:
		_picked = true
		_offer()
	elif rest <= 0.0:
		_next_wave()


func _offer() -> void:
	var pool := PERKS.filter(func(o: Dictionary) -> bool: return not (o.get("once", false) and sim.perks.has(o["id"])))
	var options := []
	for i in 3:
		var k := sim.rng.randi() % pool.size()
		var o: Dictionary = pool[k].duplicate()
		o["cost"] = 0
		options.append(o)
		pool.remove_at(k)
	sim.ask("perk", {"wave": wave, "options": options})


func answer(_kind: String, id: String, _data: Dictionary) -> bool:
	var p := sim.player
	var k := sim.perks
	match id:
		"power": k["power"] = float(k.get("power", 1.0)) * 1.15
		"rate": p.fire_interval /= 1.12
		"cool": p.cooling *= 1.25
		"hull":
			p.max_hull += 25.0
			p.hull = p.max_hull
		"shield":
			p.max_shield += 20.0
			p.shield = p.max_shield
		"fold": k["fold"] = float(k.get("fold", 1.0)) * 0.75
		"magnet": k["magnet"] = float(k.get("magnet", 1.0)) * 1.5
		"darts":
			sim.wallet["missiles"] = int(sim.wallet["missiles"]) + 5
			k["darts"] = float(k.get("darts", 1.0)) * 1.15
		"speed":
			p.max_speed *= 1.08
			p.accel *= 1.08
		"tape": p.repair += 1.2
		_: k[id] = true
	if not k.has("list"):
		k["list"] = []
	k["list"].append(id)
	sim.tell("bought", {"id": id})
	return true


func _next_wave() -> void:
	wave += 1
	fighting = true
	sim.threat = mini(6, 1 + wave / 2)
	var weights: Dictionary = Book.archetypes()["hostile_weights"]
	var teams := []
	for team in Book.factions():
		if team != "Registry" and team != sim.player.team:
			teams.append(team)
	var crew: Array = [sim.pick(teams), sim.pick(teams)]
	var n := mini(14, 1 + wave)
	for i in n:
		var arch := sim._weighted(weights)
		if wave >= 3 and i == 0: arch = "skirmisher"
		if wave >= 5 and i == 1: arch = "beam"
		if wave < 3 and arch == "beam": arch = "grunt"
		var s := sim.spawn_npc(arch, crew[i % 2], sim.player.pos + Vector2.from_angle(TAU * i / n + sim.rnd(-0.3, 0.3)) * sim.rnd(620, 900), true)
		var grow := 1.0 + maxi(0, wave - 4) * 0.06
		s.max_hull *= grow
		s.hull = s.max_hull
		s.damage *= grow
		s.greeted = i > 0
		s.a = sim.to(s.pos, sim.player.pos).angle()
	if wave % 5 == 0:
		Shredder.spawn(sim, wave / 5)
	if wave % 2 == 0 and sim.hazards.size() < 6:
		sim.add_hazard("rock" if sim.rng.randf() < 0.5 else "sentry", sim._far_from([sim.player.pos], 500.0))
	for i in 2:
		var f := sim.add_file(sim._far_from([sim.player.pos], 260.0, 900.0, 0.0), sim.rng.randf() < 0.14)
		f.value = 10.0 + wave * 5.0
	sim.tell("wave", {"n": wave, "count": n})


func farewell() -> String: return ""
