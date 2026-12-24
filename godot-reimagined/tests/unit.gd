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


## Momentum, knocks and spins, and the Easy way out of them.
func test_flight_feel() -> void:
	var fresh := func() -> SectorSim:
		var s := _sim("normal", 1)
		s.ships.clear()
		s.hazards.clear()
		s.pickups.clear()
		s.files.clear()
		s.player.a = 0.0
		s.player.vel = Vector2.ZERO
		s.player.invuln = 0.0
		return s
	var inp := PilotInput.new()
	var fly := func(s: SectorSim, ticks: int) -> void:
		for i in ticks: s.step(inp)
	var s: SectorSim = fresh.call()
	inp.thrust = 1.0
	fly.call(s, 240)
	check(s.player.vel.length() > 500.0, "four seconds of thrust are fast: %d" % s.player.vel.length())
	# letting go keeps the speed, and turning the nose does not turn the course
	inp.clear()
	var v0 := s.player.vel
	inp.turn = 1.0
	fly.call(s, 60)
	check(s.player.vel.length() > v0.length() * 0.9 and absf(v0.angle_to(s.player.vel)) < 0.02, "no brakes and no hidden steering: %s %s" % [v0, s.player.vel])
	# thrusting across leaves the old speed in place; Easy trims it
	var kept := []
	for real in [true, false]:
		s = fresh.call()
		s.player.vel = Vector2(0, 400)
		inp.clear()
		inp.thrusters = real
		inp.thrust = 1.0
		fly.call(s, 60)
		kept.append(s.player.vel.y)
	check(kept[0] > 385.0 and kept[1] < 240.0, "drift stays with thrusters, Easy trims it: %s" % [kept])
	# a rock throws the ship back and leaves it spinning
	var spins := []
	for how in 3:                               # 0 hands off, 1 steer against it, 2 Easy
		s = fresh.call()
		var h := s.add_hazard("rock", s.player.pos + Vector2(120, 14), 40.0)
		h.vel = Vector2.ZERO
		s.player.vel = Vector2(500, 0)
		inp.clear()
		inp.thrusters = how != 2
		var top := 0.0
		var hull := s.player.hull + s.player.shield
		for i in 90:
			inp.turn = -signf(s.player.spin) if how == 1 else 0.0
			s.step(inp)
			top = maxf(top, absf(s.player.spin))
		check(s.player.vel.x < -100.0 and h.vel.x > 20.0, "both are thrown apart: %s %s" % [s.player.vel, h.vel])
		check(top > 4.0, "the knock spins the ship: %.1f" % top)
		var paid := hull - s.player.hull - s.player.shield
		check(paid > 2.0 and paid < 30.0, "a crash hurts but does not kill: %.1f" % paid)
		check(s.dist(s.player.pos, h.pos) > h.r + s.player.r - 1.0, "nothing sticks inside a rock")
		spins.append(absf(s.player.spin))
	check(spins[0] > 1.5 and spins[1] < 0.5 and spins[2] < 0.5, "hands off it goes on, steering or Easy catches it: %s" % [spins])
	# ships knock each other about too
	s = fresh.call()
	var foe := s.spawn_npc("grunt", "Tatterjacks", s.player.pos + Vector2(90, 5), true)
	foe.vel = Vector2.ZERO
	s.player.vel = Vector2(550, 0)
	inp.clear()
	fly.call(s, 12)
	check(foe.vel.x > 150.0 and foe.stun > 0.0 and absf(foe.spin) > 1.0 and absf(s.player.spin) > 1.0, "ramming sends both spinning: %s %.1f %.1f" % [foe.vel, foe.spin, s.player.spin])
	check(s.player.vel.x < 450.0, "and costs speed")


## Wider sheets, solid things to weave through, bumpers that give back more than they take.
func test_wide_sectors() -> void:
	for kind in ["normal", "rescue", "courier", "scan", "race", "boss", "duel"]:
		for sd in 4:
			var s := _sim(kind, 60 + sd, 3)
			check(s.size == (SectorSim.ARENA if kind in ["boss", "duel"] else SectorSim.WIDE), "%s: size of the sheet" % kind)
			var solid := s.hazards.filter(func(h): return h.kind in ["rock", "bumper"])
			if kind in ["boss", "duel", "race"]:
				check(not solid.any(func(h): return h.kind == "bumper"), "%s: no slalom here" % kind)
				continue
			check(solid.size() >= 14, "%s: something to weave through: %d" % [kind, solid.size()])
			for h in solid:
				check(s.dist(h.pos, s.player.pos) > h.r + 100.0, "%s: the start is free" % kind)
				if h.kind == "bumper": check(s.dist(h.pos, s.gate_pos) > h.r + 100.0, "%s: the gate is free" % kind)
	var s := _sim("normal", 1)
	for list in [s.ships, s.files, s.hazards, s.pickups]: list.clear()
	var h := s.add_hazard("bumper", s.player.pos + Vector2(140, 0), 40.0)
	s.player.vel = Vector2(400, 0)
	s.player.invuln = 0.0
	var hull := s.player.hull + s.player.shield
	var inp := PilotInput.new()
	for i in 40: s.step(inp)
	check(s.player.vel.x < -300.0, "a bumper throws the ship back: %s" % s.player.vel)
	check(s.player.hull + s.player.shield >= hull - 0.01 and h in s.hazards, "and does no harm")


## The squares are a short cut only: nothing within reach may be missing, at the seam least of all.
func test_solid_near() -> void:
	for kind in ["normal", "boss"]:
		var s := _sim(kind, 77, 3)
		for i in 30: s.add_hazard("rock", Vector2(s.rnd(0, s.size.x), s.rnd(0, s.size.y)), s.rnd(20, 84))
		s.add_hazard("rock", Vector2(2, 2), 60.0)
		s.add_hazard("rock", s.size - Vector2(3, 900), 60.0)
		var missed := 0
		var most := 0
		for i in 400:
			_run_sim(s)
			for k in 12:
				var at := Vector2(s.rnd(0, s.size.x), s.rnd(0, s.size.y)) if k > 3 else Vector2(s.rnd(-90, 90), s.rnd(-90, 90) - (900.0 if k > 1 else 0.0))
				var got := s.solid_near(s.wrapped(at), 30.0)
				most = maxi(most, got.size())
				for h in s.hazards:
					if h.kind != "cloud" and s.dist(at, h.pos) < h.r + 90.0 and not h in got: missed += 1
		check(missed == 0, "%s: %d solid things overlooked" % [kind, missed])
		check(most < s.hazards.size(), "%s: and it is a short cut" % kind)
		s.dispose()


## A rematch is easier, and the grade counts only the last race.
func test_rematch() -> void:
	var s := _sim("race", 5)
	var m = s.mission
	var before: float = m.racers[0].skill
	m.clock = 80.0
	m.answer("rematch", "again", {})
	check(m.racers[0].skill < before, "rivals relax after a lost race")
	check(m.spare == 80.0 and m.clock == 0.0 and m.passed == 0, "a rematch starts from nothing")


func test_drawings() -> void:
	_wipe()
	for name_ in Sketch.SHAPES:
		var s := Sketch.shape(name_)
		var code := s.code()
		var back := Sketch.from_code(code)
		check(back.sheets == s.sheets, "%s survives being written down" % name_)
		check(code.length() < 1500 and not code.contains(":"), "%s fits into a kit name" % name_)
		if name_ == "Empty":
			check(not s.usable(), "an empty sheet is no ship")
			continue
		for y in Sketch.SIDE:
			for x in 12:
				if s.at(0, x, y) != s.at(0, 24 - x, y) or s.at(1, x, y) != s.at(1, 24 - x, y): check(false, "%s is lopsided at %d, %d" % [name_, x, y])
		var k := SketchKit.fold(code)
		check(k.verts.size() == k.cols.size() and k.verts.size() * 4 == k.cust.size() and k.verts.size() % 3 == 0, "%s: whole triangles" % name_)
		var bad := 0
		var box := AABB(k.verts[0], Vector3.ZERO)
		for v in k.verts:
			if not v.is_finite(): bad += 1
			box = box.expand(v)
		check(bad == 0, "%s: %d broken points" % [name_, bad])
		check(maxf(box.size.x, box.size.z) < 3.4 and maxf(box.size.x, box.size.z) > 2.0, "%s is as big as other ships: %s" % [name_, box])
		check(absf(box.get_center().x) < 0.05, "%s sits in the middle" % name_)
		check(not k.jets.is_empty() and not k.muzzles.is_empty() and k.jets.size() == k.jet_r.size(), "%s has fire and guns" % name_)
	# rules of the board
	var s := Sketch.new()
	check(not s.put(Sketch.TOP, 5, 5, 3), "the top sheet needs hull")
	check(s.put(Sketch.HULL, 5, 5, 3) and s.put(Sketch.TOP, 5, 5, 4), "with hull it sticks")
	s.put(Sketch.HULL, 5, 5, 0)
	check(s.at(Sketch.TOP, 5, 5) == 0, "it goes with the hull")
	check(not s.put(0, -1, 3, 1) and not s.put(0, 25, 3, 1), "outside the sheet")
	for i in 5:
		for q in [[4 + i, 4], [4 + i, 8], [4, 4 + i], [8, 4 + i]]: s.put(0, q[0], q[1], 2)
	check(not s.pour(0, 0, 0, 1) and s.count() == 16, "open space is not filled")
	check(s.pour(0, 6, 6, 1) and s.count() == 25, "a closed ring is")
	check(s.livery().size() == 3 and s.livery()[0] == Sketch.PAINTS[1], "colours by use")
	# odd ships still fold: a line, scattered dots, a full sheet, parts only
	for kind in 4:
		var o := Sketch.new()
		for y in Sketch.SIDE:
			for x in Sketch.SIDE:
				if kind == 0 and x == 3 or kind == 1 and (x + y * 3) % 7 == 0 or kind == 2: o.put(0, x, y, 1 + (x + y) % Sketch.LAST)
				if kind == 3 and x % 6 < 2 and y % 6 < 2: o.put(0, x, y, Sketch.ENGINE if y > 12 else Sketch.GUN)
		var k := SketchKit.fold(o.code())
		check(k.verts.size() > 0 and k.jets.size() in range(1, 9) and k.muzzles.size() in range(1, 7), "odd ship %d" % kind)
		var broken := false
		for v in k.verts: broken = broken or not v.is_finite()
		check(not broken, "odd ship %d has broken points" % kind)
	# junk
	for t in ["", "-", "zzzz", "a99999999999", "...-...-...", "a-9b3", "\u00e4\u4e16", "v".repeat(9000)]: check(Sketch.from_code(t).code().length() < 2000, "junk is read safely")
	# through the hangar and a campaign
	var ship := Campaign.ship_spec("red_falcon")
	ship.merge({"base": "red_falcon", "name": "Mine", "drawing": Sketch.shape("Claw").code(), "drawn": true}, true)
	Vault.save_hangar([ship])
	var got: Dictionary = Vault.hangar()[0]
	check(got["kit"] == "hull:" + ModelBank.DRAWN + got["drawing"] and got["drawing"] == ship["drawing"], "saved and loaded")
	check(Campaign.livery({"ship": got}) == Sketch.shape("Claw").livery(), "its own colours")
	near(Blueprint.compute(got)["max_hull"], Blueprint.compute(Campaign.ship_spec("red_falcon"))["max_hull"], "a drawing changes no numbers")
	var c := _camp()
	c["ship"] = got
	Vault.save_slot(0, c)
	check(Vault.load_slot(0)["ship"]["kit"] == got["kit"], "a campaign keeps the drawing")
	ship["drawn"] = false
	check(Campaign.clean_ship(ship)["kit"] == "hull:red_falcon" and Campaign.clean_ship(ship).has("drawing"), "a frame keeps the drawing in the drawer")
	ship["drawn"] = true
	ship["drawing"] = "a3"
	check(Campaign.clean_ship(ship)["kit"] == "hull:red_falcon", "too small a drawing is no ship")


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


# ------------------------------------------------------------------ numbers kept from the original
# docs/PARITY.md calls these "preserved". Each test sets up one situation in an empty sector.

func _empty(threat := 2, hull := "red_falcon") -> SectorSim:
	var s := SectorSim.new()
	s.setup(Playtest.config("normal", 5, threat, 1.0, hull))
	for list in [s.ships, s.files, s.hazards, s.pickups, s.markers]: list.clear()
	s.player.invuln = 0.0
	s.player.vel = Vector2.ZERO
	s.events.clear()
	return s


func _run_sim(s: SectorSim, seconds := SectorSim.TICK, inp := PilotInput.new()) -> void:
	for i in ceili(seconds / SectorSim.TICK - 0.01):
		s.step(inp)
		s.events.clear()


func _hit(s: SectorSim, at: Vector2, damage: float) -> void:
	s.add_shot(s.player, "staple", at, Vector2.RIGHT, damage, 1.0, 4.0).from_player = true
	_run_sim(s)


func test_kept_files_and_crime() -> void:
	var s := _empty(2)
	var f := s.add_file(Vector2(500, 500))
	near(f.value, 18.0, "a file is worth 10 + 4 x threat")
	s.ships.clear()
	_hit(s, f.pos, 24.0)
	check(f in s.files and int(s.wallet["warrant"]) == 0, "one scratch is a warning")
	_hit(s, f.pos, 24.0)
	check(not f in s.files and int(s.wallet["warrant"]) == 20, "destroying a clean file is worth a warrant of 20")
	s.wallet["warrant"] = 0
	f = s.add_file(Vector2(900, 500), true)
	_hit(s, f.pos, 40.0)
	check(f in s.files and not f.blotted and int(s.wallet["warrant"]) == 0, "shooting an infected file cleans it and is no crime")
	var thief := s.spawn_npc("grunt", "Vellum", Vector2(1500, 900), false)
	f = s.add_file(thief.pos)
	thief.cargo = f
	f.carrier = thief
	s.wreck(thief, s.player)
	check(f in s.files and f.carrier == null, "a wreck drops the file it carried")
	_hit(s, f.pos, 99.0)
	check(f in s.files, "a dropped file cannot be hit at first")
	_run_sim(s, 2.6)
	s.wallet["warrant"] = 0
	_hit(s, f.pos, 99.0)
	check(not f in s.files, "after 2.5 s it can")
	s.dispose()


func test_kept_relations_and_bounty() -> void:
	var s := _empty(3)
	var v := s.spawn_npc("grunt", "Vellum", Vector2(1500, 900), false)
	var r0 := s.relation("Vellum")
	var t0 := s.relation("Tatterjacks")
	s.hurt_ship(v, 1.0, s.player, v.pos)
	s.hurt_ship(v, 1.0, s.player, v.pos)
	near(s.relation("Vellum"), r0 - 6.0, "the first hit costs 6, once")
	check(v.angry and v.grudge == s.player and v.mind == "hostile", "a shot ship fights back")
	s.hurt_ship(v, 999.0, s.player, v.pos)
	near(s.relation("Vellum"), r0 - 16.0, "a kill costs 10 more")
	near(s.relation("Tatterjacks"), t0 + 2.0, "and pleases their enemies")
	var stars := 0.0
	for c in s.pickups: stars += c.amount if c.kind == "star" else 0.0
	near(stars, 17.0, "a kill pays 8 + 3 x threat")
	s.dispose()


func test_kept_damage() -> void:
	var s := _empty()
	var p := s.player
	p.shield = p.max_shield
	var hull := p.hull
	s.hurt_player(20.0)
	near(hull - p.hull, 3.0, "a shield takes 85% of a hit")
	near(p.max_shield - p.shield, 17.0, "and pays for it")
	p.invuln = 1.0
	s.hurt_player(500.0)
	near(hull - p.hull, 3.0, "no damage while protected")
	p.fuel = 10.0
	s.add_pickup("fuel", p.pos, 30.0)
	_run_sim(s, 0.1)
	near(p.fuel, 40.0, "a canister holds 30 fuel", 0.01)
	s.dispose()


func test_kept_start() -> void:
	var s := _sim("normal", 12, 3)
	near(s.player.invuln, 4.0, "four safe seconds at the start")
	check(s.pickups.filter(func(c): return c.kind == "fuel").size() == 8, "3 + threat canisters, and two more for the wider sheet")
	for arch in ["skirmisher", "beam"]:
		check(s.ships.any(func(q): return q.archetype == arch and PilotAI.is_fighter(q)), "threat 3 has a " + arch)
	s.dispose()


func test_kept_guns() -> void:
	for level in [1, 2, 4]:
		var s := _empty()
		s.wallet["laser"] = level
		var inp := PilotInput.new()
		inp.fire = true
		s.step(inp)
		var sum := 0.0
		for b in s.shots: sum += b.damage
		var n: int = {1: 1, 2: 2, 4: 3}[level]
		check(s.shots.size() == n, "gun level %d fires %d" % [level, n])
		near(sum, (s.player.damage + level * 2.0) * (1.0 if n == 1 else 1.12), "gun level %d: weapon + 2 per level" % level)
		near(s.shots[n / 2].vel.length(), 480.0 + (level - 1) * 60.0, "gun level %d: speed" % level, 0.001)
		near(s.player.cd, s.player.fire_interval, "gun level %d: interval" % level)
		s.dispose()
	var a := _empty()
	var darts := int(a.wallet["missiles"])
	var go := PilotInput.new()
	go.dart = true
	_run_sim(a, 0.5, go)
	check(a.shots.size() == 1 and int(a.wallet["missiles"]) == darts - 1, "one dart in half a second")
	near(a.shots[0].damage, 45.0, "a dart does 45")
	_run_sim(a, 0.5, go)
	check(int(a.wallet["missiles"]) == darts - 2, "the next one after 0.8 s")
	a.dispose()


func test_kept_beams() -> void:
	var s := _empty(3)
	var b := s.spawn_npc("beam", "Silverfish", Vector2(1500, 900), true)
	for i in 30: s.fire_beam(b, s.player)
	for q in s.beams:
		check(q.life >= 1.75 and q.life <= 2.05 and q.length == 980.0 and q.width == 10.0, "a beam lasts 1.75 to 2.05 s and is 980 long")
		near(q.damage, b.damage * 3.25, "beam damage per second")
	s.dispose()


func test_static_pulse() -> void:
	var s := _empty(2, "amber_kite")
	var near_ := s.spawn_npc("grunt", "Silverfish", s.player.pos + Vector2(150, 0), true)
	var far := s.spawn_npc("grunt", "Silverfish", s.player.pos + Vector2(500, 0), true)
	s.add_shot(near_, "needle", s.player.pos + Vector2(120, 0), Vector2.ZERO, 5.0, 2.0)
	var inp := PilotInput.new()
	inp.dart = true
	_run_sim(s, SectorSim.TICK, inp)
	check(near_.stun > 2.0 and far.stun <= 0.0, "the pulse stuns ships within reach")
	check(s.shots.is_empty(), "and wipes their shots")
	s.dispose()


func test_kept_discoveries() -> void:
	var s := _empty(3)
	var w := s.wallet
	w["credits"] = 100
	s.player.hull = 20.0
	for kind in ["cache", "lost", "vendor", "vendor", "quarantine"]:
		s.add_marker(kind, s.player.pos)
		_run_sim(s)
		if kind == "cache":
			check(int(w["credits"]) == 133 and int(w["salvage"]["alloy"]) + int(w["salvage"]["circuits"]) == 1, "a cache pays 18 + 5 x threat and one salvage")
		elif kind == "lost":
			check(int(w["credits"]) == 145 and int(w["salvage"]["data"]) == 1, "a lost archive pays 12 and one data")
			w["salvage"] = {"alloy": 0, "circuits": 0, "data": 1}
		elif kind == "vendor" and int(w["credits"]) == 145:
			check(s.answer("repair") and int(w["credits"]) == 120, "a patch costs 25")
			near(s.player.hull, 75.0, "and mends 55", 0.02)
		elif kind == "vendor":
			check(s.answer("trade") and int(w["salvage"]["data"]) == 0 and int(w["salvage"]["circuits"]) == 2, "one data buys two circuits")
		else:
			var fuel := s.player.fuel
			check(s.answer("purge") and int(w["credits"]) == 130 and int(w["salvage"]["data"]) == 1 and int(w["salvage"]["circuits"]) == 3, "a purge yields 10 credits, a data and a circuit")
			near(fuel - s.player.fuel, 18.0, "for 18 fuel")
	s.dispose()


func test_kept_tinker_prices() -> void:
	var s := _empty()
	s.wallet["laser"] = 3
	s.wallet["armor"] = 2
	s.wallet["warrant"] = 15
	s.player.fuel = s.player.max_fuel - 50.0
	s.player.hull = s.player.max_hull - 20.0
	var cost := {}
	for o in s.shop(): cost[o["id"]] = o["cost"]
	check(cost == {"fuel": 9, "hull": 7, "darts": 30, "laser": 240, "armor": 180, "warrant": 30}, "the Tinker's prices: %s" % cost)
	s.dispose()


func test_kept_endless_score() -> void:
	var s := _sim("endless", 5, 1)
	_run_sim(s, 4.1)
	var m := s.mission
	check(m.wave == 1 and m.left() == 2, "the first wave comes after 4 s with two ships")
	s.stats["kills"] += 1
	_run_sim(s)
	check(m.score == 25, "a kill pays 25 x wave")
	s.stats["files"] += 1
	_run_sim(s)
	check(m.score == 55, "a file pays 20 + 10 x wave")
	for q in s.ships.duplicate(): if PilotAI.is_hostile(s, q): s.ships.erase(q)
	s.player.hull = 10.0
	var darts := int(s.wallet["missiles"])
	_run_sim(s)
	check(m.score == 155 and int(s.wallet["missiles"]) == darts + 2, "a cleared wave pays 100 x wave and two darts")
	near(s.player.hull, 10.0 + s.player.max_hull * 0.25, "and mends a quarter of the hull", 0.01)
	s.dispose()


func test_kept_campaign_plan() -> void:
	for drive in ["SYSTEM", "GAMES", "ARCHIVE", "CUSTOM"]:
		var c := _camp(drive)
		check(c["dirs"].size() == 12 and Campaign.disks(c) == 0, "%s: twelve sectors" % drive)
		for i in 12:
			var d: Dictionary = c["dirs"][i]
			var files := 0 if d["kind"] in Book.campaign()["no_files"] else 4 + i / 2
			check(int(d["threat"]) == 1 + i / 3 and int(d["files"]) == files, "%s %d: threat and files rise as before" % [drive, i])
		check(Campaign.locked(c, 11) and not Campaign.locked(c, 10), "%s: only the last sector is locked" % drive)
		check(c["dirs"].filter(func(d): return d["disk"] != "").size() == 4, "%s: four disks to find" % drive)
	var base: Dictionary = _camp()["wallet"]["relations"]
	check(base["Menders"] == 100.0 and base["Vellum"] == 35.0 and base["Tatterjacks"] == -45.0 and base["Silverfish"] == -35.0, "crews start with the original feelings: %s" % base)


# ------------------------------------------------------------------ starting up

func test_recorder() -> void:
	Recorder.path = "user://unit_%d/start.json" % OS.get_process_id()
	Recorder.begin("9")
	check(not Recorder.trouble() and Recorder.safe == 0, "a first start is not trouble")
	Recorder.step("sky")
	for want in [1, 2, 3, 3]:
		Recorder.begin("9")
		check(Recorder.fell_at == "sky" and Recorder.safe == want, "a fallen start did not lead to Safe Mode %d" % want)
		check("sky" in Recorder.report(), "the report does not name the step")
		Recorder.step("sky")
	Recorder.done()
	Recorder.begin("9")
	check(not Recorder.trouble() and Recorder.safe == 3, "a good start in Safe Mode should stay in Safe Mode")
	Recorder.step("land")
	Recorder.begin("10")
	check(Recorder.fell_at == "land" and Recorder.safe == 0, "a new version should start with full graphics")
	Recorder.step("land")
	Recorder.away(true)
	Recorder.begin("10")
	check(not Recorder.trouble(), "leaving during a start is not a crash")
	Recorder.step("land")
	Recorder.away(true)
	Recorder.away(false)
	Recorder.begin("10")
	check(Recorder.trouble(), "coming back and then falling is a crash")
	var f := FileAccess.open(Recorder.path, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	Recorder.begin("10")
	check(not Recorder.trouble() and Recorder.safe == 0, "a damaged record should be ignored")
	Recorder._on = false
	Recorder.path = Recorder.PATH


func _pb(no: int, v: Variant) -> PackedByteArray:
	var out := PackedByteArray()
	var num := func(n: int):
		while true:
			var b := n & 0x7f
			n = (n >> 7) & 0x1ffffffffffffff
			out.append(b | (0x80 if n != 0 else 0))
			if n == 0: break
	num.call(no << 3 | (0 if v is int else 2))
	if v is int: num.call(v)
	else:
		var b: PackedByteArray = v if v is PackedByteArray else str(v).to_utf8_buffer()
		num.call(b.size())
		out.append_array(b)
	return out


func test_crash_record() -> void:
	var frame := func(lib: String, fn: String, pc: int): return _pb(4, _pb(1, pc) + _pb(4, fn) + _pb(6, lib))
	var other := _pb(16, _pb(1, 7) + _pb(2, _pb(1, 7) + _pb(2, "audio") + frame.call("/x/libc.so", "wait", 1)))
	var mine := _pb(16, _pb(1, 4242) + _pb(2, _pb(1, 4242) + _pb(2, "GLThread 51") + frame.call("/vendor/lib64/egl/libGLESv2_adreno.so", "", 0x1234) + frame.call("/data/app/libgodot_android.so", "draw()", 0x99)))
	var raw := _pb(2, "samsung/x") + _pb(5, 4200) + _pb(6, 4242) + _pb(10, _pb(1, 11) + _pb(2, "SIGSEGV") + _pb(4, "SEGV_MAPERR") + _pb(8, 1) + _pb(9, 0x10)) + _pb(14, "no luck") + other + mine
	var t := Recorder.tell(raw)
	check(t.size() == 5, "wrong number of lines: %s" % [t])
	check(t[0] == "SIGSEGV SEGV_MAPERR at address 0x10", t[0])
	check(t[2] == "thread: GLThread 51", t[2])
	check(t[3] == "#0 libGLESv2_adreno.so +0x1234", t[3])
	check(t[4] == "#1 libgodot_android.so draw()+0x99", t[4])
	check(Recorder.fields(_pb(1, -1))[0][1] == -1, "a negative number is read wrongly")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 400:                                   # damage must never stop the start
		var b := raw.slice(0, rng.randi_range(0, raw.size()))
		if b.size() > 0: b[rng.randi() % b.size()] = rng.randi() % 256
		Recorder.tell(b)
	check(true, "")
