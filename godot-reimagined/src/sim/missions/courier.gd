extends Mission
## Courier Escort: link with a post ship, then keep raiders off it all the way to the terminal.

var ship: Craft
var terminal: SimThings.Marker     ## where the mail goes next
var stops: Array[SimThings.Marker] = []
var stop := 0
var linked := false
var delivered := false
var _wave := 0
var _wave_t := 6.0


func setup() -> void:
	var at := sim.wrapped(sim.player.pos + Vector2(240, -120))
	ship = sim.spawn_npc("grunt", "Comet Post", at, false)
	ship.mind = "courier"
	ship.team = sim.player.team
	ship.color = Book.faction_color("Comet Post")
	ship.max_hull = 150.0 + sim.threat * 10.0
	ship.hull = ship.max_hull
	ship.max_speed = 235.0
	ship.accel = 210.0
	ship.greeted = true
	ship.name = str(sim.pick(Book.factions()["Comet Post"]["pilots"]))
	for i in 2:
		var from := sim.player.pos if i == 0 else stops[0].pos
		var m := sim.add_marker("terminal", sim._far_from([from], 1050.0, 1700.0, 120.0), i)
		m.r = 110.0
		m.label = "Terminal %s" % ["A", "B"][i]
		m.active = i == 0
		stops.append(m)
	terminal = stops[0]
	sim.gate_pos = sim.wrapped(stops[1].pos + sim.to(stops[0].pos, stops[1].pos).normalized() * 300.0)


func status() -> String:
	if delivered: return "Delivered"
	return "Find" if not linked else "%d%%" % roundi(ship.health() * 100.0)


func steps() -> Array:
	return [{"text": "Link up with %s" % ship.name, "done": linked},
		{"text": "Deliver to terminal A", "done": stop > 0},
		{"text": "Deliver to terminal B", "done": delivered}, gate_step(sim.gate_open)]


func target() -> Dictionary:
	if delivered: return gate_target()
	if not linked: return {"pos": ship.pos, "r": 60.0, "hold": true, "label": ship.name}
	return {"pos": terminal.pos, "r": 90.0, "hold": true, "label": terminal.label}


func step(dt: float) -> void:
	var p := sim.player
	if delivered or ship == null:
		return
	if ship.dead:
		sim.fail("The courier was lost, and the mail with it.")
		ship = null
		delivered = true
		return
	if not linked:
		if sim.dist(p.pos, ship.pos) < 95.0:
			linked = true
			sim.tell("hook", {"id": ship.id, "pos": ship.pos})
			sim.tell("say", {"who": ship.name, "team": "Comet Post", "text": "Link's good! Lead the way, I'm right behind you.", "id": ship.id, "topic": "hail"})
		return
	_wave_t -= dt
	if _wave_t <= 0.0 and _wave < 3 + sim.threat / 2 and sim.dist(ship.pos, terminal.pos) > 380.0:
		_wave += 1
		_wave_t = sim.rnd(13.0, 18.0)
		var n := 1 + int(sim.threat >= 2) + int(sim.threat >= 4)
		var before := sim.ships.size()
		ambush(ship.pos, n)
		for i in range(before, sim.ships.size()):
			sim.ships[i].grudge = ship          # they want the mail
			sim.ships[i].grudge_t = 60.0
	if sim.dist(p.pos, terminal.pos) < 150.0 and sim.dist(ship.pos, terminal.pos) < 150.0:
		if stop == 0:
			stop = 1
			terminal.done = true
			terminal.active = false
			sim.tell("mended", {"id": terminal.id, "pos": terminal.pos})
			sim.tell("say", {"who": ship.name, "team": "Comet Post", "text": "One down! Second address is across the sector.", "id": ship.id, "topic": "hail"})
			sim.note("First delivery made. One to go.", "mail", 3.0)
			terminal = stops[1]
			terminal.active = true
			_wave_t = minf(_wave_t, 5.0)
			return
		delivered = true
		bonus = roundi(ship.health() * 20.0)
		sim.earn(bonus, "bonus")
		sim.stats["helped"] += 1
		sim.shift_relation("Comet Post", 10.0)
		terminal.done = true
		sim.tell("mended", {"id": terminal.id, "pos": terminal.pos})
		sim.tell("say", {"who": ship.name, "team": "Comet Post", "text": "Signed, sealed, delivered. You're a professional!", "id": ship.id, "topic": "thanks"})
		sim.open_gate("Mail delivered. Bonus for its condition: +%d." % bonus)


func drive(s: Craft, dt: float) -> void:
	if s != ship:
		super(s, dt)
		return
	if delivered:
		PilotAI.steer(sim, s, terminal.pos, dt, clampf(sim.dist(s.pos, terminal.pos) / 300.0, 0.0, 0.5))
	elif not linked:
		s.a += dt * 0.3
		s.vel *= pow(0.97, dt * 60.0)
	else:
		var p := sim.player
		var slot := p.pos - p.vel.normalized() * 96.0 if p.vel.length() > 30.0 else p.pos - p.facing() * 96.0
		var gap := sim.dist(s.pos, slot)
		PilotAI.steer(sim, s, slot + p.vel * 0.3, dt, clampf(gap / 130.0, 0.0, 1.0))
		s.hull = minf(s.max_hull, s.hull + dt * 1.5)


func on_wreck(s: Craft, _mine: bool) -> void:
	if s == ship:
		sim.note("The courier is gone.", "alarm", 4.0)


func farewell() -> String:
	return "The mail got through."


func dispose() -> void:
	ship = null
