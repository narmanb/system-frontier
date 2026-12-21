class_name Blueprint
extends RefCounted
## Turns a ship's stats, modules and campaign upgrades into flight and combat numbers.
## The formulas are the verified System Frontier engineering model (see docs/PARITY.md);
## scanner range and rack capacity, computed but unused before, now have effects in play.


static func effective_stats(base: Dictionary, upgrades := {}, components := {}) -> Dictionary:
	var out := {}
	var step := float(Book.campaign()["upgrade_step"])
	for id in Book.stat_ids():
		out[id] = float(base.get(id, 5)) + float(upgrades.get(id, 0)) * step
	var comps: Dictionary = Book.engineering()["components"]
	for id in components:
		if components[id] and comps.has(id) and comps[id].has("stat"):
			out[comps[id]["stat"]] += float(comps[id]["amount"])
	return out


static func compute(spec: Dictionary, upgrades := {}, components := {}, rare := {}) -> Dictionary:
	var eng := Book.engineering()
	var mods: Dictionary = eng["modules"]
	var s := effective_stats(spec["stats"], upgrades, components)
	var pick := {}
	for slot in mods:
		var want := str(spec["modules"].get(slot, ""))
		pick[slot] = mods[slot][want] if mods[slot].has(want) else mods[slot].values()[0]
	var side := int(spec.get("side", 0))
	var module_mass := 0.0
	var demand := 20.0
	for slot in pick:
		module_mass += float(pick[slot]["mass"])
		demand += float(pick[slot]["power"])
	var mass: float = 46.0 + s["hull"] * 3.2 + s["tank"] * 1.4 + s["power"] * 1.2 + module_mass + side * 4.0
	var comp: Dictionary = eng["components"]
	if components.get("lightweight", false):
		mass *= float(comp["lightweight"]["mass"])
	var capacity: float = 22.0 + s["reactor"] * 10.0
	var pf := clampf(capacity / maxf(1.0, demand), 0.58, 1.0)
	var over := 1.0 - pf
	var critical := clampf((2.0 / 3.0 - pf) / (2.0 / 3.0 - 0.58), 0.0, 1.0)
	var weapon_pf := 1.0 - over * 0.72
	var rare_def: Dictionary = eng["rare"]
	var prim: Dictionary = pick["primary"]
	var cooling: float = (8.0 + s["cooling"] * 2.6) * weapon_pf * (float(rare_def["heatsink"]["cooling"]) if rare.get("heatsink", false) else 1.0)
	var passive: float = (1.0 + s["inertia"] * 0.6) / 100.0
	return {
		"stats": s, "mass": mass, "demand": demand, "capacity": capacity, "power_factor": pf, "side": side,
		"max_speed": (150.0 + s["speed"] * 27.0) * (float(rare_def["overdrive"]["speed"]) if rare.get("overdrive", false) else 1.0) * (1.0 - critical * 0.15),
		"accel": (72.0 + s["acceleration"] * 14.0) * clampf(82.0 / mass, 0.68, 1.12) * (1.0 + side * 0.14) * (1.0 - over * 0.72),
		"turn": (1.45 + s["turn"] * 0.205) * clampf(94.0 / mass, 0.72, 1.13) * (1.0 - over * 0.43),
		"coast_drag": pow(1.0 - passive, 1.0 / 60.0),
		"max_hull": 65.0 + s["hull"] * 15.0 + float(pick["defense"].get("hull", 0)),
		"max_fuel": 70.0 + s["tank"] * 20.0,
		"burn": maxf(0.42, (1.55 - s["economy"] * 0.11) * float(pick["utility"].get("fuel", 1.0)) * (1.0 + side * 0.08) * (float(comp["recycler"]["fuel"]) if components.get("recycler", false) else 1.0)),
		"damage": (5.0 + s["power"] * 2.2) * float(prim["damage"]),
		"fire_interval": maxf(0.105, (0.36 - s["cooling"] * 0.022) * float(prim["cooldown"])) / weapon_pf,
		"cooling": cooling,
		"heat": 14.0 * float(prim["heat"]),
		"rack": int(pick["secondary"].get("missiles", 0)),
		"missile_damage": float(pick["secondary"].get("missile_damage", 1.0)),
		"shield": float(pick["defense"].get("shield", 0)) + (float(rare_def["lattice"]["shield"]) if rare.get("lattice", false) else 0.0),
		"shield_rate": (2.0 + s["reactor"] * 0.35) * pf,
		"cloak": float(pick["defense"].get("cloak", 0)) * pf,
		"repair": float(pick["utility"].get("repair", 0)) * pf,
		"pickup": 27.0 + float(pick["utility"].get("pickup", 0)) * pf,
		"salvage": 1.0 + (float(pick["scanner"].get("salvage", 1.0)) - 1.0) * pf,
		"radar": 1.0 + (float(pick["scanner"].get("range", 1.0)) - 1.0) * pf,
	}


static func rating(p: Dictionary) -> Dictionary:
	## 0..1 bars for the ship picker.
	return {
		"Speed": clampf((p["max_speed"] - 180.0) / 260.0, 0.05, 1.0),
		"Handling": clampf((p["turn"] - 1.4) / 2.2 * 0.7 + (p["accel"] - 80.0) / 180.0 * 0.3, 0.05, 1.0),
		"Armour": clampf((p["max_hull"] + p["shield"] * 0.8 - 70.0) / 200.0, 0.05, 1.0),
		"Firepower": clampf(p["damage"] / p["fire_interval"] / 95.0, 0.05, 1.0),
		"Endurance": clampf((p["max_fuel"] / p["burn"] - 60.0) / 260.0, 0.05, 1.0)}
