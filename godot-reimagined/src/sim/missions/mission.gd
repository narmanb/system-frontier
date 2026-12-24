class_name Mission
extends RefCounted
## Objective logic for one sector. Subclasses live next to this file, one per mission family.

var sim: SectorSim
var disk_taken := false            ## the pilot picked up this sector's Master Disk
var bonus := 0                     ## extra credits earned by doing the job well
var spare := 0.0                   ## seconds the grade does not count
var placed := 0                    ## finishing place in a race (0 = not a race)


static func create(kind: String) -> Mission:
	var file := {"normal": "recovery", "blackhole": "black_hole"}.get(kind, kind) as String
	var path := "res://src/sim/missions/%s.gd" % file
	return (load(path) as GDScript).new()


func setup() -> void: pass
func step(_dt: float) -> void: pass
func dispose() -> void: pass

## Short progress text for the status bar.
func status() -> String: return ""

## Orders checklist: [{"text": String, "done": bool}].
func steps() -> Array: return []

## Where to go next: {"pos", "r", "hold", "label", "ship"} or empty.
func target() -> Dictionary: return {}

func can_leave() -> bool: return true
func farewell() -> String: return "Sector cleared."
func answer(_kind: String, _id: String, _data: Dictionary) -> bool: return true
func on_wreck(_s: Craft, _mine: bool) -> void: pass
func on_file_gone(_f: LooseFile, _how: String) -> void: pass

func on_disk() -> void:
	disk_taken = true
	sim.tell("disk", {"pos": sim.player.pos})


## Ships whose mind is "racer", "courier", "tinker" or "boss" are flown by the mission.
func drive(s: Craft, dt: float) -> void:
	match s.boss:
		"blot": Blot.step(sim, s, dt)
		"splotch": Blot.splotch(sim, s, dt)
		"crane": Crane.step(sim, s, dt)
		"chick": Crane.chick(sim, s, dt)
		"shredder": Shredder.step(sim, s, dt)


## An ambush: `n` raiders unfold around a point.
func ambush(at: Vector2, n: int, line := true) -> void:
	var team := sim._pick_raider()
	var first: Craft = null
	for i in n:
		var a := sim.rnd(0, TAU)
		var arch := "grunt" if i > 0 or sim.threat < 2 else ("skirmisher" if sim.rng.randf() < 0.6 else "raider")
		var s := sim.spawn_npc(arch, team, at + Vector2.from_angle(a) * sim.rnd(420, 560), true)
		s.a = (at - s.pos).angle()
		if first == null:
			first = s
	if line and first:
		first.greeted = true
		sim.say(first, "warn", true)


func gate_step(done: bool) -> Dictionary:
	for c in sim.pickups:
		if c.kind == "disk":
			return {"text": "Take the Master Disk", "done": false}
	return {"text": "Leave through the fold gate", "done": done and sim.leaving > 0.0}


func gate_target() -> Dictionary:
	for c in sim.pickups:
		if c.kind == "disk":
			return {"pos": c.pos, "r": 24.0, "hold": false, "label": "Master Disk"}
	return {"pos": sim.gate_pos, "r": SectorSim.GATE_R, "hold": false, "label": "Fold gate"}
