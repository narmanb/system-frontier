extends SceneTree
## Rules that must not break: engineering formula, saves, campaign bookkeeping, world simulation.
##   godot --headless --path . --script res://tests/unit.gd [-- --only=saves]

const Playtest := preload("res://tests/playtest.gd")

var _name := ""
var _checks := 0
var _bad := 0


func _init() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.trim_prefix("--only=")
	Vault.folder = "user://unit_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Vault.folder)
	seed(77)
	for m in get_script().get_script_method_list():
		var id := str(m["name"])
		if id.begins_with("test_") and (only == "" or id.contains(only)):
			_name = id.trim_prefix("test_")
			var before := _bad
			var n := _checks
			call(id)
			print("%-26s %4d checks  %s" % [_name, _checks - n, "ok" if _bad == before else "FAILED"])
	for f in DirAccess.get_files_at(Vault.folder): DirAccess.remove_absolute(Vault.folder.path_join(f))
	DirAccess.remove_absolute(Vault.folder)
	print("UNIT %s: %d checks, %d failed" % ["OK" if _bad == 0 else "FAILED", _checks, _bad])
	quit(1 if _bad > 0 else 0)


func check(ok: bool, text: String) -> void:
	_checks += 1
	if not ok:
		_bad += 1
		print("  FAIL %s: %s" % [_name, text])


func near(a: float, b: float, text: String, slack := 1e-6) -> void:
	check(absf(a - b) <= slack * maxf(1.0, absf(b)), "%s: %s is not %s" % [text, a, b])


func _wipe() -> void:
	for f in DirAccess.get_files_at(Vault.folder): DirAccess.remove_absolute(Vault.folder.path_join(f))


func _camp(drive := "SYSTEM", team := "Menders") -> Dictionary:
	return Campaign.create({"pilot": "Ada", "team": team, "drive": drive, "seed": 12, "ship": Campaign.ship_spec("red_falcon")})


func _result(won := true) -> Dictionary:
	return {"won": won, "abandoned": false, "reason": "", "kind": "normal", "wallet": {}, "time": 80.0, "files_total": 4, "disk": false, "bonus": 0, "placed": 0, "health": 0.9,
		"tally": {"files": 40, "bounty": 22, "found": 5, "bonus": 0, "salvage": {"alloy": 1, "circuits": 0, "data": 0}, "spent": 30},
		"stats": {"kills": 2, "shots": 40, "hits": 20, "files": 4, "lost": 0, "burned": 0, "damage": 4.0, "crimes": 0, "folds": 1, "helped": 0, "top_speed": 300.0}}


func _put(name_: String, text: String) -> void:
	var f := FileAccess.open(Vault.folder.path_join(name_), FileAccess.WRITE)
	f.store_string(text)
	f.close()


# ------------------------------------------------------------------ engineering

## 31 ships computed by the original game's formula must give the same numbers here.
func test_formula_matches_original() -> void:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/engineering_reference.json"))
	check(ref["cases"].size() == 31, "31 reference ships")
	for c in ref["cases"]:
		var comps := {}
		for id in c["components"]: comps[id] = true
		var rare := {}
		for id in c["rare"]: rare[id] = true
		var p := Blueprint.compute({"stats": c["stats"], "modules": c["modules"], "side": int(c["side"])}, {}, comps, rare)
		for k in c["expected"]:
			near(float(p[k]), float(c["expected"][k]), "%s %s" % [c["name"], k])


func test_upgrades_help() -> void:
	var spec := Campaign.ship_spec("red_falcon")
	var plain := Blueprint.compute(spec)
	for q in [["acceleration", "accel", 1], ["speed", "max_speed", 1], ["turn", "turn", 1], ["hull", "max_hull", 1], ["tank", "max_fuel", 1], ["economy", "burn", -1], ["power", "damage", 1], ["cooling", "cooling", 1]]:
		var p := Blueprint.compute(spec, {q[0]: 3})
		check((float(p[q[1]]) - float(plain[q[1]])) * q[2] > 0.0, "%s should improve %s" % [q[0], q[1]])
	for id in Book.engineering()["components"]:
		check(Blueprint.compute(spec, {}, {id: true}) != plain, "component %s changes something" % id)
	for id in Book.engineering()["rare"]:
		check(Blueprint.compute(spec, {}, {}, {id: true}) != plain, "relic %s changes something" % id)


# ------------------------------------------------------------------ campaign

func test_every_campaign_can_be_finished() -> void:
	for drive in Book.campaign()["drives"]:
		var c := _camp(drive)
		check(c["dirs"].size() == Campaign.SECTORS, "%s has twelve sectors" % drive)
		check(c["dirs"][11]["kind"] == "boss" and Campaign.locked(c, 11), "%s ends with a locked boss" % drive)
		var waiting := 0
		for d in c["dirs"]: waiting += int(d["disk"] == "waiting")
		check(waiting >= Campaign.DISKS_NEEDED, "%s holds enough Master Disks" % drive)
		var guard := 0
		while not c["finished"] and guard < 40:
			guard += 1
			var i := Campaign.suggested(c)
			check(i >= 0, "%s always suggests a sector" % drive)
			var r := _result()
			r["wallet"] = c["wallet"].duplicate(true)
			r["disk"] = c["dirs"][i]["disk"] == "waiting"
			Campaign.settle(c, i, r)
		check(c["finished"] and guard == 12, "%s finished in %d sorties" % [drive, guard])


func test_disk_left_behind_stays() -> void:
	var c := _camp()
	for i in 11:
		var r := _result()
		r["wallet"] = c["wallet"].duplicate(true)
		Campaign.settle(c, i, r)
	check(Campaign.locked(c, 11), "no disks, no boss")
	var i := Campaign.suggested(c)
	check(c["dirs"][i]["disk"] == "waiting" and c["dirs"][i]["cleared"], "suggests going back for a disk")
	check(Campaign.sortie(c, i)["disk"], "the disk is still in the sector")


func test_pay_slip_adds_up() -> void:
	var c := _camp()
	c["wallet"]["credits"] = 100
	var r := _result()
	r["wallet"] = c["wallet"].duplicate(true)
	r["wallet"]["credits"] = 100 + 40 + 22 + 5 - 30
	var rep := Campaign.settle(c, 0, r)
	var sum := 0
	for l in rep["lines"]: sum += int(l[3])
	check(int(rep["after"]) - int(rep["before"]) == sum, "lines %d, wallet %d" % [sum, int(rep["after"]) - int(rep["before"])])
	check(c["dirs"][0]["cleared"] and int(c["dirs"][0]["grade"]) == 3, "a clean fast flight gets an S")
	var again := _result()
	again["wallet"] = c["wallet"].duplicate(true)
	var rep2 := Campaign.settle(c, 0, again)
	check(not rep2["first"] and rep2["salvage"]["circuits"] == 0, "a patrol pays no sector salvage")
	for l in rep2["lines"]: check(l[0] != "trophy", "a grade pays once")


func test_losing_costs_nothing() -> void:
	var c := _camp()
	c["wallet"]["credits"] = 75
	var before: Dictionary = c["wallet"].duplicate(true)
	var r := _result(false)
	r["wallet"] = {"credits": 3, "relations": {}, "missiles": 0}
	Campaign.settle(c, 0, r)
	check(c["wallet"] == before, "the launch state is restored")
	check(not c["dirs"][0]["cleared"] and int(c["stats"]["losses"]) == 1, "the loss is recorded, the sector is not")


func test_shop() -> void:
	var c := _camp()
	check(not Campaign.buy_upgrade(c, "speed"), "no credit")
	c["wallet"]["credits"] = 1000000
	for id in Book.stat_ids():
		var last := 0
		for i in int(Book.campaign()["upgrade_max"]):
			var cost := Campaign.upgrade_cost(id, i)
			check(cost > last, "%s gets dearer" % id)
			last = cost
			check(Campaign.buy_upgrade(c, id), "%s level %d" % [id, i + 1])
		check(not Campaign.buy_upgrade(c, id), "%s stops at the top" % id)
	check(not Campaign.buy_rare(c, "overdrive"), "a relic needs a Master Disk")
	c["dirs"][3]["disk"] = "taken"
	check(Campaign.buy_rare(c, "overdrive") and not Campaign.buy_rare(c, "overdrive"), "a relic is bought once")
	check(Campaign.buy_component(c, "coupler") and not Campaign.buy_component(c, "coupler"), "a component is bought once")
	check(not Campaign.buy_livery(c, "neon") and c["ship"]["livery_id"] == "stock", "paint needs salvage")
	c["wallet"]["salvage"] = {"alloy": 9, "circuits": 9, "data": 9}
	check(Campaign.buy_livery(c, "neon") and int(c["wallet"]["salvage"]["circuits"]) == 7, "paint costs salvage")
	var rel := float(c["wallet"]["relations"]["Tatterjacks"])
	check(Campaign.send_gift(c, "Tatterjacks") and float(c["wallet"]["relations"]["Tatterjacks"]) == rel + 12.0, "a gift mends relations")
	c["wallet"]["warrant"] = 30
	check(Campaign.buy_refit(c, "warrant") and int(c["wallet"]["warrant"]) == 0, "a warrant can be settled")


func test_custom_names() -> void:
	var c := Campaign.create({"pilot": "  ", "team": "Pulpkin", "drive": "CUSTOM", "seed": 3, "ship": Campaign.ship_spec("red_falcon"), "names": ["my documents", "<b>x</b>", "ééé", "", "a very long folder name indeed", "MUSIC", "GAMES"]})
	check(c["pilot"] == "Operator", "an empty name becomes Operator")
	check(c["dirs"][0]["name"] == "MY_DOCUMENTS" and c["dirs"][1]["name"] == "BXB" and c["dirs"][2]["name"] == "SECTOR_03", "names are cleaned: %s" % [c["dirs"].slice(0, 3).map(func(d): return d["name"])])
	check(str(c["dirs"][4]["name"]).length() <= 12 and c["dirs"][5]["theme"] == "media" and c["dirs"][6]["theme"] == "games", "length and theme")
	check(c["dirs"][11]["name"] == "INKWELL", "the last sector keeps its name")


# ------------------------------------------------------------------ saves

func test_save_round_trip() -> void:
	_wipe()
	var c := _camp("ARCHIVE", "Vellum")
	c["wallet"]["credits"] = 321
	c["upgrades"]["turn"] = 4
	c["components"]["jacket"] = true
	c["dirs"][3]["cleared"] = true
	c["dirs"][3]["grade"] = 2
	c["dirs"][3]["disk"] = "taken"
	c["wallet"]["relations"]["Silverfish"] = -41.5
	check(Vault.save_slot(1, c) and Vault.slot_exists(1) and not Vault.slot_exists(0), "saved in slot 2")
	var d := Vault.load_slot(1)
	check(Vault.note == "", "no complaint about a good file: %s" % Vault.note)
	for k in ["pilot", "team", "drive", "difficulty"]: check(c[k] == d[k], "%s survives" % k)
	check(int(d["wallet"]["credits"]) == 321 and int(d["upgrades"]["turn"]) == 4 and d["components"].get("jacket", false), "purchases survive")
	check(d["dirs"][3]["cleared"] and int(d["dirs"][3]["grade"]) == 2 and d["dirs"][3]["disk"] == "taken", "progress survives")
	near(d["wallet"]["relations"]["Silverfish"], -41.5, "relations survive")
	check(Campaign.sortie(c, 5)["seed"] == Campaign.sortie(d, 5)["seed"], "the sectors are the same ones")
	Vault.erase_slot(1)
	check(not Vault.slot_exists(1) and Vault.load_slot(1).is_empty(), "erased")


func test_save_damaged() -> void:
	_wipe()
	check(Vault.load_slot(0).is_empty(), "a missing file is no save")
	var c := _camp()
	c["wallet"]["credits"] = 10
	Vault.save_slot(0, c)
	c["wallet"]["credits"] = 20
	Vault.save_slot(0, c)
	var whole := FileAccess.get_file_as_string(Vault.folder.path_join("save_0.json"))
	for text in ["", "{", whole.left(whole.length() / 2), "null", "[]", "42", "\"x\"", "{\"dirs\": 5, \"drive\": \"SYSTEM\"}", "{\"drive\": \"SYSTEM\"}", whole.replace("\"SYSTEM\"", "\"NOWHERE\"")]:
		_put("save_0.json", text)
		var d := Vault.load_slot(0)
		check(not d.is_empty() and int(d["wallet"]["credits"]) == 10, "restores the backup when the file is: %s" % text.left(30))
		check(Vault.note != "", "and says so")
	check(FileAccess.file_exists(Vault.folder.path_join("save_0.json.damaged")), "keeps the damaged copy")
	_put("save_0.json.bak", "{nope")
	check(Vault.load_slot(0).is_empty() and Vault.note != "", "gives up politely when both are gone")
	_put("save_2.json", whole.replace("\"v\": 1", "\"v\": 99"))
	check(Vault.load_slot(2).is_empty() and FileAccess.file_exists(Vault.folder.path_join("save_2.json")), "a save from a newer game is left alone")


## Breaks one value at a time in every way a file can be wrong. Loading must never crash, and what
## loads must be flyable.
func test_save_fuzz() -> void:
	var good: Dictionary = JSON.parse_string(JSON.stringify(_camp()))
	var junk := [null, true, false, -1, 0, 1e300, -1e300, 3.7, "", "x", "1", [], [1], {}, {"a": 1}, "\u0001", 99999999999]
	var paths := []
	_paths(good, [], paths)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var loaded := 0
	for i in 1600:
		var c: Dictionary = good.duplicate(true)
		var p: Array = paths[i % paths.size()] if i < paths.size() else paths[rng.randi() % paths.size()]
		var at: Variant = c
		for k in p.slice(0, -1): at = at[k]
		if rng.randf() < 0.2 and at is Dictionary: at.erase(p[-1])
		else: at[p[-1]] = junk[rng.randi() % junk.size()]
		var d := Campaign.validate(c)
		if d.is_empty(): continue
		loaded += 1
		var k := rng.randi() % 12
		var s := Campaign.sortie(d, k)
		var p2: Dictionary = s["perf"]
		var ok: bool = is_finite(p2["max_speed"]) and p2["max_speed"] > 50.0 and is_finite(s["difficulty"]) and int(s["wallet"]["credits"]) >= 0 and int(s["threat"]) in range(1, 5) and Book.mission(s["kind"]).has("name")
		check(ok, "%s broken leaves an unusable sortie" % [p])
		if not is_finite(float(d["wallet"]["relations"]["Pulpkin"])): check(false, "relations must stay finite")
	check(loaded > 1200, "most damage is repaired: %d of 1600" % loaded)


func _paths(v: Variant, at: Array, out: Array) -> void:
	if v is Dictionary:
		for k in v:
			out.append(at + [k])
			_paths(v[k], at + [k], out)
	elif v is Array:
		for i in v.size():
			out.append(at + [i])
			_paths(v[i], at + [i], out)


func test_workshop_ships() -> void:
	_wipe()
	var s := Campaign.ship_spec("wisp_needle")
	s["base"] = "wisp_needle"
	s["name"] = "  A name that is far too long for a ship  "
	for id in s["stats"]: s["stats"][id] = 8
	var d := Campaign.clean_ship(s)
	var sum := 0
	for id in d["stats"]: sum += int(d["stats"][id])
	check(sum <= int(Book.engineering()["budget"]), "too many points falls back to the frame's own: %d" % sum)
	check(str(d["name"]).length() <= 18 and d["base"] == "wisp_needle", "name trimmed")
	check(Campaign.clean_ship({"base": "nothing", "modules": {"primary": "death_ray"}, "livery": ["red", 4, null]})["base"] == "red_falcon", "unknown frame")
	var many := []
	for i in 14: many.append(d)
	Vault.save_hangar(many)
	check(Vault.hangar().size() == Vault.HANGAR, "the hangar holds eight")
	_put("hangar.json", "{\"ships\": [1, null, {\"base\": \"red_falcon\"}]}")
	check(Vault.hangar().size() == 1, "junk is skipped")


func test_records() -> void:
	_wipe()
	check(Vault.records()["top"].is_empty(), "starts empty")
	check(Vault.add_record(500, 4, 9, "A", "standard") == 1, "first")
	check(Vault.add_record(900, 6, 9, "B", "standard") == 1, "better")
	check(Vault.add_record(700, 5, 9, "C", "standard") == 2, "between")
	for i in 5: Vault.add_record(1000 + i, 5, 9, "D", "veteran")
	check(Vault.add_record(100, 1, 0, "E", "relaxed") == 0, "missed the table")
	var r := Vault.records()
	check(r["top"].size() == 5 and int(r["top"][0]["score"]) == 1004 and int(r["runs"]) == 9, "five best, nine runs")


# ------------------------------------------------------------------ simulation

func _sim(kind: String, seed_value: int, threat := 2) -> SectorSim:
	var s := SectorSim.new()
	s.setup(Playtest.config(kind, seed_value, threat, 1.0, "red_falcon"))
	return s


func test_same_seed_same_flight() -> void:
	var a := _sim("normal", 41)
	var b := _sim("normal", 41)
	var nav_a := Navigator.new()
	var nav_b := Navigator.new()
	var ia := PilotInput.new()
	var ib := PilotInput.new()
	for i in 1800:
		for q in [[a, nav_a, ia], [b, nav_b, ib]]:
			if not q[0].choice.is_empty(): q[0].answer("leave")
			q[1].drive(q[0], q[2], SectorSim.TICK)
			q[0].step(q[2])
			q[0].events.clear()
	check(a.player.pos == b.player.pos and a.ships.size() == b.ships.size() and a.stats == b.stats, "two runs of one seed agree after 30 s")
	a.dispose()
	b.dispose()


func test_world_wraps() -> void:
	var s := _sim("normal", 3)
	near(s.dist(Vector2(10, 10), Vector2(s.size.x - 10, 10)), 20.0, "distance across the edge")
	check(s.to(Vector2(10, 10), Vector2(s.size.x - 10, 10)).x < 0.0, "the short way round")
	s.player.pos = Vector2(5, 5)
	s.player.vel = Vector2(-600, -600)
	for i in 30: s.step(PilotInput.new())
	check(Rect2(Vector2.ZERO, s.size).has_point(s.player.pos), "the player comes out on the other side")
	s.dispose()


## Leaves the player parked and shielded: the crews must get on with their lives without them.
func test_crews_live_without_the_player() -> void:
	var kills := 0
	var carried := 0
	var talk := 0
	var moved := 0
	for k in 6:
		var s := _sim("normal", 60 + k, 3)
		var start := {}
		for q in s.ships: start[q.id] = q.pos
		for i in 60 * 75:
			s.player.pos = Vector2(40, 40)
			s.player.vel = Vector2.ZERO
			s.player.shield = 9999.0
			s.player.hull = s.player.max_hull
			if not s.choice.is_empty(): s.answer("leave")
			s.step(PilotInput.new())
			for e in s.events:
				if e["k"] == "boom" and not e["mine"]: kills += 1
				if e["k"] == "say": talk += 1
			s.events.clear()
			if i % 60 == 0:
				for f in s.files:
					if f.carrier != null and f.carrier != s.player: carried += 1
		for q in s.ships:
			if start.has(q.id) and s.dist(q.pos, start[q.id]) > 200.0: moved += 1
		check(s.stats["kills"] == 0, "none of it was the player's doing")
		s.dispose()
	print("  crews alone for 6 x 75 s: %d wrecks, %d file-seconds carried, %d remarks, %d ships moved on" % [kills, carried, talk, moved])
	check(carried > 20, "crews pick up files on their own")
	check(kills > 0, "crews fight each other")
	check(moved > 6, "crews travel")


func test_law() -> void:
	var s := _sim("normal", 8, 2)
	s.wallet["credits"] = 500
	s.crime("Test", 30)
	check(int(s.wallet["warrant"]) == 30 and int(s.stats["crimes"]) == 1, "a crime raises the warrant")
	var seen := false
	for i in 60 * 40:
		s.player.shield = 999.0
		s.player.hull = s.player.max_hull
		s.player.vel = Vector2.ZERO
		if not s.choice.is_empty(): s.answer("leave")
		s.step(PilotInput.new())
		s.events.clear()
		for q in s.ships: seen = seen or q.team == "Registry"
		if int(s.wallet["warrant"]) == 0: break
	check(seen, "a warrant of 20 or more brings the Registry")
	check(int(s.wallet["warrant"]) == 0 and int(s.wallet["credits"]) == 440, "stopping for them settles it for twice the level: %d left" % int(s.wallet["credits"]))
	s.dispose()


func test_heat_fuel_fold() -> void:
	var s := _sim("normal", 5, 1)
	for q in s.ships.duplicate(): if q != s.player: s.ships.erase(q)
	var inp := PilotInput.new()
	inp.fire = true
	var locked := false
	for i in 900:
		s.step(inp)
		s.events.clear()
		locked = locked or s.player.jammed
	check(locked, "holding the trigger overheats the gun")
	inp = PilotInput.new()
	for i in 600: s.step(inp)
	check(not s.player.jammed and s.player.heat < 45.0, "and it cools down again")
	s.player.fuel = 100.0
	var v0 := s.player.vel.length()
	inp.fold = true
	s.step(inp)
	check(s.player.vel.length() > v0 + 200.0 and s.player.fuel < 92.0, "a fold is quick and costs fuel")
	s.player.fuel = 0.0
	inp = PilotInput.new()
	inp.thrust = 1.0
	s.player.vel = Vector2.ZERO
	for i in 60: s.step(inp)
	check(s.player.vel.length() > 5.0 and s.player.vel.length() < 90.0, "an empty tank leaves a trickle of thrust")
	s.dispose()


## A badly hurt skirmisher breaks off once. It used to run for ever where nobody may fold away.
func test_hurt_duelists_turn_back() -> void:
	var a := _sim("duel", 100, 4)
	var foe: Craft = null
	for s in a.ships:
		if s.archetype == "skirmisher" and foe == null: foe = s
	check(foe != null, "a duel at threat 4 has a skirmisher")
	for s in a.ships.duplicate():
		if s != foe: a.ships.erase(s)
	foe.pos = a.wrapped(a.player.pos + Vector2(420, 0))
	foe.hull = foe.max_hull * 0.2
	var inp := PilotInput.new()
	var near_ := 0
	for i in 60 * 30:
		a.player.hull = a.player.max_hull
		a.step(inp)
		a.events.clear()
		if i > 60 * 6 and a.dist(foe.pos, a.player.pos) < 480.0: near_ += 1
	check(near_ > 60 * 8, "it comes back to fight (near for %.0f of 24 s)" % (near_ / 60.0))
	a.dispose()


func test_folding_fades_a_veiled_ship() -> void:
	for hull in ["wisp_needle", "red_falcon"]:
		var a := SectorSim.new()
		a.setup(Playtest.config("normal", 41, 2, 1.0, hull))
		a.ships.clear()
		var inp := PilotInput.new()
		inp.fold = true
		inp.fire = true
		for i in 40:
			a.step(inp)
			a.events.clear()
		check((a.player.veil > 0.9) == (hull == "wisp_needle"), "%s: faded after a fold only with a veil fitted" % hull)
		for i in 90:
			inp.fold = false
			a.step(inp)
			a.events.clear()
		check(a.player.veil < 0.6, "%s: guns give it away again" % hull)
		a.dispose()


func test_blot_spills_supplies() -> void:
	var a := _sim("boss", 100, 4)
	var blot: Craft = a.mission.blot
	var before := a.pickups.size()
	blot.hull = blot.max_hull * 0.6
	a.step(PilotInput.new())
	var kinds := a.pickups.slice(before).map(func(q): return q.kind)
	check("tape" in kinds and "fuel" in kinds and "darts" in kinds, "the Blot drops tape, fuel and darts when its skin bursts")
	blot = null
	a.dispose()


func test_player_can_be_beaten() -> void:
	var s := _sim("duel", 9, 4)
	for i in 60 * 120:
		if not s.choice.is_empty(): s.answer("leave")
		s.step(PilotInput.new())
		s.events.clear()
		if s.over: break
	check(s.over and not s.won and s.reason != "", "a duel against a pilot who does nothing is lost")
	s.dispose()


## Twice the traffic a sector ever has, for a minute. Prints the cost of a step.
func test_crowd() -> void:
	var s := _sim("normal", 70, 4)
	for i in 26: s.spawn_traffic()
	for i in 24: s.add_file(Vector2(s.rnd(0, s.size.x), s.rnd(0, s.size.y)), i % 3 == 0)
	var nav := Navigator.new()
	var inp := PilotInput.new()
	var worst := 0.0
	var sum := 0.0
	var most := 0
	for i in 3600:
		s.player.hull = s.player.max_hull
		if not s.choice.is_empty(): s.answer("leave")
		nav.drive(s, inp, SectorSim.TICK)
		var a := Time.get_ticks_usec()
		s.step(inp)
		var ms := (Time.get_ticks_usec() - a) / 1000.0
		sum += ms
		worst = maxf(worst, ms)
		most = maxi(most, s.ships.size() + s.shots.size())
		s.events.clear()
		if s.over: break
	print("  crowd: %d ships and shots at most, %.2f ms a step on average, %.1f ms at worst" % [most, sum / 3600.0, worst])
	check(sum / 3600.0 < 6.0, "a step stays well under a frame")
	s.dispose()
