class_name SectorSim
extends RefCounted
## One sector, simulated at a fixed 60 Hz. Knows nothing about nodes, rendering or input
## devices: the view reads its state and drains `events` once per frame.
##
## Rules carried over from System Frontier (inertial flight, heat, shields, loose files,
## thieves, faction wars, warrants, hazards) are listed with their numbers in docs/PARITY.md.

const TICK := 1.0 / 60.0
const GATE_R := 60.0
const FOLD_TIME := 0.42
const FOLD_COOLDOWN := 2.4
const TRACE_TIME := 1.7                ## how long a veiled ship stays faded after a fold
const FOLD_FUEL := 10.0
const BITE := 2.0                      ## what crews' guns do to the pilot, compared with each other
const RAIDERS := ["Tatterjacks", "Silverfish"]
const FILE_WORDS := [
	["letter_to_gran", "txt"], ["holiday_07", "bmp"], ["mixtape_b", "wav"], ["budget_final_v9", "xls"], ["save_slot_3", "dat"],
	["moon_song", "mid"], ["recipe_soup", "txt"], ["thesis_draft", "doc"], ["cat_asleep", "bmp"], ["level_12", "map"],
	["phonebook", "db"], ["poem_unsent", "txt"], ["starfield", "scr"], ["driver_disk_2", "zip"], ["high_scores", "ini"],
	["birthday", "avi"], ["novel_ch4", "doc"], ["tax_1998", "xls"], ["garden_plan", "bmp"], ["old_password", "txt"],
	["choir_demo", "wav"], ["ship_blueprint", "cad"], ["love_letter", "txt"], ["first_program", "bas"]]

var cfg := {}
const WIDE := Vector2(5760, 4032)   ## 2.6 times the room of the original sheet
const ARENA := Vector2(3600, 2520)  ## bosses and duels stay close
var size := WIDE
var rng := RandomNumberGenerator.new()
var t := 0.0
var kind := "normal"
var threat := 1
var difficulty := 1.0
var is_space := true
var sector_name := "SECTOR"

var player: Craft
var ships: Array[Craft] = []
var files: Array[LooseFile] = []
var shots: Array[SimThings.Shot] = []
var beams: Array[SimThings.Beam] = []
var hazards: Array[SimThings.Hazard] = []
const SQUARE := 360.0            ## about the side of the squares solid hazards are sorted into
var _square_size := Vector2.ONE * SQUARE
var _map := {}
var _map_age := 99
var _map_n := -1
var _map_w := 1
var _map_h := 1
var pickups: Array[SimThings.Pickup] = []
var markers: Array[SimThings.Marker] = []
var gate_pos := Vector2.ZERO
var gate_open := false
var gate_at := -1.0                ## time the gate opened
var mission: Mission

## What the pilot carries. The campaign copies it back when the sector ends well.
var wallet := {}
var tally := {"files": 0, "bounty": 0, "found": 0, "bonus": 0, "salvage": {"alloy": 0, "circuits": 0, "data": 0}, "spent": 0}
var stats := {"kills": 0, "shots": 0, "hits": 0, "files": 0, "lost": 0, "burned": 0, "damage": 0.0, "crimes": 0, "folds": 0, "helped": 0, "top_speed": 0.0}
var files_total := 0

var events: Array[Dictionary] = []
var over := false
var won := false
var leaving := 0.0                 ## seconds into the exit through the gate
var reason := ""
var choice := {}                   ## pending question for the pilot; the world waits
var calm := 0.0                    ## seconds after the pilot first moves in which nobody picks a fight
var perks := {}                    ## Recycle Bin updates picked between waves

var _next_id := 1
var _say_t := 0.0
var _arrive_t := 30.0
var _helped := false
var _warned_file := false
var _ending := -1.0


# ------------------------------------------------------------------ setup

func setup(config: Dictionary) -> void:
	cfg = config
	var seed_value := int(cfg.get("seed", -1))
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	kind = str(cfg.get("kind", "normal"))
	size = cfg.get("size", ARENA if kind in ["boss", "duel"] else WIDE)
	threat = int(cfg.get("threat", 1))
	difficulty = float(cfg.get("difficulty", 1.0))
	is_space = bool(cfg.get("is_space", true))
	sector_name = str(cfg.get("name", "SECTOR"))
	wallet = (cfg.get("wallet", {}) as Dictionary).duplicate(true)
	wallet.merge({"credits": 0, "missiles": 5, "laser": 1, "armor": 1, "warrant": 0, "relations": {}, "salvage": {"alloy": 0, "circuits": 0, "data": 0}, "disks": []})
	for team in Book.factions():
		if not wallet["relations"].has(team):
			wallet["relations"][team] = 0.0
	player = _make_player(cfg)
	calm = float(cfg.get("calm", 0.0))
	gate_pos = _far_from([player.pos], 820.0 * size.x / ARENA.x, 1500.0 * size.x / ARENA.x)
	mission = Mission.create(kind)
	mission.sim = self
	_populate()
	mission.setup()
	_arrive_t = rnd(14.0, 22.0)


# The workshop figures are the original's. These turn them into the pace of this game.
const SPEED := 2.3
const PUSH := 2.0
const NIMBLE := 1.25
const FOE_SPEED := 1.45
const FOE_PUSH := 1.6
const SPIN_MOST := 14.0


func _make_player(c: Dictionary) -> Craft:
	var perf: Dictionary = c["perf"]
	var p := Craft.new()
	p.id = _id()
	p.is_player = true
	p.name = str(c.get("pilot", "Operator"))
	p.team = str(c.get("team", "Menders"))
	p.kit = str(c.get("kit", "hull:red_falcon"))
	p.pos = size * 0.5
	p.a = -PI * 0.5
	p.r = float(c.get("radius", 18))
	p.max_hull = float(perf["max_hull"]) + (int(wallet["armor"]) - 1) * 12.0
	p.hull = p.max_hull
	p.max_fuel = perf["max_fuel"]
	p.fuel = p.max_fuel
	p.max_speed = perf["max_speed"] * SPEED
	p.accel = perf["accel"] * PUSH
	p.turn = perf["turn"] * NIMBLE
	p.burn = perf["burn"]
	p.coast_drag = perf["coast_drag"]
	p.damage = perf["damage"]
	p.fire_interval = perf["fire_interval"]
	p.cooling = perf["cooling"]
	p.heat_per_shot = perf["heat"]
	p.missile_damage = perf["missile_damage"]
	p.max_shield = perf["shield"]
	p.shield = p.max_shield
	p.shield_rate = perf["shield_rate"]
	p.cloak_chance = perf["cloak"]
	p.repair = perf["repair"]
	p.pickup = perf["pickup"]
	p.salvage = perf["salvage"]
	p.radar = perf["radar"]
	p.modules = c.get("modules", {})
	p.skill = float(perf["stats"]["inertia"])
	p.invuln = 4.0
	p.color = Book.faction_color(p.team)
	return p


func _populate() -> void:
	var files_n := 0 if kind in Book.campaign()["no_files"] or kind == "endless" else int(cfg.get("files", 5))
	for i in files_n:
		add_file(_far_from([player.pos], 260.0), rng.randf() < 0.14)
	files_total = files.size()
	for i in (3 + threat + (2 if size == WIDE else 0) if kind != "endless" else 4):
		add_pickup("fuel", _far_from([player.pos], 300.0), 30.0)
	if kind == "endless":
		_lanes(1)
		return
	if not kind in ["boss", "duel"]:
		var n := maxi(2, roundi((ceili(threat * 0.72) + 2) * maxf(0.8, difficulty) * 1.35))
		if files_n == 0:
			n = maxi(2, n - 1)
		for i in n:
			spawn_traffic()
	var hz := threat if kind == "boss" else maxi(0, threat - 1)
	if kind in ["rescue", "repair", "courier", "scan", "defrag", "race"]:
		hz = threat / 2
	for i in hz:
		add_hazard("sentry" if rng.randf() < 0.55 else "cloud", _far_from([player.pos, gate_pos], 420.0))
	var rocks := (7 + threat * 2 if is_space else 1 + threat / 2)
	if kind == "race":
		rocks = 0
	if kind != "race" and size == WIDE:
		_lanes(2 + int(threat >= 3))
	for i in rocks:
		add_hazard("rock" if is_space else "mine", _far_from([player.pos, gate_pos], 360.0))
	if kind != "boss":
		for i in 1 + int(threat >= 3):
			_add_discovery()
	if kind in ["normal", "blackhole"]:
		if threat >= 2: _require("skirmisher")
		if threat >= 3: _require("beam")


## Slaloms: two staggered rows of solid things with stars strung through the gaps, and a
## nest of bumpers to be thrown about in. Nobody has to fly them. They pay a little.
func _lanes(n: int) -> void:
	var what := "rock" if is_space else "bumper"
	for i in n:
		var at := _far_from([player.pos, gate_pos], 700.0)
		var a := rnd(0, TAU)
		var bend := rnd(-0.11, 0.11)
		var steps := 9
		for k in steps:
			var dir := Vector2.from_angle(a)
			var side := dir.orthogonal() * (1.0 if k % 2 == 0 else -1.0)
			_solid(what, at + side * rnd(70, 95), rnd(38, 56) if is_space else 34.0)
			if k % 3 == 1: _solid(what, at + side * rnd(260, 320), rnd(52, 84) if is_space else 42.0)
			if not _taken(at - side * 72.0, 24.0):
				add_pickup("star", at - side * 72.0, 2.0)
			at += dir * 215.0
			a += bend
	for i in n:
		var at := _far_from([player.pos, gate_pos], 620.0)
		var a := rnd(0, TAU)
		for k in 3: _solid("bumper", at + Vector2.from_angle(a + TAU * k / 3.0) * 125.0, 40.0)
		add_pickup("star", at, 5.0)


func _solid(what: String, at: Vector2, r: float) -> void:
	if _taken(at, r + 60.0):
		return
	var h := add_hazard(what, at, r)
	h.vel *= 0.06                                         # rows must stay rows
	h.spin *= 0.4


## Something the mission needs, the gate or the start is in the way.
func _taken(at: Vector2, r: float) -> bool:
	if dist(at, player.pos) < r + 260.0 or dist(at, gate_pos) < r + 220.0:
		return true
	for f in files:
		if dist(at, f.pos) < r + 30.0: return true
	for h in hazards:
		if h.kind != "cloud" and dist(at, h.pos) < r + h.r - 40.0: return true
	return false


func _require(arch: String) -> void:
	for s in ships:
		if s.archetype == arch and PilotAI.is_fighter(s):
			return
	spawn_npc(arch, _pick_raider(), _far_from([player.pos], 900.0), true)


func _pick_raider() -> String:
	## A hostile crew: raiders first, otherwise whoever likes the pilot least.
	var pool: Array = []
	for team in RAIDERS:
		if team != player.team:
			pool.append(team)
	var worst := ""
	var low := -10.0
	for team in wallet["relations"]:
		if team != player.team and team != "Registry" and float(wallet["relations"][team]) < low:
			low = wallet["relations"][team]
			worst = team
	if worst != "":
		pool.append(worst)
	return pool[rng.randi() % pool.size()]


func _add_discovery() -> void:
	var m := add_marker(["cache", "lost", "vendor", "quarantine"][rng.randi() % 4], _far_from([player.pos, gate_pos], 460.0))
	m.r = 34.0
	m.angle = rnd(0, TAU)


## Spots the landscape should level out for (planet sectors).
func clearings() -> Array:
	var out: Array = [{"pos": gate_pos, "r": 260.0}, {"pos": player.pos, "r": 200.0}]
	for m in markers:
		out.append({"pos": m.pos, "r": 190.0})
	return out


# ------------------------------------------------------------------ helpers

func _id() -> int:
	_next_id += 1
	return _next_id


func rnd(a: float, b: float) -> float:
	return a + rng.randf() * (b - a)


func pick(list: Array) -> Variant:
	return list[rng.randi() % list.size()]


func wrapped(p: Vector2) -> Vector2:
	return Vector2(fposmod(p.x, size.x), fposmod(p.y, size.y))


## Shortest way from `a` to `b` on the wrapped sheet.
func to(a: Vector2, b: Vector2) -> Vector2:
	var d := b - a
	d.x -= roundf(d.x / size.x) * size.x
	d.y -= roundf(d.y / size.y) * size.y
	return d


func dist(a: Vector2, b: Vector2) -> float:
	return to(a, b).length()


func tell(what: String, data := {}) -> void:
	data["k"] = what
	events.append(data)


func note(text: String, icon := "info", hold := 3.0) -> void:
	tell("note", {"text": text, "icon": icon, "hold": hold})


func say(s: Craft, topic: String, urgent := false) -> void:
	if s == null or (_say_t > 0.0 and not urgent):
		return
	var f: Dictionary = Book.factions().get(s.team, {})
	if f.is_empty():
		return
	var lines: Array = f["lines"].get(topic, [])
	if lines.is_empty():
		return
	_say_t = 3.4
	tell("say", {"who": s.name, "team": s.team, "text": pick(lines), "id": s.id, "topic": topic})


func relation(team: String) -> float:
	return float(wallet["relations"].get(team, 0.0))


func shift_relation(team: String, amount: float) -> void:
	if team == player.team or not wallet["relations"].has(team):
		return
	wallet["relations"][team] = clampf(relation(team) + amount, -100.0, 100.0)
	tell("relation", {"team": team, "amount": amount})


func earn(amount: int, book := "found") -> void:
	wallet["credits"] = int(wallet["credits"]) + amount
	tally[book] = int(tally[book]) + amount


func earn_salvage(what: String, n := 1) -> void:
	wallet["salvage"][what] = int(wallet["salvage"].get(what, 0)) + n
	tally["salvage"][what] = int(tally["salvage"][what]) + n


## A random spot at least `min_d` from every point in `away` and clear of markers.
func _far_from(away: Array, min_d: float, max_d := INF, spacing := 230.0) -> Vector2:
	var best := size * 0.25
	var best_score := -INF
	for i in 48:
		var p := Vector2(rnd(0, size.x), rnd(0, size.y))
		var near := INF
		for q in away:
			near = minf(near, dist(p, q))
		var room := INF
		for m in markers:
			room = minf(room, dist(p, m.pos))
		if gate_pos != Vector2.ZERO:
			room = minf(room, dist(p, gate_pos))
		if near >= min_d and near <= max_d and room >= spacing:
			return p
		var score := minf(near, min_d) + minf(room, spacing) - (maxf(0.0, near - max_d) if max_d < INF else 0.0)
		if score > best_score:
			best_score = score
			best = p
	return best


# ------------------------------------------------------------------ making things

func add_file(at: Vector2, blotted := false) -> LooseFile:
	var f := LooseFile.new()
	f.id = _id()
	f.pos = wrapped(at)
	f.kind = rng.randi() % 7
	f.blotted = blotted
	f.value = 10.0 + threat * 4.0
	f.vel = Vector2.from_angle(rnd(0, TAU)) * rnd(8, 18)
	f.spin = rnd(0, TAU)
	f.drift_t = rnd(1.8, 4.2)
	f.spread_t = rnd(16.0, 30.0)
	var w: Array = FILE_WORDS[rng.randi() % FILE_WORDS.size()]
	f.set_meta("name", "%s.%s" % [w[0], w[1]])
	files.append(f)
	if kind != "endless" and rng.randf() < 0.16 + threat * 0.07:
		_add_clip(f)
	return f


func _add_clip(f: LooseFile) -> void:
	var s := Craft.new()
	s.id = _id()
	s.kit = "fleet:clip_drone"
	s.name = "Clip %d" % (10 + rng.randi() % 89)
	s.team = "Clips"
	s.mind = "clip"
	s.archetype = "clip"
	s.color = Color("#cfd8e3")
	s.r = 10.0
	s.scale = 0.8
	s.max_hull = 18.0
	s.hull = 18.0
	s.guard = f
	s.orbit = rnd(0, TAU)
	s.orbit_v = rnd(0.9, 1.5)
	s.orbit_r = rnd(36, 44)
	s.pos = f.pos + Vector2.from_angle(s.orbit) * s.orbit_r
	s.damage = 3.2
	s.accel = 170.0
	s.max_speed = 210.0
	s.turn = 3.6
	s.cd = rnd(0.5, 2.0)
	ships.append(s)


func add_pickup(what: String, at: Vector2, amount := 1.0, push := Vector2.ZERO, life := INF) -> SimThings.Pickup:
	var p := SimThings.Pickup.new()
	p.id = _id()
	p.kind = what
	p.pos = wrapped(at)
	p.vel = push
	p.amount = amount
	p.life = life
	p.spin = rnd(0, TAU)
	p.r = 13.0 if what in ["fuel", "tape", "darts", "disk"] else 9.0
	pickups.append(p)
	return p


func add_hazard(what: String, at: Vector2, r := 0.0) -> SimThings.Hazard:
	var h := SimThings.Hazard.new()
	h.id = _id()
	h.kind = what
	h.pos = wrapped(at)
	h.a = rnd(0, TAU)
	h.spin = rnd(-0.7, 0.7)
	h.cd = rnd(0, 2)
	h.born = t
	match what:
		"rock":
			h.r = r if r > 0.0 else rnd(30, 54)
			h.hp = h.r * 1.4
			h.vel = Vector2.from_angle(h.a) * rnd(18, 42) * (1.6 if r > 0.0 else 1.0)
		"bumper":
			h.r = r if r > 0.0 else 38.0
			h.hp = INF
			h.vel = Vector2.ZERO
		"mine":
			h.r = 17.0
			h.hp = 12.0
			h.vel = Vector2.from_angle(h.a) * 6.0
		"cloud":
			h.r = r if r > 0.0 else rnd(46, 66)
			h.hp = 25.0
			h.vel = Vector2.from_angle(h.a) * 7.0
		_:
			h.r = 26.0
			h.hp = 40.0
	hazards.append(h)
	_map_age = 99
	return h


## Solid hazards that could matter to something of radius r here, in their usual order. Wide
## sectors hold dozens of them, and every ship and shot asks in every step.
func solid_near(pos: Vector2, r: float) -> Array:
	if r > 45.0:
		return hazards.filter(func(h): return h.kind != "cloud")
	if _map_age > 3 or _map_n != hazards.size():
		_map_hazards()
	return _map.get(_square(pos), [])


func _square(pos: Vector2) -> Vector2i:
	return Vector2i(posmod(floori(pos.x / _square_size.x), _map_w), posmod(floori(pos.y / _square_size.y), _map_h))


func _map_hazards() -> void:
	_map.clear()
	_map_age = 0
	_map_n = hazards.size()
	_map_w = maxi(1, floori(size.x / SQUARE))
	_map_h = maxi(1, floori(size.y / SQUARE))
	_square_size = size / Vector2(_map_w, _map_h)      # whole squares only, or the seam would leak
	for h in hazards:
		if h.kind == "cloud": continue
		# 60: how far ships keep away; 45: their own radius; the rest: drift until the next map
		var reach: float = h.r + 60.0 + 45.0 + 20.0 + h.vel.length() * 0.1
		var a := Vector2i(((h.pos - Vector2(reach, reach)) / _square_size).floor())
		var b := Vector2i(((h.pos + Vector2(reach, reach)) / _square_size).floor())
		for x in range(a.x, mini(b.x, a.x + _map_w - 1) + 1):
			for y in range(a.y, mini(b.y, a.y + _map_h - 1) + 1):
				var k := Vector2i(posmod(x, _map_w), posmod(y, _map_h))
				if not _map.has(k): _map[k] = []
				_map[k].append(h)


func add_marker(what: String, at: Vector2, index := 0) -> SimThings.Marker:
	var m := SimThings.Marker.new()
	m.id = _id()
	m.kind = what
	m.pos = wrapped(at)
	m.index = index
	markers.append(m)
	return m


func spawn_npc(arch: String, team: String, at: Vector2, angry: bool) -> Craft:
	var d: Dictionary = Book.archetypes()["archetypes"][arch]
	var f: Dictionary = Book.factions().get(team, {})
	var s := Craft.new()
	s.id = _id()
	s.team = team
	s.archetype = arch
	s.kit = "fleet:" + str(d.get("kit", f.get("kit", "mender")))
	s.heavy = bool(d["heavy"])
	s.color = Book.faction_color(team)
	s.pos = wrapped(at)
	s.a = rnd(-PI, PI)
	s.r = float(d["radius"])
	s.scale = float(d["scale"])
	s.max_hull = float(d["hull"]) + threat * 8.0 + (8.0 if angry else 0.0)
	s.hull = s.max_hull
	s.damage = float(d["damage"]) + threat * 0.35
	s.cycle = clampf(float(d["cycle"]), 0.5, 1.2)
	s.accel = (float(d["accel"]) + threat * 3.0) * FOE_PUSH
	s.max_speed = (float(d["speed"]) + threat * 4.0) * FOE_SPEED
	s.turn = float(d["turn"])
	s.name = _pilot_name(team)
	s.mind = str(d["mind"]) if angry else "collector"
	s.angry = angry
	s.cd = rnd(0.6, 1.6)
	s.beam_wait = rnd(0.8, 1.6)
	s.born = t
	s.think_t = rnd(0.0, 0.4)
	s.side = 1 if rng.randf() < 0.5 else -1
	ships.append(s)
	if t > 0.5:
		tell("arrive", {"id": s.id, "pos": s.pos, "team": team})
	return s


func _pilot_name(team: String) -> String:
	var names: Array = Book.factions().get(team, {}).get("pilots", ["Unknown"])
	var used := {}
	for s in ships:
		used[s.name] = true
	for i in 6:
		var n := str(pick(names))
		if not used.has(n):
			return n
	return "%s %d" % [pick(names), 2 + rng.randi() % 7]


func _weighted(weights: Dictionary) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var roll := rng.randf() * total
	for k in weights:
		roll -= float(weights[k])
		if roll <= 0.0:
			return k
	return weights.keys()[0]


## A ship passing through: usually someone collecting files, sometimes trouble.
func spawn_traffic(near_edge := false) -> Craft:
	var teams: Array = []
	for team in Book.factions():
		if team != "Registry" and (team != player.team or rng.randf() < 0.35):
			teams.append(team)
	var home := _host_team()
	if home != "" and home != player.team:
		teams.append_array([home, home])
	var team: String = pick(teams)
	var rel := relation(team)
	var hostile := false
	if team != player.team:
		hostile = (rel < -25.0 and rng.randf() < 0.28 + threat * 0.05) or rng.randf() < 0.06 + threat * 0.055
		if rel > 25.0:
			hostile = false
	var arch := _weighted(Book.archetypes()["hostile_weights" if hostile else "collector_weights"])
	var at := _far_from([player.pos], 720.0 - threat * 35.0, 1300.0 if near_edge else INF, 0.0)
	var s := spawn_npc(arch, team, at, hostile)
	if not hostile and team != player.team and (rel <= -25.0 or (team in RAIDERS and rel < 40.0)):
		PilotAI.rouse(s)
	return s


func _host_team() -> String:
	var theme := str(cfg.get("theme", ""))
	for team in Book.factions():
		if Book.factions()[team]["home"] == theme and team != "Registry":
			return team
	return ""


# ------------------------------------------------------------------ main step

func step(inp: PilotInput, dt := TICK) -> void:
	if over or not choice.is_empty():
		return
	t += dt
	_say_t -= dt
	for s in ships:
		s.set_meta("p", s.pos)
	if leaving > 0.0:
		_leave_step(dt)
		return
	_fly_player(dt, inp)
	_move_shots(dt)
	for i in range(ships.size() - 1, -1, -1):
		var s := ships[i]
		if not s.dead:
			PilotAI.step(self, s, dt)
	_move_beams(dt)
	_move_files(dt)
	_move_pickups(dt)
	_move_hazards(dt)
	_map_age += 1
	_touch_discoveries()
	_law(dt)
	_traffic(dt)
	mission.step(dt)
	ships = ships.filter(func(s: Craft) -> bool: return not s.dead)
	if _ending >= 0.0:
		_ending -= dt
		if _ending < 0.0:
			_finish(false, reason)
	elif gate_open and mission.can_leave() and dist(player.pos, gate_pos) < GATE_R:
		leaving = 0.001
		player.invuln = 9.0
		tell("leave", {"pos": gate_pos})


func _leave_step(dt: float) -> void:
	leaving += dt
	var d := to(player.pos, gate_pos)
	player.vel = player.vel.lerp(d * 3.0, 1.0 - exp(-dt * 5.0))
	player.a = rotate_toward(player.a, d.angle() if d.length() > 12.0 else player.a, dt * 6.0)
	player.pos = wrapped(player.pos + player.vel * dt)
	player.thrust = 1.0
	if leaving > 1.15:
		_finish(true, mission.farewell())


func _finish(victory: bool, why: String) -> void:
	if over:
		return
	over = true
	won = victory
	reason = why
	tell("end", {"won": victory, "reason": why})


func fail(why: String, delay := 1.9) -> void:
	if over or _ending >= 0.0 or leaving > 0.0:
		return
	reason = why
	_ending = delay


func open_gate(text: String) -> void:
	if gate_open:
		return
	gate_open = true
	gate_at = t
	tell("gate", {"pos": gate_pos})
	note(text, "gate", 4.0)


## Answer to a pending `choice` dialog. Returns false when it cannot be afforded.
func answer(id: String) -> bool:
	if choice.is_empty():
		return true
	var c := choice
	choice = {}
	var ok := true
	match str(c["kind"]):
		"vendor": ok = _vendor(id)
		"quarantine": ok = _quarantine(id)
		_: ok = mission.answer(str(c["kind"]), id, c)
	if not ok:
		choice = c
	return ok


func ask(what: String, data := {}) -> void:
	data["kind"] = what
	choice = data
	tell("ask", {"kind": what})


# ------------------------------------------------------------------ the pilot

func _fly_player(dt: float, inp: PilotInput) -> void:
	var p := player
	if p.dead:
		return
	p.cd -= dt
	p.missile_cd -= dt
	p.fold_cd = maxf(0.0, p.fold_cd - dt)
	p.invuln = maxf(0.0, p.invuln - dt)
	if calm > 0.0:
		if inp.fire or inp.dart: calm = 0.0
		elif p.vel.length() > 20.0 or t > 20.0: calm -= dt
	p.quiet += dt
	p.heat = maxf(0.0, p.heat - p.cooling * dt * (1.6 if p.jammed else 1.0))
	if p.jammed and p.heat <= 45.0:
		p.jammed = false
		tell("cool")
	var rate := 0.0
	var push := 0.0
	if p.stun > 0.0:
		p.stun -= dt
		rate = sin(t * 31.0) * p.turn
	else:
		if is_finite(inp.aim):
			rate = clampf(angle_difference(p.a, inp.aim) * 11.0, -p.turn, p.turn)
		else:
			rate = clampf(inp.turn, -1.0, 1.0) * p.turn
		push = clampf(inp.thrust, 0.0, 1.0)
	_tumble(p, rate, inp, dt)
	p.orbit_v = lerpf(p.orbit_v, rate, 1.0 - exp(-dt * (11.0 if inp.thrusters else 20.0)))      # spool: no instant turn
	p.a = wrapf(p.a + (p.orbit_v + p.spin) * dt, -PI, PI)
	p.bank = lerpf(p.bank, p.orbit_v / p.turn, 1.0 - exp(-dt * 7.0))
	var f := p.facing()
	if push > 0.05:
		var was := p.vel.length()
		p.vel += f * p.accel * push * (1.0 if p.fuel > 0.0 else 0.24) * dt
		p.vel = p.vel.limit_length(maxf(was, p.max_speed))       # the engine bends the course at top speed, but adds nothing
		p.fuel = maxf(0.0, p.fuel - p.burn * push * dt)
		if not inp.thrusters:
			var slip := p.vel - f * p.vel.dot(f)
			p.vel -= slip * (1.0 - exp(-dt * (0.90 + p.skill * 0.08)))   # Easy trims sideways drift
		p.quiet = 0.0
	else:
		p.vel *= pow(p.coast_drag, dt * 60.0)
	p.thrust = lerpf(p.thrust, push * (1.0 if p.fuel > 0.0 else 0.35), 1.0 - exp(-dt * 12.0))
	if p.fold_t > 0.0:
		p.fold_t -= dt
		_fold_hits(p)
	elif inp.fold and p.fold_cd <= 0.0 and p.stun <= 0.0 and p.fuel >= 2.0:
		_fold(p, inp.aim if is_finite(inp.aim) else p.a, inp.thrusters)
	var sp := p.vel.length()
	if sp > p.max_speed and p.fold_t <= 0.0:
		p.vel *= lerpf(1.0, p.max_speed / sp, 1.0 - exp(-dt * 1.6))
	p.pos = wrapped(p.pos + p.vel * dt)
	stats["top_speed"] = maxf(stats["top_speed"], sp)
	# systems
	if p.max_shield > 0.0:
		p.shield = minf(p.max_shield, p.shield + p.shield_rate * dt * (2.2 if t - p.hurt_at > 4.0 else 1.0))
	if p.repair > 0.0 and t - p.hurt_at > 5.0:
		p.hull = minf(p.max_hull, p.hull + p.repair * dt)
	p.trace_t = maxf(0.0, p.trace_t - dt)
	var hiding := p.cloak_chance > 0.0 and (p.quiet > 0.8 or p.trace_t > 0.0)
	p.veil = move_toward(p.veil, 1.0 if hiding else 0.0, dt * (1.4 if hiding else 4.0))
	if inp.fire:
		_fire_player(inp.assist)
	if inp.dart:
		_fire_dart()


## A knock leaves the ship turning. Steering against it catches it; the stabiliser helps.
func _tumble(p: Craft, rate: float, inp: PilotInput, dt: float) -> void:
	if p.spin == 0.0:
		return
	var catch := p.turn * (2.3 + p.skill * 0.10)
	if not inp.thrusters: catch *= 2.5
	elif not is_finite(inp.aim): catch *= clampf(-rate * signf(p.spin) / p.turn, 0.0, 1.0)
	p.spin = move_toward(p.spin, 0.0, catch * dt)
	p.spin *= exp(-dt * (0.45 if absf(p.spin) > 1.5 else 3.0))
	if absf(p.spin) < 0.05: p.spin = 0.0


## The player hits something solid. `n` points from it to the ship, `share` is how much of the
## blow the ship takes. Returns how fast they met, or 0 when they were already parting.
func bounce(n: Vector2, other: Vector2, share: float) -> float:
	var p := player
	var rel := p.vel - other
	var into := -rel.dot(n)
	if into <= 0.0:
		return 0.0
	p.vel += n * into * 1.82 * share
	if into > 50.0:
		var side := n.cross(rel)
		var way := signf(side) if absf(side) > 20.0 else (1.0 if rng.randf() < 0.5 else -1.0)
		p.spin = clampf(p.spin + way * (into * 0.014 + absf(side) * 0.006) * lerpf(0.5, 1.0, share), -SPIN_MOST, SPIN_MOST)
	return into


func _fold(p: Craft, heading: float, keep := true) -> void:
	p.a = heading
	p.orbit_v = 0.0
	var dir := p.facing()
	if keep:
		p.vel += dir * p.max_speed * 0.75                # a kick, not a new course: the drift stays
		p.spin *= 0.4
	else:
		p.vel = dir * (maxf(p.vel.dot(dir), p.max_speed * 0.6) + 300.0)
		p.spin = 0.0
	p.vel = p.vel.limit_length(p.max_speed * 1.75)
	p.fold_t = FOLD_TIME
	p.fold_cd = FOLD_COOLDOWN * float(perks.get("fold", 1.0))
	p.invuln = maxf(p.invuln, FOLD_TIME * 0.85)
	p.fuel = maxf(0.0, p.fuel - FOLD_FUEL)
	p.quiet = 0.0
	if p.cloak_chance > 0.0:
		p.trace_t = TRACE_TIME
		p.veil = 1.0
	stats["folds"] += 1
	tell("fold", {"pos": p.pos, "a": heading})


## With a ram fitted a fold crushes whatever it passes through.
func _fold_hits(p: Craft) -> void:
	if p.modules.get("defense", "") != "ram" and not perks.has("ram"):
		return
	for s in ships:
		if not s.dead and s.team != p.team and s.hit_at < t - 0.35 and dist(p.pos, s.pos) < p.r + s.r + 14.0 and PilotAI.is_hostile(self, s):
			hurt_ship(s, 46.0, p, s.pos)
			tell("crush", {"pos": s.pos})
	for h in hazards.duplicate():
		if h.kind in ["rock", "mine"] and dist(p.pos, h.pos) < p.r + h.r + 10.0:
			_break_hazard(h, true)


func _fire_player(assist: float) -> void:
	var p := player
	if p.cd > 0.0:
		return
	if p.jammed:
		p.cd = 0.25
		tell("dry")
		return
	var level := int(wallet["laser"])
	var prim := str(p.modules.get("primary", "pulse"))
	p.cd = p.fire_interval
	p.quiet = 0.0
	p.heat += p.heat_per_shot
	if p.heat >= 100.0:
		p.heat = 100.0
		p.jammed = true
		tell("jam")
	var speed := 480.0 + (mini(level, 5) - 1) * 60.0
	var aim := _assisted(p, p.a, speed, assist)
	var n := 1 if level <= 1 else (2 if level <= 3 else 3)
	if perks.has("fan"):
		n += 1
	var dmg := (p.damage + level * 2.0) * float(perks.get("power", 1.0)) / n * (1.0 if n == 1 else 1.12)
	for i in n:
		var k := i - (n - 1) * 0.5
		var ang := aim + (k * 0.045 if n > 2 else 0.0)
		if prim == "rapid":
			ang += rnd(-0.025, 0.025)
		var dir := Vector2.from_angle(ang)
		var b := SimThings.Shot.new()
		b.kind = {"heavy": "press", "rapid": "punch"}.get(prim, "staple")
		b.r = 8.0 if prim == "heavy" else 4.0
		b.pos = wrapped(p.pos + dir * (p.r + 6.0) + dir.orthogonal() * k * (10.0 if n > 1 else 0.0))
		b.vel = dir * speed + p.vel
		b.life = 1.45
		b.team = p.team
		b.owner = p
		b.from_player = true
		b.damage = dmg
		shots.append(b)
	p.vel -= p.facing() * (14.0 if prim == "heavy" else 3.0)
	stats["shots"] += 1
	tell("shot", {"pos": p.pos, "a": aim, "by": "player", "kind": prim, "n": n})


## Bends the aim a few degrees towards where a hostile will be. Used for touch and pads.
func _assisted(p: Craft, a: float, speed: float, cone: float) -> float:
	if cone <= 0.0:
		return a
	var best := cone
	var out := a
	for s in ships:
		if s.dead or not PilotAI.is_hostile(self, s):
			continue
		var d := to(p.pos, s.pos)
		var far := d.length()
		if far > 640.0:
			continue
		var lead := d + (s.vel - p.vel) * (far / speed)
		var off := absf(angle_difference(a, lead.angle()))
		var snug := atan2(s.r, far)
		if off - snug < best:
			best = off - snug
			out = lead.angle()
	return out


func _fire_dart() -> void:
	var p := player
	if p.missile_cd > 0.0:
		return
	if int(wallet["missiles"]) <= 0:
		p.missile_cd = 0.5
		tell("dry")
		note("Dart rack is empty. The Tinker sells more.", "dart", 2.0)
		return
	p.missile_cd = 0.8
	p.quiet = 0.0
	wallet["missiles"] = int(wallet["missiles"]) - 1
	if p.modules.get("secondary", "") == "emp":
		_pulse(p)
		return
	var best := INF
	var mark: Craft = null
	for s in ships:
		if not s.dead and PilotAI.is_hostile(self, s):
			var d := to(p.pos, s.pos)
			var score := d.length() * (1.0 + absf(angle_difference(p.a, d.angle())) * 0.6)
			if score < best and d.length() < 1100.0:
				best = score
				mark = s
	var b := SimThings.Shot.new()
	b.kind = "dart"
	b.r = 7.0
	b.pos = wrapped(p.pos + p.facing() * (p.r + 8.0))
	b.vel = p.facing() * 240.0 + p.vel * 0.6
	b.life = 3.6
	b.team = p.team
	b.owner = p
	b.from_player = true
	b.damage = 45.0 * p.missile_damage * float(perks.get("darts", 1.0))
	b.target = mark
	shots.append(b)
	tell("shot", {"pos": p.pos, "a": p.a, "by": "player", "kind": "dart", "n": 1})


func _pulse(p: Craft) -> void:
	const REACH := 270.0
	tell("pulse", {"pos": p.pos, "r": REACH})
	for b in shots:
		if not b.from_player and dist(p.pos, b.pos) < REACH:
			b.life = 0.0
	for s in ships:
		if not s.dead and dist(p.pos, s.pos) < REACH and PilotAI.is_hostile(self, s):
			s.stun = maxf(s.stun, 1.0 if s.boss != "" else 2.2)
			s.beam_state = "idle"
			hurt_ship(s, 12.0 * p.missile_damage, p, s.pos)
	beams = beams.filter(func(bm: SimThings.Beam) -> bool: return bm.owner == null or bm.owner.stun <= 0.0)


## Bosses, clips and sentries were tuned on their own; only the crews hit harder.
func _bite(by: Craft) -> float:
	return BITE if by and by.boss == "" and by.mind != "clip" else 1.0


func hurt_player(amount: float, from := Vector2.INF, what := "") -> void:
	var p := player
	if p.invuln > 0.0 or p.dead or over or leaving > 0.0:
		return
	if p.veil > 0.6 and rng.randf() < p.cloak_chance * (2.0 if p.trace_t > 0.0 else 1.0):
		tell("fade", {"pos": p.pos})
		return
	var left := amount
	if p.shield > 0.0:
		var soaked := minf(p.shield, left * 0.85)
		p.shield -= soaked
		left -= soaked
		tell("shield", {"pos": p.pos, "from": from, "broke": p.shield <= 0.01})
	p.hull -= left
	p.hurt_at = t
	p.hit_at = t
	stats["damage"] += amount
	tell("hurt", {"n": amount, "hull": left, "from": from, "what": what})
	if p.hull <= 0.0:
		p.hull = 0.0
		p.dead = true
		p.vel *= 0.4
		tell("boom", {"id": p.id, "pos": p.pos, "vel": p.vel, "color": p.color, "size": 1.6, "player": true})
		fail("Your ship was torn apart.")


# ------------------------------------------------------------------ damage to others

func hurt_ship(s: Craft, amount: float, by: Craft, at: Vector2) -> void:
	if s.dead:
		return
	var mine := by != null and by.is_player
	if s.shielded:
		tell("guard", {"id": s.id, "pos": at})
		return
	s.hull -= amount
	s.hit_at = t
	if mine:
		stats["hits"] += 1
	tell("hit", {"id": s.id, "pos": at, "color": s.color, "n": amount, "mine": mine})
	if by != null and by != s:
		PilotAI.provoke(self, s, by)
	if s.hull <= 0.0:
		wreck(s, by)


func wreck(s: Craft, by: Craft) -> void:
	if s.dead:
		return
	s.dead = true
	var mine := by != null and (by.is_player or by.mind == "escort")
	if s.cargo:
		_drop_cargo(s)
	tell("boom", {"id": s.id, "pos": s.pos, "vel": s.vel, "color": s.color, "size": s.scale * (2.6 if s.boss != "" else 1.0), "mine": mine, "boss": s.boss})
	if s.mind != "clip" and s.boss == "":
		if rng.randf() < 0.5:
			say(s, "down")
	if mine and s.team != "Clips":
		stats["kills"] += 1
		var bounty := 0 if s.boss != "" else 8 + threat * 3
		if s.champion:
			bounty *= 2
		var n := clampi(bounty / 6, 1, 5) if bounty > 0 else 0
		for i in n:
			add_pickup("star", s.pos, float(bounty) / n, Vector2.from_angle(rnd(0, TAU)) * rnd(60, 150) + s.vel * 0.4)
		if s.team == "Registry":
			crime("Assault on a Registry officer", 40)
		elif s.boss == "" and not s.team in ["Rivals"]:
			shift_relation(s.team, -10.0 if not s.angry or not s.team in RAIDERS else -4.0)
			for team in Book.factions():
				if team != s.team and float(Book.factions()[team]["bias"].get(s.team, 0)) <= -35.0:
					shift_relation(team, 2.0)
	if s.team != "Clips" and s.boss == "":
		var roll := rng.randf()
		var what := "" 
		if roll < 0.20: what = "fuel"
		elif roll < 0.34: what = "tape"
		elif roll < 0.44: what = "darts"
		elif roll < 0.50 and mine: what = str(pick(["alloy", "circuits"]))
		if player.fuel < player.max_fuel * 0.25 and what == "":
			what = "fuel"
		if what != "":
			add_pickup(what, s.pos, {"fuel": 30.0, "tape": 22.0, "darts": 2.0}.get(what, 1.0), Vector2.from_angle(rnd(0, TAU)) * 40.0, 60.0)
	mission.on_wreck(s, mine)


func _drop_cargo(s: Craft) -> void:
	var f := s.cargo
	s.cargo = null
	f.carrier = null
	f.pos = s.pos
	f.vel = s.vel * 0.35 + Vector2(rnd(-20, 20), rnd(-20, 20))
	f.drift_t = rnd(0.4, 1.1)
	f.safe_until = t + 2.5
	tell("drop", {"id": f.id, "pos": f.pos})


func crime(what: String, points: int) -> void:
	wallet["warrant"] = int(wallet["warrant"]) + points
	stats["crimes"] += 1
	tell("crime", {"text": what, "warrant": wallet["warrant"]})
	note("%s. Warrant level %d." % [what, wallet["warrant"]], "law", 4.0)


# ------------------------------------------------------------------ projectiles

func npc_fire(s: Craft, at: Vector2, style := "") -> bool:
	if s.cd > 0.0 or s.stun > 0.0:
		return false
	var d := to(s.pos, at)
	var f: Dictionary = Book.factions().get(s.team, {}).get("fire", {"n": 1, "spread": 0, "speed": 1.0, "dmg": 1.0, "shot": "scrap"})
	var n := int(f["n"])
	var raw := s.damage
	var speed := 430.0 * float(f["speed"])
	var look := str(f["shot"])
	var wait := rnd(1.25, 2.05)
	match style:
		"clip":
			wait = rnd(1.7, 2.5)
			n = 1
			look = "needle"
		"burst":
			wait = 0.10
	s.cd = wait / minf(1.0, s.cycle)
	for i in n:
		var ang := d.angle() + deg_to_rad(float(f["spread"])) * (i - (n - 1) * 0.5) + rnd(-0.02, 0.02)
		var b := SimThings.Shot.new()
		b.kind = look
		b.r = 7.0 if look == "lantern" else 4.0
		b.color = s.color
		b.pos = wrapped(s.pos + Vector2.from_angle(ang) * (s.r + 4.0))
		b.vel = Vector2.from_angle(ang) * speed + s.vel * 0.25
		b.life = 1.8 / maxf(0.7, float(f["speed"]))
		b.team = s.team
		b.owner = s
		b.damage = raw * float(f["dmg"]) * difficulty * (1.0 if n == 1 else 1.0)
		shots.append(b)
	tell("shot", {"pos": s.pos, "a": d.angle(), "by": s.team, "kind": look, "n": n})
	return true


func add_shot(owner: Craft, look: String, from: Vector2, vel: Vector2, damage: float, life: float, r := 6.0, color := Color.WHITE) -> SimThings.Shot:
	var b := SimThings.Shot.new()
	b.kind = look
	b.pos = wrapped(from)
	b.vel = vel
	b.damage = damage * difficulty
	b.life = life
	b.r = r
	b.color = color
	b.owner = owner
	b.team = owner.team if owner else "Hazard"
	shots.append(b)
	return b


func _move_shots(dt: float) -> void:
	for b in shots:
		b.life -= dt
		b.age += dt
		if b.life <= 0.0:
			if b.kind == "dart":
				_burst(b, 0.6)
			continue
		if b.kind == "dart":
			_steer_dart(b, dt)
		b.pos = wrapped(b.pos + b.vel * dt)
		if b.team != player.team and not player.dead and dist(b.pos, player.pos) < player.r + b.r:
			if player.fold_t > 0.0:
				continue
			hurt_player(b.damage * _bite(b.owner), b.pos - b.vel * 0.05, b.kind)
			if b.kind == "glob":
				add_hazard("cloud", b.pos, 34.0).life = 6.0
			b.life = 0.0
			continue
		var hit := false
		for s in ships:
			if s.dead or s == b.owner or s.team == b.team or (b.from_player and s.mind == "escort"):
				continue
			var d := to(b.pos, s.pos)
			var reach := s.r + b.r
			if absf(d.x) > reach or absf(d.y) > reach or d.length_squared() > reach * reach:
				continue
			hurt_ship(s, b.damage, b.owner, b.pos)
			hit = true
			break
		if not hit and b.from_player:
			hit = _shot_file(b)
		if not hit and b.team != "Hazard":
			hit = _shot_hazard(b)
		if hit:
			b.life = 0.0
			if b.kind in ["dart", "press"]:
				_burst(b, 0.5 if b.kind == "dart" else 0.35)
	shots = shots.filter(func(x: SimThings.Shot) -> bool: return x.life > 0.0)


func _steer_dart(b: SimThings.Shot, dt: float) -> void:
	if b.target and (b.target.dead or not PilotAI.is_hostile(self, b.target)):
		b.target = null
	var sp := minf(b.vel.length() + 420.0 * dt, 470.0)
	var a := b.vel.angle()
	if b.target:
		var d := to(b.pos, b.target.pos)
		var lead := d + b.target.vel * minf(0.5, d.length() / 470.0)
		a = rotate_toward(a, lead.angle(), dt * 4.2)
	b.vel = Vector2.from_angle(a) * sp


## Splash damage for darts and press shots.
func _burst(b: SimThings.Shot, share: float) -> void:
	var reach := 74.0 if b.kind == "dart" else 48.0
	tell("burst", {"pos": b.pos, "r": reach, "kind": b.kind})
	for s in ships:
		if not s.dead and s.team != b.team and s.hit_at < t and dist(b.pos, s.pos) < reach + s.r and PilotAI.is_hostile(self, s):
			hurt_ship(s, b.damage * share, b.owner, s.pos)


func _shot_file(b: SimThings.Shot) -> bool:
	for f in files:
		if f.carrier or f.safe_until > t or dist(b.pos, f.pos) >= f.r + b.r:
			continue
		f.hit_at = t
		if f.blotted:
			f.blot_hp -= b.damage
			tell("blot", {"id": f.id, "pos": b.pos})
			if f.blot_hp <= 0.0:
				clean_file(f)
			return true
		f.hp -= b.damage
		tell("scratch", {"id": f.id, "pos": b.pos})
		if not _warned_file:
			_warned_file = true
			note("Careful: that file is clean. Destroying it is a crime.", "law", 3.5)
		if f.hp <= 0.0:
			files.erase(f)
			stats["burned"] += 1
			tell("shred", {"id": f.id, "pos": f.pos})
			crime("Destroyed %s" % f.get_meta("name"), 20)
			mission.on_file_gone(f, "burned")
		return true
	return false


func clean_file(f: LooseFile) -> void:
	f.blotted = false
	f.hp = 25.0
	f.safe_until = t + 1.4
	tell("clean", {"id": f.id, "pos": f.pos})


func _shot_hazard(b: SimThings.Shot) -> bool:
	for h: SimThings.Hazard in solid_near(b.pos, b.r):
		if dist(b.pos, h.pos) >= h.r + b.r:
			continue
		h.hp -= b.damage
		h.hit_at = t
		tell("chip", {"id": h.id, "pos": b.pos, "kind": h.kind})
		if h.kind == "rock":
			h.vel += b.vel.normalized() * 6.0
		if h.hp <= 0.0:
			_break_hazard(h, b.from_player)
		return true
	return false


func _break_hazard(h: SimThings.Hazard, mine: bool) -> void:
	hazards.erase(h)
	tell("crack", {"id": h.id, "pos": h.pos, "kind": h.kind, "r": h.r})
	match h.kind:
		"rock":
			if h.r > 27.0:
				for i in 2:
					var a := rnd(0, TAU) if i == 0 else 0.0
					var c := add_hazard("rock", h.pos + Vector2.from_angle(h.a + i * PI) * h.r * 0.5, h.r * 0.58)
					c.vel = h.vel * 0.5 + Vector2.from_angle(h.a + i * PI + a * 0.05) * rnd(34, 70)
					c.a = h.a + i
			elif mine and rng.randf() < 0.4:
				add_pickup(["star", "star", "fuel", "alloy"][rng.randi() % 4], h.pos, 4.0, Vector2.ZERO, 40.0).amount = 4.0
		"mine":
			_mine_blast(h)
		"sentry":
			if mine:
				for i in 2:
					add_pickup("star", h.pos, 4.0, Vector2.from_angle(rnd(0, TAU)) * 80.0)


func _mine_blast(h: SimThings.Hazard) -> void:
	const REACH := 96.0
	tell("burst", {"pos": h.pos, "r": REACH, "kind": "mine"})
	if dist(h.pos, player.pos) < REACH + player.r:
		hurt_player(12.0 + threat * 2.0, h.pos, "mine")
		player.vel += to(h.pos, player.pos).normalized() * 320.0
		player.spin = clampf(player.spin + (6.0 if rng.randf() < 0.5 else -6.0), -SPIN_MOST, SPIN_MOST)
	for s in ships:
		if not s.dead and dist(h.pos, s.pos) < REACH + s.r:
			hurt_ship(s, 30.0, null, s.pos)


# ------------------------------------------------------------------ beams

func fire_beam(s: Craft, mark: Craft) -> void:
	var life := 1.6 + rnd(0.15, 0.45)
	s.cd = 2.0 / s.cycle
	s.beam_state = "firing"
	s.beam_t = life
	var bm := SimThings.Beam.new()
	bm.owner = s
	bm.team = s.team
	bm.life = life
	bm.damage = s.damage * 3.25 * difficulty
	bm.a = s.pos
	bm.b = s.pos + s.facing() * bm.length
	beams.append(bm)
	tell("beam", {"id": s.id, "pos": s.pos})
	if not mark.is_player:
		PilotAI.provoke(self, mark, s)


func _on_ray(p: Vector2, bm: SimThings.Beam) -> float:
	var o := bm.owner.pos
	var d := to(o, p)
	var dir := bm.owner.facing()
	var k := clampf(d.dot(dir), 0.0, bm.length)
	return (d - dir * k).length()


func _move_beams(dt: float) -> void:
	for bm in beams:
		bm.life -= dt
		if bm.owner == null or bm.owner.dead or bm.owner.stun > 0.0:
			bm.life = 0.0
			continue
		bm.a = bm.owner.pos
		bm.b = bm.a + bm.owner.facing() * bm.length
		if bm.team != player.team and not player.dead and _on_ray(player.pos, bm) < bm.width + player.r * 0.45:
			hurt_player(bm.damage * _bite(bm.owner) * dt, bm.a, "beam")
		for s in ships:
			if not s.dead and s != bm.owner and s.team != bm.team and _on_ray(s.pos, bm) < bm.width + s.r * 0.45:
				s.hull -= bm.damage * dt
				s.hit_at = t
				if s.hull <= 0.0:
					wreck(s, bm.owner)
	beams = beams.filter(func(x: SimThings.Beam) -> bool: return x.life > 0.0)


# ------------------------------------------------------------------ loose things

func _move_files(dt: float) -> void:
	for i in range(files.size() - 1, -1, -1):
		var f := files[i]
		f.spin += dt * 0.45
		if f.carrier:
			if f.carrier.dead:
				f.carrier = null
			else:
				f.pos = f.carrier.pos
				continue
		f.drift_t -= dt
		if f.drift_t <= 0.0:
			f.vel = Vector2.from_angle(f.vel.angle() + rnd(-1.2, 1.2)) * clampf(f.vel.length() + rnd(-3, 3), 7, 20)
			f.drift_t = rnd(1.5, 3.5)
		var reach := player.r + f.r + player.pickup * float(perks.get("magnet", 1.0))
		var d := to(f.pos, player.pos)
		if not player.dead and d.length() < reach * 1.9 and not f.blotted:
			f.vel += d.normalized() * 260.0 * dt      # a nudge towards the scoop
		f.pos = wrapped(f.pos + f.vel * dt)
		if f.blotted:
			f.spread_t -= dt
			if f.spread_t <= 0.0:
				f.spread_t = rnd(18.0, 32.0)
				_spread_blot(f)
		if not player.dead and d.length() < reach:
			files.remove_at(i)
			_take_file(f)


func _spread_blot(from: LooseFile) -> void:
	for f in files:
		if f != from and not f.blotted and f.carrier == null and dist(f.pos, from.pos) < 260.0:
			f.blotted = true
			f.blot_hp = 18.0
			tell("spread", {"pos": f.pos, "from": from.pos})
			return


func _take_file(f: LooseFile) -> void:
	stats["files"] += 1
	var name := str(f.get_meta("name"))
	if f.blotted:
		player.vel += Vector2(rnd(-150, 150), rnd(-150, 150))
		player.spin = clampf(player.spin + (7.0 if rng.randf() < 0.5 else -7.0), -SPIN_MOST, SPIN_MOST)
		tell("file", {"pos": f.pos, "kind": f.kind, "value": 0, "blotted": true, "name": name})
		note("%s was blotted! It sent you spinning." % name, "blot", 3.0)
	else:
		var got := roundi(f.value * player.salvage)
		earn(got, "files")
		tell("file", {"pos": f.pos, "kind": f.kind, "value": got, "blotted": false, "name": name})
	mission.on_file_gone(f, "saved")


func _move_pickups(dt: float) -> void:
	var p := player
	for i in range(pickups.size() - 1, -1, -1):
		var c := pickups[i]
		c.spin += dt
		c.life -= dt
		if c.life <= 0.0:
			tell("fizzle", {"pos": c.pos})
			pickups.remove_at(i)
			continue
		var d := to(c.pos, p.pos)
		var far := d.length()
		var reach := p.r + c.r + p.pickup * float(perks.get("magnet", 1.0)) * (1.0 if c.kind in ["star", "disk"] else 0.6)
		var pull := reach * (3.4 if c.kind in ["star", "disk"] else 1.8)
		c.vel *= exp(-dt * 1.7)
		if not p.dead and far < pull:
			c.vel += d / maxf(1.0, far) * 900.0 * dt * (1.0 - far / pull * 0.6)
		c.pos = wrapped(c.pos + c.vel * dt)
		if not p.dead and far < reach:
			pickups.remove_at(i)
			_take_pickup(c)


func _take_pickup(c: SimThings.Pickup) -> void:
	var p := player
	match c.kind:
		"star": earn(roundi(c.amount), "bounty")
		"fuel": p.fuel = minf(p.max_fuel, p.fuel + c.amount)
		"tape": p.hull = minf(p.max_hull, p.hull + c.amount)
		"darts": wallet["missiles"] = int(wallet["missiles"]) + int(c.amount)
		"alloy", "circuits", "data": earn_salvage(c.kind)
		"disk": mission.on_disk()
	tell("pickup", {"kind": c.kind, "pos": c.pos, "amount": c.amount})


func _move_hazards(dt: float) -> void:
	var p := player
	for h in hazards.duplicate():
		h.cd -= dt
		h.bump = maxf(0.0, h.bump - dt)
		h.life -= dt
		if h.life <= 0.0:
			hazards.erase(h)
			tell("gone", {"id": h.id})
			continue
		var d := to(h.pos, p.pos)
		var far := d.length()
		match h.kind:
			"sentry":
				if far < 520.0 and not p.dead and p.veil < 0.6:
					h.a = rotate_toward(h.a, d.angle(), dt * 2.2)
					if h.cd <= 0.0 and far < 500.0 and absf(angle_difference(h.a, d.angle())) < 0.25:
						h.cd = 1.2
						add_shot(null, "sentry", h.pos + Vector2.from_angle(h.a) * 26.0, Vector2.from_angle(h.a + rnd(-0.05, 0.05)) * 310.0, 4.0 + threat * 0.7, 2.0, 4.0, Color("#ff6b57"))
						tell("shot", {"pos": h.pos, "a": h.a, "by": "sentry", "kind": "sentry", "n": 1, "id": h.id})
				else:
					h.a += dt * 0.5
			"cloud":
				h.a += dt * 0.3
				h.pos = wrapped(h.pos + h.vel * dt)
				if far < h.r + p.r and p.fold_t <= 0.0 and not p.dead:
					p.fuel = maxf(0.0, p.fuel - 10.0 * dt)
					p.a += rnd(-1, 1) * dt * 7.0
					p.vel *= exp(-dt * 0.8)
					if h.cd <= 0.0:
						h.cd = 2.5
						tell("ink", {"pos": p.pos})
						note("Ink cloud: fuel is draining!", "blot", 1.8)
			"rock":
				h.a += h.spin * dt
				if h.vel.length() > 60.0: h.vel *= exp(-dt * 0.4)
				h.pos = wrapped(h.pos + h.vel * dt)
				if far < h.r + p.r and not p.dead and p.fold_t <= 0.0:
					var n := d / far if far > 0.1 else Vector2.RIGHT
					var share: float = h.r * h.r * 1.6 / (h.r * h.r * 1.6 + p.r * p.r)
					var into := bounce(n, h.vel, share)
					h.vel -= n * into * 1.82 * (1.0 - share)
					h.spin = clampf(h.spin + into * rnd(-0.006, 0.006), -4.0, 4.0)
					p.pos = wrapped(h.pos + n * (h.r + p.r + 0.5))
					if into > 25.0 and h.bump <= 0.0:
						h.bump = 0.35
						hurt_player((8.0 + threat * 2.0) * clampf(into / 480.0, 0.10, 1.2), h.pos, "rock")
						tell("bump", {"pos": h.pos + n * h.r, "n": into})
			"bumper":
				h.a += h.spin * dt
				if far < h.r + p.r and not p.dead and p.fold_t <= 0.0:
					var n := d / far if far > 0.1 else Vector2.RIGHT
					var into := bounce(n, Vector2.ZERO, 1.0)
					p.pos = wrapped(h.pos + n * (h.r + p.r + 0.5))
					p.vel = (p.vel + n * 240.0).limit_length(p.max_speed * 1.6)       # gives back more than it got
					h.bump = 0.4
					tell("boing", {"id": h.id, "pos": h.pos + n * h.r, "n": into})
			"mine":
				h.a += h.spin * dt
				h.pos = wrapped(h.pos + h.vel * dt)
				var armed := far < 105.0 and p.fold_t <= 0.0 and not p.dead
				if armed:
					if h.cd > 0.6 or h.bump <= 0.0 and h.cd <= 0.0:
						h.cd = 0.6
						tell("tick", {"id": h.id, "pos": h.pos})
					h.bump = 0.2
					h.cd -= dt
					if h.cd <= dt:
						_break_hazard(h, false)
				elif h.cd < 1.0:
					h.cd = 1.0


# ------------------------------------------------------------------ discoveries

func _touch_discoveries() -> void:
	for m in markers:
		if not m.kind in ["cache", "lost", "vendor", "quarantine"] or m.done:
			continue
		m.angle += TICK
		if dist(m.pos, player.pos) < m.r + player.r + 12.0 and not player.dead:
			m.done = true
			_discover(m)
			return


func _discover(m: SimThings.Marker) -> void:
	wallet["discoveries"] = int(wallet.get("discoveries", 0)) + 1
	match m.kind:
		"cache":
			var what := str(pick(["alloy", "circuits"]))
			earn(18 + threat * 5)
			earn_salvage(what)
			note("Supply cache: +%d credits, +1 %s." % [18 + threat * 5, what], "box", 4.0)
			tell("found", {"pos": m.pos, "kind": m.kind})
		"lost":
			earn(12)
			earn_salvage("data")
			note("Lost archive restored: +12 credits, +1 data.", "box", 4.0)
			tell("found", {"pos": m.pos, "kind": m.kind})
		"vendor":
			ask("vendor", {"options": [
				{"id": "repair", "label": "Patch the hull", "detail": "+55 hull", "cost": 25},
				{"id": "trade", "label": "Trade 1 data for 2 circuits", "detail": "", "cost": 0},
				{"id": "darts", "label": "Three paper darts", "detail": "+3 darts", "cost": 22},
				{"id": "leave", "label": "No, thank you", "detail": "", "cost": 0}]})
		"quarantine":
			ask("quarantine", {"options": [
				{"id": "purge", "label": "Purge it", "detail": "Costs 18 fuel. Yields 1 data, 1 circuit, 10 credits.", "cost": 0},
				{"id": "leave", "label": "Leave it sealed", "detail": "", "cost": 0}]})


func _vendor(id: String) -> bool:
	match id:
		"repair":
			if not spend(25): return false
			player.hull = minf(player.max_hull, player.hull + 55.0)
			note("Temporary hull patch fitted.", "wrench")
		"trade":
			if int(wallet["salvage"]["data"]) < 1:
				tell("deny")
				return false
			wallet["salvage"]["data"] = int(wallet["salvage"]["data"]) - 1
			earn_salvage("circuits", 2)
			note("Traded 1 data for 2 circuits.", "box")
		"darts":
			if not spend(22): return false
			wallet["missiles"] = int(wallet["missiles"]) + 3
			note("Three darts loaded.", "dart")
	return true


func _quarantine(id: String) -> bool:
	if id == "purge":
		player.fuel = maxf(0.0, player.fuel - 18.0)
		earn(10)
		earn_salvage("data")
		earn_salvage("circuits")
		note("Sample purged: +1 data, +1 circuit, +10 credits.", "box", 4.0)
		tell("found", {"pos": player.pos, "kind": "quarantine"})
	return true


func spend(cost: int) -> bool:
	if int(wallet["credits"]) < cost:
		tell("deny")
		return false
	wallet["credits"] = int(wallet["credits"]) - cost
	tally["spent"] += cost
	return true


# ------------------------------------------------------------------ the Tinker (field shop)

func shop() -> Array:
	var p := player
	return [
		{"id": "fuel", "icon": "fuel", "label": "Fill the tank", "detail": "%d%% full" % roundi(p.fuel / p.max_fuel * 100.0), "cost": ceili((p.max_fuel - p.fuel) * 0.18)},
		{"id": "hull", "icon": "wrench", "label": "Repair the hull", "detail": "%d%% intact" % roundi(p.health() * 100.0), "cost": ceili((p.max_hull - p.hull) * 0.35)},
		{"id": "darts", "icon": "dart", "label": "Three paper darts", "detail": "%d aboard" % int(wallet["missiles"]), "cost": 30},
		{"id": "laser", "icon": "gun", "label": "Gun level %d" % (int(wallet["laser"]) + 1), "detail": "+2 damage, faster shots", "cost": 80 * int(wallet["laser"])},
		{"id": "armor", "icon": "shield", "label": "Armour level %d" % (int(wallet["armor"]) + 1), "detail": "+12 hull", "cost": 90 * int(wallet["armor"])},
		{"id": "warrant", "icon": "law", "label": "Settle the warrant", "detail": "Level %d" % int(wallet["warrant"]), "cost": int(wallet["warrant"]) * 2}]


func buy(id: String) -> bool:
	for o in shop():
		if o["id"] != id:
			continue
		if int(o["cost"]) <= 0 or not spend(int(o["cost"])):
			if int(o["cost"]) <= 0:
				tell("deny")
			return false
		match id:
			"fuel": player.fuel = player.max_fuel
			"hull": player.hull = player.max_hull
			"darts": wallet["missiles"] = int(wallet["missiles"]) + 3
			"laser": wallet["laser"] = int(wallet["laser"]) + 1
			"armor":
				wallet["armor"] = int(wallet["armor"]) + 1
				player.max_hull += 12.0
				player.hull += 12.0
			"warrant": wallet["warrant"] = 0
		tell("bought", {"id": id})
		return true
	return false


# ------------------------------------------------------------------ law and traffic

func _law(dt: float) -> void:
	if int(wallet["warrant"]) < 20 or kind in ["boss", "endless"]:
		return
	for s in ships:
		if s.team == "Registry" and not s.dead:
			return
	_say_t = 0.0
	var at := player.pos + Vector2.from_angle(rnd(0, TAU)) * 430.0
	var s := spawn_npc("police", "Registry", at, true)
	s.max_hull = 120.0 + threat * 12.0
	s.hull = s.max_hull
	s.a = to(s.pos, player.pos).angle()
	say(s, "warn", true)
	note("Cut thrust and hold your fire to submit, or run.", "law", 5.0)


func _traffic(dt: float) -> void:
	if kind in ["boss", "endless", "duel"]:
		return
	_arrive_t -= dt
	if _arrive_t <= 0.0:
		_arrive_t = rnd(24.0, 40.0) - threat * 1.5
		var crowd := 0
		for s in ships:
			if s.mind != "clip" and s.mind != "escort":
				crowd += 1
		if crowd < 5 + threat:
			var s := spawn_traffic(true)
			if s.angry and rng.randf() < 0.45:
				spawn_npc("grunt", s.team, s.pos + Vector2(60, 40), true)
	# Someone who likes you turns up when things go badly, once per sector.
	if not _helped and player.health() < 0.38 and not player.dead and t > 12.0:
		var threatened := false
		for s in ships:
			if PilotAI.is_hostile(self, s) and dist(s.pos, player.pos) < 700.0:
				threatened = true
				break
		if threatened:
			var friend := player.team
			var warmth := 45.0
			for team in wallet["relations"]:
				if team != "Registry" and team != player.team and relation(team) > warmth:
					warmth = relation(team)
					friend = team
			_helped = true
			var s := spawn_npc("hunter", friend, player.pos + Vector2.from_angle(rnd(0, TAU)) * 380.0, true)
			s.mind = "escort"
			s.angry = false
			s.team = friend
			s.set_meta("until", t + 45.0)
			say(s, "help", true)


## Breaks reference cycles so a finished sector is really freed.
func dispose() -> void:
	if mission:
		mission.sim = null
		mission.dispose()
		mission = null
	for s in ships + ([player] as Array[Craft]):
		if s:
			s.grudge = null
			s.target = null
			s.beam_mark = null
			s.cargo = null
			s.guard = null
	for f in files:
		f.carrier = null
	for b in shots:
		b.owner = null
		b.target = null
	for bm in beams:
		bm.owner = null
	ships.clear()
	files.clear()
	shots.clear()
	beams.clear()
	hazards.clear()
	pickups.clear()
	markers.clear()
	player = null
