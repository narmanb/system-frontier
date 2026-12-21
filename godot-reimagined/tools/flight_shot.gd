extends Node3D
## Flies a real sector on autopilot and saves frames. Run with --fixed-fps 30.
##   godot --path . --fixed-fps 30 res://tools/flight_shot.tscn -- --kind=normal --biome=cobalt_deep --skip=6 --shots=4 --every=20 --out=/tmp/f

var opt := {"kind": "normal", "biome": "cobalt_deep", "seed": "5", "threat": "2", "skip": "4", "shots": "3", "every": "20", "out": "", "hull": "red_falcon", "q": "2", "until": "", "warm": "12", "laser": "2", "zoom": "", "hurt": "0", "crafts": "0", "near": "", "gap": "150", "idle": "0"}
var view: FlightView
var sim: SectorSim
var nav := Navigator.new()
var _n := 0
var _k := 0
var _hit := -1


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2: opt[kv[0]] = kv[1]
	sim = SectorSim.new()
	var cfg: Dictionary = load("res://tests/playtest.gd").config(opt["kind"], int(opt["seed"]), int(opt["threat"]), 1.0, opt["hull"])
	var biome: Dictionary = SectorStage.biomes()[opt["biome"]]
	cfg["is_space"] = biome["kind"] == "space"
	cfg["wallet"]["laser"] = int(opt["laser"])
	sim.setup(cfg)
	var stage := SectorStage.new()
	add_child(stage)
	stage.compute(opt["biome"], int(opt["seed"]), sim.size, sim.clearings(), int(opt["q"]))
	stage.raise()
	var inp := PilotInput.new()
	var kinds: PackedStringArray = str(opt["until"]).split(",", false)
	var limit := float(opt["skip"]) if kinds.is_empty() else 240.0
	while sim.t < limit and not sim.over:
		_answer()
		nav.drive(sim, inp, SectorSim.TICK)
		sim.step(inp)
		var hit := false
		for e in sim.events:
			if sim.t > float(opt["skip"]) and e["k"] in kinds and (not e.has("mine") or e["mine"]):
				hit = true
		if hit:
			break
		sim.events.clear()
	if opt["near"] != "":
		_visit(opt["near"])
	view = FlightView.new()
	add_child(view)
	view.begin(sim, stage, Book.hull(opt["hull"])["livery"], int(opt["q"]))
	view.intro = 1.0
	stage.reveal(1.0, Vector3.ZERO)
	if opt["idle"] == "1":
		view.pilot = func(_i: PilotInput): pass
	else:
		view.pilot = func(i: PilotInput): nav.drive(sim, i, SectorSim.TICK)
	if opt["zoom"] != "": view.base_zoom = float(opt["zoom"])
	view.zoom = view.base_zoom
	if float(opt["hurt"]) > 0.0: sim.player.hull *= 1.0 - float(opt["hurt"])
	print("start at %.1f s, %d ships, %d files, gate %s" % [sim.t, sim.ships.size(), sim.files.size(), sim.gate_open])


## Parks the ship beside the first thing of that kind: a marker, hazard, drop or ship role.
func _visit(what: String) -> void:
	var at := Vector2.INF
	for list in [sim.markers, sim.hazards, sim.pickups]:
		for o in list:
			if at == Vector2.INF and o.kind == what: at = o.pos
	for s in sim.ships:
		if at == Vector2.INF and (s.archetype == what or s.team == what): at = s.pos
	if at == Vector2.INF:
		print("nothing called %s; markers %s, hazards %s, ships %s" % [what, sim.markers.map(func(m): return m.kind), sim.hazards.map(func(h): return h.kind), sim.ships.map(func(q): return q.archetype)])
		return
	var p := sim.player
	p.pos = sim.wrapped(at + Vector2(-0.8, 0.6) * float(opt["gap"]))
	p.vel = Vector2.ZERO
	p.a = (sim.to(p.pos, at)).angle()


func _answer() -> void:
	if not sim.choice.is_empty():
		var ids: Array = sim.choice["options"].map(func(o): return o["id"])
		var want: String = {"crane": "fight", "rematch": "leave", "vendor": "leave", "quarantine": "purge"}.get(sim.choice["kind"], ids[0])
		if not sim.answer(want): sim.answer("leave")


func _process(_d: float) -> void:
	_answer()
	_n += 1
	var start := int(opt["warm"])
	var every := int(opt["every"])
	# only the two frames before a picture are drawn: software rendering is slow
	RenderingServer.render_loop_enabled = _n >= start - 2 and posmod(_n - start, every) in [0, every - 1, every - 2]
	if _n >= start and (_n - start) % int(opt["every"]) == 0 and _k < int(opt["shots"]):
		await RenderingServer.frame_post_draw
		if opt["out"] != "":
			get_viewport().get_texture().get_image().save_png("%s%d.png" % [opt["out"], _k])
		_k += 1
		if _k >= int(opt["shots"]):
			print("draw calls %d, primitives %d, nodes %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), get_tree().get_node_count()])
			get_tree().quit()
