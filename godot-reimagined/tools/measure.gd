extends Node
## Measures the real flight scene, interface and effects included, on autopilot. First the main
## thread's time per frame with drawing switched off, then the draw calls and triangles of a few
## drawn frames. It says nothing about a graphics chip.
##   godot --path . --resolution 1600x720 --fixed-fps 60 res://tools/measure.tscn -- --kind=duel --biome=heaps --threat=4 --q=1 --seconds=20

var opt := {"kind": "normal", "biome": "cobalt_deep", "seed": "5", "threat": "4", "q": "2", "seconds": "20", "hull": "red_falcon", "wave": "0"}
var flight: Flight
var _go := false
var _n := 0
var _last := 0
var _times: Array[float] = []
var _most := 0
var _draws := 0
var _tris := 0
var _drawn := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2: opt[kv[0]] = kv[1]
	Options.data["quality"] = int(opt["q"])
	Options.data["steady"] = false
	Options.apply()
	var cfg: Dictionary = load("res://tests/playtest.gd").config(opt["kind"], int(opt["seed"]), int(opt["threat"]), 1.0, opt["hull"])
	cfg["biome"] = opt["biome"]
	cfg["is_space"] = SectorStage.biomes()[opt["biome"]]["kind"] == "space"
	cfg["wallet"]["laser"] = 3
	flight = Flight.new()
	flight.autopilot = true
	add_child(flight)
	flight.prepare(cfg, Book.hull(opt["hull"]).get("livery", ["#dc3b2c", "#fbf0d8", "#eaa93a"]), "C:\\MEASURE")
	flight.loaded.connect(func():
		flight.view.intro = 1.0
		flight.stage.reveal(1.0, Vector3.ZERO)
		flight.hints = false
		flight.hud.hints = false
		flight.fly()
		if int(opt["wave"]) > 0:
			flight.sim.mission.wave = int(opt["wave"]) - 1
			flight.sim.mission.rest = 0.5
		_go = true)


func _process(_d: float) -> void:
	if not _go:
		return
	var now := Time.get_ticks_usec()
	var sim := flight.sim
	_n += 1
	var frames := int(float(opt["seconds"]) * 60.0)
	if _drawn == 0 and _n < 90 + frames and not sim.over:
		RenderingServer.render_loop_enabled = _n < 4
		if _n > 90: _times.append((now - _last) / 1000.0)
		_last = now
		var many := 0
		for s in sim.ships: many += int(not s.dead)
		_most = maxi(_most, many + sim.shots.size())
		sim.player.hull = sim.player.max_hull
		sim.player.fuel = sim.player.max_fuel
		return
	RenderingServer.render_loop_enabled = true
	_drawn += 1
	if _drawn > 3:
		_draws = maxi(_draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		_tris = maxi(_tris, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if _drawn == 8:
		_times.sort()
		var sum := 0.0
		for t in _times: sum += t
		print("MEASURED %-9s %-12s threat %s preset %s: %.2f ms a frame on average, 99%% under %.2f, worst %.1f (%d frames); at most %d ships and shots; %d draw calls, %d thousand triangles" % [opt["kind"], opt["biome"], opt["threat"],
			["low", "medium", "high"][int(opt["q"])], sum / maxi(1, _times.size()), _times[int(_times.size() * 0.99)], _times[-1], _times.size(), _most, _draws, _tris / 1000])
		get_tree().quit()
