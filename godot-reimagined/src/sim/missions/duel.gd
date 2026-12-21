extends Mission
## Locked Duel: beat every duelist. When the last falls, their champion steps in.

var total := 0
var beaten := 0
var champion: Craft
var phase := 0                     ## 0 duelists, 1 champion, 2 done
var _pause := 0.0
var _team := ""


func setup() -> void:
	_team = sim._pick_raider()
	var n := maxi(2, roundi((1 + sim.threat) * maxf(0.8, sim.difficulty)))
	total = n + 1
	var kinds := ["grunt", "skirmisher", "raider", "hunter", "beam"]
	for i in n:
		var a := TAU * i / n + sim.rnd(-0.2, 0.2)
		var arch: String = kinds[mini(i, 1 + sim.threat)] if i > 0 else "grunt"
		var s := sim.spawn_npc(arch, _team, sim.player.pos + Vector2.from_angle(a) * sim.rnd(640, 760), true)
		s.a = a + PI
		s.greeted = i > 0


func status() -> String:
	return "%d left" % maxi(0, total - beaten)


func steps() -> Array:
	return [{"text": "Beat the duelists (%d of %d)" % [mini(beaten, total - 1), total - 1], "done": beaten >= total - 1},
		{"text": "Beat the champion", "done": phase == 2}, gate_step(sim.gate_open)]


func target() -> Dictionary:
	if phase == 2: return gate_target()
	var best := {}
	var low := INF
	for s in sim.ships:
		if not s.dead and s.team == _team:
			var d := sim.dist(sim.player.pos, s.pos)
			if d < low:
				low = d
				best = {"pos": s.pos, "r": 200.0, "hold": false, "label": s.name, "ship": s}
	return best


func step(dt: float) -> void:
	if phase == 0:
		var left := 0
		for s in sim.ships:
			if not s.dead and s.team == _team:
				left += 1
		if left == 0:
			_pause += dt
			if _pause > 1.6:
				_call_champion()
	elif phase == 1 and (champion == null or champion.dead):
		phase = 2
		champion = null
		sim.open_gate("The champion yields. The gate unlocks.")


func _call_champion() -> void:
	phase = 1
	beaten = maxi(beaten, total - 1)
	var at := sim.player.pos + Vector2.from_angle(sim.rnd(0, TAU)) * 620.0
	champion = sim.spawn_npc("hunter", _team, at, true)
	champion.champion = true
	champion.max_hull = 150.0 + sim.threat * 26.0
	champion.hull = champion.max_hull
	champion.damage *= 1.25
	champion.max_speed *= 1.12
	champion.turn *= 1.15
	champion.r = 25.0
	champion.scale = 1.22
	champion.cycle = 1.2
	champion.greeted = true
	champion.a = sim.to(champion.pos, sim.player.pos).angle()
	sim.tell("champion", {"id": champion.id, "pos": champion.pos, "name": champion.name, "team": _team})
	sim.say(champion, "warn", true)


func on_wreck(s: Craft, _mine: bool) -> void:
	if s.team == _team:
		beaten += 1
	if s.champion:
		if sim.cfg.get("disk", false):
			sim.add_pickup("disk", s.pos)
		else:
			sim.add_pickup("alloy", s.pos)


func farewell() -> String:
	return "The lane is yours."


func dispose() -> void:
	champion = null
