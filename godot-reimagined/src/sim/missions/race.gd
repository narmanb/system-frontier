extends Mission
## Comet Post Race: two laps through seven rings against pilots who really fly the course.
## First place wins the Master Disk; anything else earns a rematch.

const RINGS := 7
const LAPS := 2
const REACH := 96.0
const PRIZE := 80
var rings: Array[SimThings.Marker] = []
var racers: Array[Craft] = []
var count := 3.99                  ## countdown before the start
var clock := 0.0
var passed := 0                    ## rings passed by the player
var finished := 0                  ## racers across the line
var running := false
var tries := 0
var over := false
var _start := Vector2.ZERO
var _start_a := 0.0
var _grid := {}


func setup() -> void:
	var c := sim.size * 0.5
	var turn := sim.rnd(0, TAU)
	for i in RINGS:
		var a := turn + TAU * i / RINGS
		var wob := sim.rnd(0.80, 1.10)
		var m := sim.add_marker("ring", c + Vector2(cos(a) * sim.size.x * 0.34, sin(a) * sim.size.y * 0.35) * wob, i)
		m.r = REACH
		m.label = str(i + 1)
		rings.append(m)
	for i in RINGS:
		var before := rings[posmod(i - 1, RINGS)].pos
		var after := rings[(i + 1) % RINGS].pos
		rings[i].angle = (after - before).angle()
	var last := rings[RINGS - 1].pos
	_start = last.lerp(rings[0].pos, 0.30)
	_start_a = (rings[0].pos - last).angle()
	sim.gate_pos = sim.wrapped(last + Vector2.from_angle(rings[RINGS - 1].angle + PI * 0.5) * 420.0)
	sim.ships.clear()
	for i in 3 + int(sim.threat >= 3):
		var s := sim.spawn_npc("grunt", "Comet Post", _start, false)
		s.mind = "racer"
		s.team = "Rivals"
		s.color = Book.faction_color("Comet Post")
		s.greeted = true
		racers.append(s)
	_line_up()


func _line_up() -> void:
	count = 3.99
	clock = 0.0
	passed = 0
	finished = 0
	running = false
	placed = 0
	over = false
	var side := Vector2.from_angle(_start_a + PI * 0.5)
	var back := Vector2.from_angle(_start_a + PI)
	var p := sim.player
	p.pos = sim.wrapped(_start)
	p.a = _start_a
	p.vel = Vector2.ZERO
	p.hull = p.max_hull
	p.fuel = p.max_fuel
	_grid = {p.id: p.pos}
	for i in racers.size():
		var s := racers[i]
		if s.dead or not s in sim.ships:
			s.dead = false
			s.hull = s.max_hull
			sim.ships.append(s)
		var k := (i / 2 + 1) * (1 if i % 2 == 0 else -1)
		s.pos = sim.wrapped(_start + side * k * 74.0 + back * absi(k) * 34.0)
		s.a = _start_a
		s.vel = Vector2.ZERO
		s.course = 0
		s.lap = 0
		s.side = 1 if i % 2 == 0 else -1
		# same engine and the same drift as the player's ship; only the nerve differs
		s.skill = [0.44, 0.38, 0.33, 0.41][i % 4] + sim.threat * 0.008 + (sim.difficulty - 1.0) * 0.10 - minf(tries, 3) * 0.03      # each rematch they relax
		s.max_speed = p.max_speed
		s.accel = p.accel
		s.turn = maxf(p.turn, 2.8)
		s.fold_cd = sim.rnd(5.0, 9.0)
		s.fold_t = 0.0
		_grid[s.id] = s.pos


func total() -> int:
	return RINGS * LAPS


func status() -> String:
	if over: return _ordinal(placed)
	return "%d/%d" % [passed, total()]


func lap() -> int:
	return mini(LAPS, passed / RINGS + 1)


func place() -> int:
	if placed > 0: return placed
	var mine := _progress(sim.player, passed)
	var ahead := 1
	for s in racers:
		if _progress(s, s.course) > mine:
			ahead += 1
	return ahead


func _progress(s: Craft, n: int) -> float:
	if n >= total(): return 1e6 - s.timer
	return n * 10000.0 - sim.dist(s.pos, rings[n % RINGS].pos)


static func _ordinal(n: int) -> String:
	return ["", "1st", "2nd", "3rd", "4th", "5th", "6th"][clampi(n, 0, 6)]


func steps() -> Array:
	return [{"text": "Lap %d of %d, ring %d of %d" % [lap(), LAPS, mini(passed % RINGS + 1, RINGS), RINGS], "done": over},
		{"text": "Finish first (now %s)" % _ordinal(place()), "done": placed == 1}, gate_step(sim.gate_open)]


func target() -> Dictionary:
	if over: return gate_target()
	return {"pos": rings[passed % RINGS].pos, "r": REACH * 0.8, "hold": false, "label": "Ring %d" % (passed % RINGS + 1),
		"next": rings[(passed + 1) % RINGS].pos}


func step(dt: float) -> void:
	var p := sim.player
	for m in rings:
		m.active = not over and m.index == passed % RINGS
	if count > 0.0 and not over:
		var before := ceili(count)
		count -= dt
		p.pos = _grid[p.id]
		p.vel = Vector2.ZERO
		p.thrust = maxf(p.thrust, 0.0)
		if ceili(count) != before:
			sim.tell("count", {"n": ceili(count)})
		if count <= 0.0:
			running = true
		return
	if not running:
		return
	clock += dt
	if sim.dist(p.pos, rings[passed % RINGS].pos) < REACH + p.r * 0.5 and passed < total():
		passed += 1
		sim.tell("ring", {"pos": rings[(passed - 1) % RINGS].pos, "id": rings[(passed - 1) % RINGS].id, "n": passed, "last": passed == total()})
		p.fuel = minf(p.max_fuel, p.fuel + 6.0)
		if passed == RINGS:
			sim.note("Final lap!", "flag", 2.5)
		if passed >= total():
			finished += 1
			placed = finished
			_finish_line()


func _finish_line() -> void:
	running = false
	over = true
	if placed == 1:
		sim.earn(PRIZE, "bonus")
		sim.shift_relation("Comet Post", 6.0)
		if sim.cfg.get("disk", false):
			var d := sim.add_pickup("disk", sim.wrapped(sim.player.pos + sim.player.vel.normalized() * 260.0))
			d.vel = Vector2.ZERO
		sim.open_gate("First place in %.1f s! +%d credits." % [clock, PRIZE])
	else:
		sim.earn(20, "bonus")
		sim.ask("rematch", {"place": placed, "time": clock, "disk": sim.cfg.get("disk", false), "options": [
			{"id": "again", "label": "Race again", "detail": "Same course, fresh tank.", "cost": 0},
			{"id": "leave", "label": "Accept %s place" % _ordinal(placed), "detail": "The gate opens. The Master Disk stays with the winner." if sim.cfg.get("disk", false) else "The gate opens.", "cost": 0}]})


func answer(_kind: String, id: String, _data: Dictionary) -> bool:
	if id == "again":
		tries += 1
		spare += clock                                     # the grade looks at the last race only
		_line_up()
	else:
		sim.open_gate("Race over. The fold gate is open.")
	return true


func drive(s: Craft, dt: float) -> void:
	if s.mind != "racer":
		super(s, dt)
		return
	if count > 0.0:
		s.pos = _grid.get(s.id, s.pos)
		s.vel = Vector2.ZERO
		s.thrust = 0.3
		return
	if s.course >= total():
		PilotAI.steer(sim, s, PilotAI.wander(sim, s, dt), dt, 0.25)
		return
	var ring := rings[s.course % RINGS]
	var after := rings[(s.course + 1) % RINGS]
	var d := sim.to(s.pos, ring.pos)
	# aim for a course and thrust until the drift fits it, slower where the next leg turns off
	var on := sim.to(ring.pos, after.pos).normalized()
	var bend := absf(angle_difference(d.angle(), on.angle())) / PI
	var lead := (passed - s.course) + (sim.dist(s.pos, ring.pos) - sim.dist(sim.player.pos, rings[passed % RINGS].pos)) / 1500.0
	var nerve := maxf(0.17, s.skill + clampf(lead * 0.10, -0.24, 0.12))        # waits a little, hurries a little
	var pace := minf(s.max_speed, lerpf(s.max_speed, 170.0, minf(1.0, bend * 1.5)) + d.length() * 0.9) * nerve
	var want := (d + on * 50.0 + ring_side(ring) * s.side * 22.0).normalized() * pace - s.vel
	PilotAI.head(s, want.angle(), dt)
	if want.length() > 20.0 and absf(angle_difference(s.a, want.angle())) < 0.8:
		s.vel += s.facing() * s.accel * dt
		s.thrust = lerpf(s.thrust, 1.0, 1.0 - exp(-dt * 8.0))
	s.fold_cd -= dt
	if s.fold_t > 0.0:
		s.fold_t -= dt
	elif s.fold_cd <= 0.0 and d.length() > 700.0 and absf(angle_difference(s.vel.angle(), d.angle())) < 0.2 and lead > 0.0:
		s.fold_cd = sim.rnd(6.5, 11.0)
		s.fold_t = 0.36
		s.vel += s.facing() * s.max_speed * 0.4
		sim.tell("fold", {"pos": s.pos, "a": s.a, "npc": true})
	if d.length() < REACH + 12.0:
		s.course += 1
		if s.course >= total():
			finished += 1
			s.timer = clock
			sim.tell("rival_done", {"who": s.name, "place": finished})
			sim.note("%s finishes %s." % [s.name, _ordinal(finished)], "flag", 3.0)


func ring_side(m: SimThings.Marker) -> Vector2:
	return Vector2.from_angle(m.angle + PI * 0.5)


func farewell() -> String:
	return "First place. The Post salutes you." if placed == 1 else "Race logged. The rings will be here."


func dispose() -> void:
	racers.clear()
