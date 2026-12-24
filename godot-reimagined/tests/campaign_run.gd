extends SceneTree
## Plays a whole campaign with the navigator at the controls: launch, settle, spend, repeat.
## Proves the campaign can be finished from an empty wallet, and prints the economy.
##   godot --headless --path . --script res://tests/campaign_run.gd -- --drive=SYSTEM --team=Menders --diff=standard --seed=5 --skill=0.85 --hull=red_falcon

const Playtest := preload("res://tests/playtest.gd")


func _init() -> void:
	var opt := {"drive": "SYSTEM", "team": "Menders", "diff": "standard", "seed": "5", "skill": "0.85", "hull": "red_falcon", "tries": "6", "v": "1"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2: opt[kv[0]] = kv[1]
	var c := Campaign.create({"pilot": "Bot", "team": opt["team"], "drive": opt["drive"], "difficulty": opt["diff"], "seed": int(opt["seed"]), "ship": Campaign.ship_spec(opt["hull"])})
	var guard := 0
	var fails := 0
	while not c["finished"] and guard < 60:
		guard += 1
		var i := Campaign.suggested(c)
		if i < 0: break
		var res := fly(c, i, float(opt["skill"]))
		var rep := Campaign.settle(c, i, res)
		if res["won"]:
			if opt["v"] == "1":
				var pay := []
				for l in rep["lines"]: pay.append("%s %d" % [l[1], l[3]])
				print("%2d %-12s %-9s t%d %4ds  grade %s %3d %s  credits %d -> %d  [%s]%s" % [i, c["dirs"][i]["name"], c["dirs"][i]["kind"], c["dirs"][i]["threat"], roundi(res["time"]), Campaign.GRADES[rep["grade"]], roundi(rep["points"]),
					rep["cuts"].map(func(q): return "%s -%d" % [q[0], roundi(q[1])]), rep["before"], rep["after"], ", ".join(pay), "  DISK" if rep["disk"] else ""])
		else:
			fails += 1
			if opt["v"] == "1": print("%2d %-12s %-9s LOST after %ds (%s)" % [i, c["dirs"][i]["name"], c["dirs"][i]["kind"], roundi(res["time"]), res["reason"]])
			c["dirs"][i]["runs"] = int(c["dirs"][i]["runs"]) + 1      # the bot would repeat itself on the same seed
		spend(c)
	var ups := 0
	for k in c["upgrades"]: ups += int(c["upgrades"][k])
	print("%s %s %s: %s after %d sorties, %d lost, %d min; upgrades %d, gun %d, armour %d, credits %d, warrant %d, disks %d, relations %s" % [opt["drive"], opt["team"], opt["diff"], "FINISHED" if c["finished"] else "NOT FINISHED", guard, fails,
		roundi(float(c["stats"]["time"]) / 60.0), ups, c["wallet"]["laser"], c["wallet"]["armor"], c["wallet"]["credits"], c["wallet"]["warrant"], Campaign.disks(c), c["wallet"]["relations"].values().map(func(x): return roundi(x))])
	quit(0 if c["finished"] else 1)


static func fly(c: Dictionary, i: int, skill: float) -> Dictionary:
	var sim := SectorSim.new()
	sim.setup(Campaign.sortie(c, i))
	var nav := Navigator.new()
	nav.skill = skill
	var inp := PilotInput.new()
	while not sim.over and sim.t < 480.0:
		if not sim.choice.is_empty():
			var ids: Array = sim.choice["options"].map(func(o): return o["id"])
			var want: String = {"crane": "fight", "rematch": "again", "vendor": "leave", "quarantine": "purge"}.get(sim.choice["kind"], ids[0])
			if not sim.answer(want): sim.answer("leave")
		nav.drive(sim, inp, SectorSim.TICK)
		sim.step(inp)
		sim.events.clear()
	var m := sim.mission
	var out := {"won": sim.won, "abandoned": false, "reason": sim.reason if sim.over else "out of time", "kind": sim.kind, "wallet": sim.wallet.duplicate(true), "tally": sim.tally.duplicate(true), "stats": sim.stats.duplicate(true), "time": sim.t - (sim.mission.spare if sim.mission else 0.0),
		"files_total": sim.files_total, "disk": m.disk_taken, "bonus": m.bonus, "placed": m.placed, "health": sim.player.health()}
	sim.dispose()
	return out


static func spend(c: Dictionary) -> void:
	while true:
		var best := ""
		var low := 1 << 30
		for id in ["power", "hull", "cooling", "speed", "acceleration", "turn", "reactor"]:
			var n := int(c["upgrades"][id])
			if n < 5 and Campaign.upgrade_cost(id, n) < low:
				low = Campaign.upgrade_cost(id, n)
				best = id
		var refit := Campaign.refit(c)
		if refit[1]["cost"] < low: best = "armor"; low = refit[1]["cost"]
		if refit[0]["cost"] < low: best = "laser"; low = refit[0]["cost"]
		if int(c["wallet"]["missiles"]) < 5: best = "darts"; low = 30
		if best == "" or low > int(c["wallet"]["credits"]): return
		if best in ["armor", "laser", "darts"]: Campaign.buy_refit(c, best)
		else: Campaign.buy_upgrade(c, best)
