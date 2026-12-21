extends SceneTree
## Automated playtest: the navigator flies every mission family through the real simulation.
##   godot --headless --path . --script res://tests/playtest.gd -- --kinds=normal,race --runs=3 --threat=2 --diff=1.0 --hull=red_falcon --max=420

const ALL := ["normal", "rescue", "repair", "race", "courier", "blackhole", "scan", "duel", "defrag", "boss", "endless"]


func _init() -> void:
	var opt := {"kinds": ",".join(ALL), "runs": "3", "threat": "0", "diff": "1.0", "hull": "red_falcon", "max": "420", "seed": "100", "v": "0", "skill": "1.0"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	var bad := 0
	for kind in str(opt["kinds"]).split(","):
		var wins := 0
		var times := []
		var hp := []
		var notes := []
		var ticks := 0
		var used := 0
		var worst := 0.0
		for i in int(opt["runs"]):
			var r := run(kind, int(opt["seed"]) + i, int(opt["threat"]), float(opt["diff"]), str(opt["hull"]), float(opt["max"]), int(opt["v"]), float(opt["skill"]))
			wins += int(r["won"])
			times.append(roundi(r["t"]))
			hp.append(roundi(r["hull"]))
			notes.append(r["note"])
			ticks += r["ticks"]
			used += r["usec"]
			worst = maxf(worst, r["worst"])
		print("%-10s won %d/%d  time %s  hull%% %s  %s  | %.2f ms/tick, worst %.1f" % [kind, wins, int(opt["runs"]), times, hp, notes, used / 1000.0 / maxi(1, ticks), worst])
		if wins == 0 and kind != "endless":
			bad += 1
	quit(1 if bad > 0 else 0)


static func config(kind: String, seed_value: int, threat: int, diff: float, hull_id: String) -> Dictionary:
	var spec := Book.hull(hull_id)
	var camp := Book.campaign()
	var level := threat
	if level <= 0:
		level = 1 + maxi(0, (camp["plan"] as Array).find(kind)) / 3
	var disks := {"race": true, "blackhole": true, "duel": true}
	return {"seed": seed_value, "kind": kind, "threat": level, "difficulty": diff, "is_space": seed_value % 2 == 0, "files": 6, "name": "TEST",
		"team": "Menders", "pilot": "Bot", "kit": spec["kit"], "radius": spec["radius"], "modules": spec["modules"], "perf": Blueprint.compute(spec),
		"disk": disks.has(kind), "theme": "system",
		"wallet": {"credits": 120, "missiles": 8, "laser": 1 + level / 3, "armor": 1, "warrant": 0, "relations": {"Menders": 100.0, "Tatterjacks": -45.0, "Silverfish": -35.0, "Vellum": 35.0}}}


func run(kind: String, seed_value: int, threat: int, diff: float, hull_id: String, limit: float, verbose: int, skill := 1.0) -> Dictionary:
	var sim := SectorSim.new()
	sim.setup(config(kind, seed_value, threat, diff, hull_id))
	var nav := Navigator.new()
	nav.skill = skill
	var inp := PilotInput.new()
	var ticks := 0
	var worst := 0.0
	var t0 := Time.get_ticks_usec()
	while not sim.over and sim.t < limit:
		if not sim.choice.is_empty():
			var ids: Array = sim.choice["options"].map(func(o): return o["id"])
			var want: String = {"crane": "fight", "rematch": "leave", "vendor": "leave", "quarantine": "purge"}.get(sim.choice["kind"], ids[0])
			if verbose: print("  ask ", sim.choice["kind"], " -> ", want)
			if not sim.answer(want):
				sim.answer("leave")
		nav.drive(sim, inp, SectorSim.TICK)
		var a := Time.get_ticks_usec()
		sim.step(inp)
		worst = maxf(worst, (Time.get_ticks_usec() - a) / 1000.0)
		if verbose:
			for e in sim.events:
				if e["k"] in ["note", "say", "end", "crime", "boss_stage", "wave"]:
					print("  %6.1f %s %s" % [sim.t, e["k"], str(e.get("text", e.get("reason", e.get("stage", e.get("n", "")))))])
		sim.events.clear()
		ticks += 1
	var used := Time.get_ticks_usec() - t0
	var out := {"won": sim.won, "t": sim.t, "hull": sim.player.health() * 100.0, "ticks": ticks, "usec": used, "worst": worst,
		"note": "k%d d%d f%d l%d%s%s" % [sim.stats["kills"], roundi(sim.stats["damage"]), sim.stats["files"], sim.stats["lost"], " disk" if sim.mission.disk_taken else "", "" if sim.won else (" DEAD" if sim.player.dead else " " + sim.mission.status())]}
	if kind == "endless":
		out["note"] = "wave %d score %d" % [sim.mission.wave, sim.mission.score]
	sim.dispose()
	return out
