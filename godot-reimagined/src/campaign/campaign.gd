class_name Campaign
extends RefCounted
## One pilot's progress on one drive. The state is a plain Dictionary so it saves as JSON;
## every rule about unlocking, rewards, grades, prices and sector generation lives here.

const VERSION := 1
const SECTORS := 12
const DISKS_NEEDED := 4
const GRADES := ["C", "B", "A", "S"]
## Seconds a tidy flight takes, by mission family (used for grades only).
## Seconds a good flight takes. Bosses and duels keep the smaller sheet, the rest got wider.
const PAR := {"normal": 135.0, "rescue": 150.0, "repair": 140.0, "race": 130.0, "courier": 170.0, "blackhole": 230.0, "scan": 140.0, "duel": 120.0, "defrag": 110.0, "boss": 260.0}


# ------------------------------------------------------------------ creating

## o: pilot, team, drive, difficulty (id), ship (spec with id), names (CUSTOM only), seed.
static func create(o: Dictionary) -> Dictionary:
	var team := str(o.get("team", "Menders"))
	var rel := {}
	for t in Book.factions():
		rel[t] = float(Book.factions()[team]["bias"].get(t, 0))
	rel[team] = 100.0
	var seed_value := int(o.get("seed", randi() % 1000000))
	var drive := str(o.get("drive", "SYSTEM"))
	var c := {
		"v": VERSION, "pilot": clean_pilot(str(o.get("pilot", ""))), "team": team, "drive": drive,
		"difficulty": str(o.get("difficulty", "standard")), "seed": seed_value, "ship": (o["ship"] as Dictionary).duplicate(true),
		"wallet": {"credits": 0, "missiles": 5, "laser": 1, "armor": 1, "warrant": 0, "relations": rel, "salvage": {"alloy": 0, "circuits": 0, "data": 0}, "discoveries": 0},
		"upgrades": {}, "components": {}, "rare": {}, "liveries": {"stock": true},
		"dirs": build_dirs(drive, o.get("names", []), seed_value),
		"stats": {"sorties": 0, "wins": 0, "losses": 0, "kills": 0, "files": 0, "time": 0.0, "helped": 0},
		"finished": false, "created": Time.get_unix_time_from_system(), "played": Time.get_unix_time_from_system()}
	for id in Book.stat_ids():
		c["upgrades"][id] = 0
	c["wallet"]["missiles"] = 5 + int(perf(c)["rack"])
	return c


static func clean_pilot(text: String) -> String:
	var t := text.strip_edges().left(14)
	return t if t != "" else "Operator"


static func clean_name(text: String, index: int) -> String:
	var out := ""
	for ch in text.strip_edges().to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch in ["_", "-"]:
			out += ch
		elif ch == " ":
			out += "_"
	out = out.left(12)
	return out if out != "" else "SECTOR_%02d" % (index + 1)


static func build_dirs(drive: String, names: Array, seed_value: int) -> Array:
	var book := Book.campaign()
	var d: Dictionary = book["drives"].get(drive, book["drives"]["SYSTEM"])
	var out := []
	for i in SECTORS:
		var kind := str(book["plan"][i])
		var name_ := str(d["names"][i])
		if drive == "CUSTOM" and i < SECTORS - 1 and i < names.size():
			name_ = clean_name(str(names[i]), i)
		out.append({"name": name_, "kind": kind, "place": str(book["place"][i]), "theme": theme_for(name_, i), "biome": str(d["biomes"][i]),
			"threat": 1 + i / 3, "files": 0 if kind in book["no_files"] else 4 + i / 2, "seed": (seed_value * 131 + i * 7919 + 17) % 1000003,
			"disk": "waiting" if book["disk"].has(str(i)) else "", "cleared": false, "grade": -1, "best": 0.0, "runs": 0})
	return out


## Directory names steer who lives there and what the salvage bonus is.
static func theme_for(name_: String, index: int) -> String:
	var n := name_.to_upper()
	for rule in [["system", ["WINDOWS", "SYSTEM", "DRIVER", "FONT", "PROGRAM", "TOOLS", "KERNEL", "WORK"]], ["games", ["GAME", "ARCADE", "RPG", "SIM", "STRATEGY", "MOD", "DEMO", "CLASSIC", "INDIE"]],
			["media", ["MUSIC", "MEDIA", "PHOTO", "PICTURE", "MOVIE", "SCREEN", "SAMPLE"]], ["archive", ["ARCHIVE", "BACKUP", "ZIP", "BOOK", "OLD", "VAULT", "PROJECT", "DOCUMENT"]],
			["recycle", ["RECYC", "TEMP", "TRASH", "MISC"]], ["internet", ["CACHE", "WEB", "INTERNET", "DOWNLOAD", "DESKTOP"]]]:
		for word in rule[1]:
			if n.contains(word):
				return rule[0]
	return ["system", "games", "media", "archive", "recycle", "internet"][index % 6]


# ------------------------------------------------------------------ reading

static func drive_info(c: Dictionary) -> Dictionary:
	return Book.campaign()["drives"].get(c["drive"], Book.campaign()["drives"]["SYSTEM"])


static func path_of(c: Dictionary, i: int) -> String:
	return "%s\\%s" % [drive_info(c)["letter"], c["dirs"][i]["name"]]


static func note_of(c: Dictionary, i: int) -> String:
	return str(drive_info(c)["notes"][i])


static func disks(c: Dictionary) -> int:
	var n := 0
	for d in c["dirs"]:
		if d["disk"] == "taken": n += 1
	return n


static func cleared(c: Dictionary) -> int:
	var n := 0
	for d in c["dirs"]:
		if d["cleared"]: n += 1
	return n


static func locked(c: Dictionary, i: int) -> bool:
	return c["dirs"][i]["kind"] == "boss" and disks(c) < DISKS_NEEDED


## The sector Nib recommends next: first uncleared one, then any disk left behind, then the boss.
static func suggested(c: Dictionary) -> int:
	for i in SECTORS:
		if not c["dirs"][i]["cleared"] and not locked(c, i):
			return i
	for i in SECTORS:
		if c["dirs"][i]["disk"] == "waiting":
			return i
	return -1


static func difficulty(id: String) -> Dictionary:
	for d in Book.campaign()["difficulties"]:
		if d["id"] == id: return d
	return Book.campaign()["difficulties"][1]


static func reward_of(c: Dictionary, i: int) -> Dictionary:
	var d: Dictionary = c["dirs"][i]
	var r := {"credits": 0, "alloy": 0, "circuits": 0, "data": 0}
	var base: Dictionary = Book.mission(d["kind"])["reward"]
	for k in r: r[k] = int(base.get(k, 0))
	if d["cleared"]:                                   # a patrol of a safe sector pays less
		return {"credits": roundi(r["credits"] * 0.4), "alloy": 0, "circuits": 0, "data": 0}
	var extra := str(Book.campaign()["themes"][d["theme"]]["bonus"])
	if extra != "": r[extra] += 1
	return r


# ------------------------------------------------------------------ ship

static func perf(c: Dictionary) -> Dictionary:
	return Blueprint.compute(c["ship"], c["upgrades"], c["components"], c["rare"])


## Paint in use: the hull's own, a bought livery, or a workshop ship's own colours.
static func livery(c: Dictionary) -> Array:
	var ship: Dictionary = c["ship"]
	var id := str(ship.get("livery_id", "stock"))
	var all: Dictionary = Book.campaign()["liveries"]
	if id != "stock" and all.has(id) and all[id].has("colors"):
		return all[id]["colors"]
	return ship.get("livery", ["#dc3b2c", "#fbf0d8", "#eaa93a"])


static func ship_spec(id: String) -> Dictionary:
	var h := Book.hull(id)
	return {"id": id, "name": h["name"], "role": h["role"], "kit": h["kit"], "radius": h["radius"], "side": h["side"], "desc": h["desc"], "stats": h["stats"].duplicate(), "modules": h["modules"].duplicate(),
		"livery": h.get("livery", ["#dfe6ee", "#8c94a4", "#ffb347"]), "livery_id": "stock"}


## Hulls a crew may fly: the five open designs plus the crew's own ship.
static func hulls_for(team: String) -> Array:
	var out := []
	for id in Book.hulls()["order"]:
		var h: Dictionary = Book.hulls()["hulls"][id]
		if not h.has("team") or h["team"] == team:
			out.append(ship_spec(id))
	out.sort_custom(func(a, b): return int(Book.hull(a["id"]).has("team")) > int(Book.hull(b["id"]).has("team")))
	return out


# ------------------------------------------------------------------ shop

static func upgrade_cost(stat: String, level: int) -> int:
	return roundi(float(Book.campaign()["upgrades"][stat]) * pow(float(Book.campaign()["upgrade_growth"]), level))


static func _pay(c: Dictionary, cost: int) -> bool:
	if cost > int(c["wallet"]["credits"]):
		return false
	c["wallet"]["credits"] = int(c["wallet"]["credits"]) - cost
	return true


static func buy_upgrade(c: Dictionary, stat: String) -> bool:
	var level := int(c["upgrades"].get(stat, 0))
	if level >= int(Book.campaign()["upgrade_max"]) or not _pay(c, upgrade_cost(stat, level)):
		return false
	c["upgrades"][stat] = level + 1
	return true


static func buy_component(c: Dictionary, id: String) -> bool:
	if c["components"].get(id, false) or not _pay(c, int(Book.engineering()["components"][id]["cost"])):
		return false
	c["components"][id] = true
	return true


static func buy_rare(c: Dictionary, id: String) -> bool:
	var r: Dictionary = Book.engineering()["rare"][id]
	if c["rare"].get(id, false) or disks(c) < int(r["disks"]) or not _pay(c, int(r["cost"])):
		return false
	c["rare"][id] = true
	return true


static func can_paint(c: Dictionary, id: String) -> bool:
	var cost: Dictionary = Book.campaign()["liveries"][id]["cost"]
	for k in cost:
		if int(c["wallet"]["salvage"].get(k, 0)) < int(cost[k]): return false
	return true


static func buy_livery(c: Dictionary, id: String) -> bool:
	if not c["liveries"].get(id, false):
		if not can_paint(c, id): return false
		var cost: Dictionary = Book.campaign()["liveries"][id]["cost"]
		for k in cost:
			c["wallet"]["salvage"][k] = int(c["wallet"]["salvage"][k]) - int(cost[k])
		c["liveries"][id] = true
	c["ship"]["livery_id"] = id
	return true


## Between sorties the Tinker's shop is always open. The hull and tank come back full anyway.
static func refit(c: Dictionary) -> Array:
	var w: Dictionary = c["wallet"]
	return [
		{"id": "laser", "icon": "gun", "label": "Gun level %d" % (int(w["laser"]) + 1), "detail": "+2 damage, faster shots", "cost": 80 * int(w["laser"])},
		{"id": "armor", "icon": "shield", "label": "Armour level %d" % (int(w["armor"]) + 1), "detail": "+12 hull", "cost": 90 * int(w["armor"])},
		{"id": "darts", "icon": "dart", "label": "Three paper darts", "detail": "%d aboard" % int(w["missiles"]), "cost": 30},
		{"id": "warrant", "icon": "law", "label": "Settle the warrant", "detail": "Level %d" % int(w["warrant"]), "cost": int(w["warrant"]) * 2}]


static func buy_refit(c: Dictionary, id: String) -> bool:
	for o in refit(c):
		if o["id"] == id:
			if int(o["cost"]) <= 0 or not _pay(c, int(o["cost"])): return false
			var w: Dictionary = c["wallet"]
			match id:
				"laser": w["laser"] = int(w["laser"]) + 1
				"armor": w["armor"] = int(w["armor"]) + 1
				"darts": w["missiles"] = int(w["missiles"]) + 3
				"warrant": w["warrant"] = 0
			return true
	return false


static func gift_cost(c: Dictionary, team: String) -> int:
	return 45 + roundi(maxf(0.0, float(c["wallet"]["relations"].get(team, 0.0))) * 1.5)


static func send_gift(c: Dictionary, team: String) -> bool:
	var rel: Dictionary = c["wallet"]["relations"]
	if team == c["team"] or float(rel.get(team, 0.0)) >= 100.0 or not _pay(c, gift_cost(c, team)):
		return false
	rel[team] = clampf(float(rel.get(team, 0.0)) + 12.0, -100.0, 100.0)
	return true


static func standing(value: float) -> String:
	if value >= 60.0: return "Allied"
	if value >= 25.0: return "Friendly"
	if value > -10.0: return "Neutral"
	if value > -25.0: return "Wary"
	return "Hostile"


# ------------------------------------------------------------------ sorties

## What Flight.prepare() needs for sector `i`.
static func sortie(c: Dictionary, i: int) -> Dictionary:
	var d: Dictionary = c["dirs"][i]
	var ship: Dictionary = c["ship"]
	var wallet: Dictionary = c["wallet"].duplicate(true)
	wallet["disks"] = disks(c)
	return {"calm": 6.0, "seed": int(d["seed"]) + int(d["runs"]) * 977, "kind": d["kind"], "threat": int(d["threat"]), "difficulty": float(difficulty(c["difficulty"])["value"]), "is_space": d["place"] == "space",
		"files": int(d["files"]), "name": d["name"], "theme": d["theme"], "biome": d["biome"], "team": c["team"], "pilot": c["pilot"], "kit": ship["kit"], "radius": ship["radius"],
		"modules": ship["modules"], "perf": perf(c), "disk": d["disk"] == "waiting", "wallet": wallet}


static func endless_sortie(ship: Dictionary, diff: String, team: String, pilot: String) -> Dictionary:
	var spaces := ["verdigris", "cobalt_deep", "rosefire", "chorus_veil", "amber_index", "tidal_reach", "aurora_fold", "silver_line"]
	var seed_value := randi() % 1000000
	return {"seed": seed_value, "kind": "endless", "threat": 1, "difficulty": float(difficulty(diff)["value"]), "is_space": true, "files": 0, "name": "RECYCLE BIN", "theme": "recycle",
		"biome": spaces[seed_value % spaces.size()], "team": team, "pilot": pilot, "kit": ship["kit"], "radius": ship["radius"], "modules": ship["modules"], "perf": Blueprint.compute(ship), "disk": false,
		"wallet": {"credits": 0, "missiles": 5 + int(Blueprint.compute(ship)["rack"]), "laser": 1, "armor": 1, "warrant": 0, "relations": {}, "salvage": {"alloy": 0, "circuits": 0, "data": 0}}}


## Points out of 100 and why. `max_hull` is what the ship flew with.
static func grade(kind: String, res: Dictionary, max_hull: float, wanted_disk: bool) -> Dictionary:
	var s: Dictionary = res["stats"]
	var cuts := []
	var over := float(res["time"]) / float(PAR.get(kind, 120.0)) - 1.0
	if over > 0.0: cuts.append(["Slow flight", minf(26.0, over * 26.0)])
	var hurt := float(s["damage"]) / maxf(1.0, max_hull)
	if hurt > 0.15: cuts.append(["Damage taken", minf(26.0, (hurt - 0.15) * 20.0)])
	if int(s["lost"]) > 0: cuts.append(["Files lost", minf(24.0, 8.0 * int(s["lost"]))])
	if int(s["crimes"]) > 0: cuts.append(["Crimes", minf(30.0, 10.0 * int(s["crimes"]))])
	if int(res["placed"]) > 1: cuts.append(["Finished behind", 14.0 * (int(res["placed"]) - 1)])
	elif wanted_disk and not res["disk"]: cuts.append(["Master Disk left behind", 20.0])
	var points := 100.0
	for q in cuts: points -= q[1]
	if int(s["helped"]) > 0: points += 5.0
	points = clampf(points, 0.0, 100.0)
	var g := 3 if points >= 88.0 else (2 if points >= 72.0 else (1 if points >= 54.0 else 0))
	return {"points": points, "grade": g, "cuts": cuts}


## Books a finished sortie into the campaign. Losing or abandoning restores the launch state.
static func settle(c: Dictionary, i: int, res: Dictionary) -> Dictionary:
	var d: Dictionary = c["dirs"][i]
	var st: Dictionary = c["stats"]
	st["sorties"] = int(st["sorties"]) + 1
	st["time"] = float(st["time"]) + float(res["time"])
	st["kills"] = int(st["kills"]) + int(res["stats"]["kills"])
	c["played"] = Time.get_unix_time_from_system()
	var out := {"won": res["won"], "index": i, "before": int(c["wallet"]["credits"]), "lines": [], "salvage": {"alloy": 0, "circuits": 0, "data": 0}, "grade": -1, "relations": [], "disk": false, "first": false, "ending": false, "unlocked": false}
	if not res["won"]:
		if not res["abandoned"]: st["losses"] = int(st["losses"]) + 1
		return out
	st["wins"] = int(st["wins"]) + 1
	st["files"] = int(st["files"]) + int(res["stats"]["files"])
	st["helped"] = int(st["helped"]) + int(res["stats"]["helped"])
	var old: Dictionary = c["wallet"]
	var new_: Dictionary = res["wallet"]
	for t in new_["relations"]:
		var a := float(old["relations"].get(t, 0.0))
		var b := float(new_["relations"][t])
		if absf(b - a) >= 1.0: out["relations"].append([t, a, b])
	new_.erase("disks")
	var tally: Dictionary = res["tally"]
	var locked_before := locked(c, SECTORS - 1)
	var max_hull := float(perf(c)["max_hull"]) + (int(old["armor"]) - 1) * 12.0
	c["wallet"] = new_
	# the pay slip
	var lines: Array = out["lines"]
	if int(res["files_total"]) > 0:
		lines.append(["file", "Files recovered", "%d of %d" % [int(res["stats"]["files"]), int(res["files_total"])], int(tally["files"])])
	elif int(tally["files"]) > 0:
		lines.append(["file", "Files recovered", str(int(res["stats"]["files"])), int(tally["files"])])
	if int(tally["bounty"]) > 0: lines.append(["swords", "Bounties", "%d" % int(res["stats"]["kills"]), int(tally["bounty"])])
	if int(tally["found"]) > 0: lines.append(["star", "Found adrift", "", int(tally["found"])])
	if int(tally["bonus"]) > 0: lines.append(["flag" if d["kind"] == "race" else "mail", "Prize money" if d["kind"] == "race" else "Delivery bonus", "", int(tally["bonus"])])
	if int(tally["spent"]) > 0: lines.append(["tinker", "Spent on the way", "", -int(tally["spent"])])
	var first: bool = not d["cleared"]
	var pay := reward_of(c, i)
	out["first"] = first
	lines.append(["folder", "Sector pay" if first else "Patrol pay", "", int(pay["credits"])])
	c["wallet"]["credits"] = int(c["wallet"]["credits"]) + int(pay["credits"])
	for k in ["alloy", "circuits", "data"]:
		out["salvage"][k] = int(tally["salvage"].get(k, 0)) + int(pay[k])
		c["wallet"]["salvage"][k] = int(c["wallet"]["salvage"].get(k, 0)) + int(pay[k])
	# grade: every step up from the best so far pays once
	var g := grade(d["kind"], res, max_hull, d["disk"] == "waiting")
	out["grade"] = g["grade"]
	out["points"] = g["points"]
	out["cuts"] = g["cuts"]
	out["old_grade"] = int(d["grade"])
	var steps := maxi(0, int(g["grade"]) - maxi(0, int(d["grade"])))
	if steps > 0:
		var extra := steps * (8 + 4 * int(d["threat"]))
		lines.append(["trophy", "Grade %s" % GRADES[g["grade"]], "", extra])
		c["wallet"]["credits"] = int(c["wallet"]["credits"]) + extra
	d["grade"] = maxi(int(d["grade"]), int(g["grade"]))
	d["cleared"] = true
	d["runs"] = int(d["runs"]) + 1
	if float(d["best"]) <= 0.0 or float(res["time"]) < float(d["best"]):
		d["best"] = float(res["time"])
	if res["disk"] and d["disk"] == "waiting":
		d["disk"] = "taken"
		out["disk"] = true
	out["unlocked"] = locked_before and not locked(c, SECTORS - 1)
	if d["kind"] == "boss" and not c["finished"]:
		c["finished"] = true
		out["ending"] = true
	out["after"] = int(c["wallet"]["credits"])
	return out


# ------------------------------------------------------------------ validation

## Turns whatever was read from disk into a usable state, or {} when it cannot be one.
static func validate(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not raw.has("dirs") or not raw["dirs"] is Array or not raw.has("drive"):
		return {}
	if int(_num(raw.get("v"), 0)) > VERSION:
		return {}                                     # written by a newer game: leave it alone
	var team := str(raw.get("team", ""))
	if not Book.factions().has(team) or not Book.factions()[team].get("playable", true):
		team = "Menders"
	var drive := str(raw["drive"])
	if not Book.campaign()["drives"].has(drive):
		return {}
	var names := []
	for d in raw["dirs"]:
		names.append(str(d.get("name", "")) if d is Dictionary else "")
	var ship := clean_ship(raw.get("ship"), team)
	var c := create({"pilot": str(raw.get("pilot", "")), "team": team, "drive": drive, "names": names, "seed": int(_num(raw.get("seed"), 1)), "ship": ship,
		"difficulty": difficulty(str(raw.get("difficulty", "")))["id"]})
	var w: Dictionary = raw["wallet"] if raw.get("wallet") is Dictionary else {}
	for k in ["credits", "missiles", "laser", "armor", "warrant", "discoveries"]:
		c["wallet"][k] = clampi(int(_num(w.get(k), c["wallet"][k])), 1 if k in ["laser", "armor"] else 0, 9999999 if k == "credits" else (99 if k in ["laser", "armor"] else 999))
	if w.get("salvage") is Dictionary:
		for k in c["wallet"]["salvage"]: c["wallet"]["salvage"][k] = clampi(int(_num(w["salvage"].get(k), 0)), 0, 9999)
	if w.get("relations") is Dictionary:
		for t in c["wallet"]["relations"]: c["wallet"]["relations"][t] = clampf(_num(w["relations"].get(t), c["wallet"]["relations"][t]), -100.0, 100.0)
	if raw.get("upgrades") is Dictionary:
		for id in c["upgrades"]: c["upgrades"][id] = clampi(int(_num(raw["upgrades"].get(id), 0)), 0, int(Book.campaign()["upgrade_max"]))
	for q in [["components", Book.engineering()["components"]], ["rare", Book.engineering()["rare"]], ["liveries", Book.campaign()["liveries"]]]:
		if raw.get(q[0]) is Dictionary:
			for id in raw[q[0]]:
				if q[1].has(id) and raw[q[0]][id] is bool and raw[q[0]][id]: c[q[0]][id] = true
	if raw.get("stats") is Dictionary:
		for k in c["stats"]:
			var v := maxf(0.0, _num(raw["stats"].get(k), 0.0))
			c["stats"][k] = v if k == "time" else int(v)
	for i in SECTORS:
		var s: Variant = raw["dirs"][i] if i < raw["dirs"].size() else null
		if s is Dictionary:
			var d: Dictionary = c["dirs"][i]
			d["cleared"] = s.get("cleared") is bool and s["cleared"]
			d["grade"] = clampi(int(_num(s.get("grade"), -1)), -1, 3) if d["cleared"] else -1
			d["best"] = maxf(0.0, _num(s.get("best"), 0.0))
			d["runs"] = clampi(int(_num(s.get("runs"), 0)), 0, 9999)
			if d["disk"] != "" and str(s.get("disk")) == "taken": d["disk"] = "taken"
	c["finished"] = raw.get("finished") is bool and raw["finished"]
	for k in ["created", "played"]: c[k] = _num(raw.get(k), c[k])
	return c


static func _num(v: Variant, fallback: float) -> float:
	return float(v) if (v is float or v is int) and is_finite(float(v)) else fallback


## Any ship description, checked against the workshop's rules.
static func clean_ship(raw: Variant, team := "") -> Dictionary:
	var src: Dictionary = raw if raw is Dictionary else {}
	var base_id := str(src.get("base", src.get("id", "red_falcon")))
	if not Book.hulls()["hulls"].has(base_id):
		base_id = "red_falcon"
	var out := ship_spec(base_id)
	if team != "" and Book.hull(base_id).has("team") and Book.hull(base_id)["team"] != team and not src.has("base"):
		out = ship_spec("red_falcon")
	if Book.campaign()["liveries"].has(str(src.get("livery_id", ""))):
		out["livery_id"] = str(src["livery_id"])
	if src.has("base"):                                # a workshop design
		out["base"] = base_id
		out["id"] = str(src.get("id", "custom")).left(40)
		out["name"] = clean_ship_name(str(src.get("name", "")))
		out["role"] = "Workshop"
		out["desc"] = "Your own design on a %s frame." % Book.hull(base_id)["name"]
		var eng := Book.engineering()
		var total := 0
		if src.get("stats") is Dictionary:
			for id in Book.stat_ids():
				var v := clampi(int(_num(src["stats"].get(id), 1)), 1, int(eng["cap"]))
				out["stats"][id] = v
		for id in Book.stat_ids(): total += int(out["stats"][id])
		if total > int(eng["budget"]):
			out["stats"] = ship_spec(base_id)["stats"]
		if src.get("modules") is Dictionary:
			for slot in eng["modules"]:
				if eng["modules"][slot].has(str(src["modules"].get(slot, ""))): out["modules"][slot] = str(src["modules"][slot])
		out["side"] = clampi(int(_num(src.get("side"), out["side"])), 0, 2)
		if src.get("livery") is Array and src["livery"].size() == 3:
			var cols := []
			for q in src["livery"]:
				cols.append("#" + Color(str(q)).to_html(false) if Color.html_is_valid(str(q)) else "#dfe6ee")
			out["livery"] = cols
		if src.get("drawing") is String and src["drawing"] != "":
			var own := Sketch.from_code(src["drawing"])
			if own.usable():
				out["drawing"] = own.code()                # kept even while a stock frame is in use
				out["drawn"] = src.get("drawn") is bool and src["drawn"]
				if out["drawn"]:
					out["kit"] = "hull:" + ModelBank.DRAWN + out["drawing"]
					out["radius"] = 18
					out["livery"] = own.livery()
					out["desc"] = "Drawn by hand, cut out and folded. There is no other like it."
	return out


static func clean_ship_name(text: String) -> String:
	var t := text.strip_edges().left(18)
	return t if t != "" else "Unnamed Fold"
