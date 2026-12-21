extends Node
## Captures the real flight scene with its interface. Run with --fixed-fps 30.
##   godot --path . --resolution 1600x720 --fixed-fps 30 res://tools/ui_shot.tscn -- --kind=normal --biome=cobalt_deep --skip=8 --device=touch --shots=2 --out=/tmp/u
## --open=menu|shop|chart|options|help|vendor|quarantine|crane|rematch|perk opens a window first.

var opt := {"kind": "normal", "biome": "cobalt_deep", "seed": "5", "threat": "2", "skip": "4", "shots": "2", "every": "20", "out": "", "hull": "red_falcon", "until": "", "warm": "40", "device": "touch",
	"open": "", "inset": "", "hurt": "0", "credits": "", "tab": "0", "say": "", "q": "2", "set": ""}
var flight: Flight
var _n := 0
var _k := 0
var _go := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2: opt[kv[0]] = kv[1]
	Options.data["quality"] = int(opt["q"])
	Options.data["tips_seen"] = {}
	for kv in str(opt["set"]).split(",", false):          # --set=camera:1.3
		Options.data[kv.get_slice(":", 0)] = float(kv.get_slice(":", 1))
	if opt["inset"] != "":
		var v: PackedStringArray = str(opt["inset"]).split(",")
		Look.test_inset = Vector4(float(v[0]), float(v[1]), float(v[2]), float(v[3]))
	Controls.device = opt["device"]
	var cfg: Dictionary = load("res://tests/playtest.gd").config(opt["kind"], int(opt["seed"]), int(opt["threat"]), 1.0, opt["hull"])
	cfg["biome"] = opt["biome"]
	cfg["is_space"] = SectorStage.biomes()[opt["biome"]]["kind"] == "space"
	if opt["credits"] != "": cfg["wallet"]["credits"] = int(opt["credits"])
	flight = Flight.new()
	flight.autopilot = true
	add_child(flight)
	var t0 := Time.get_ticks_msec()
	flight.prepare(cfg, Book.hull(opt["hull"]).get("livery", ["#dc3b2c", "#fbf0d8", "#eaa93a"]), "C:\\KERNEL")
	var nav := Navigator.new()
	var inp := PilotInput.new()
	var sim := flight.sim
	var kinds: PackedStringArray = str(opt["until"]).split(",", false)
	var limit := float(opt["skip"]) if kinds.is_empty() else 240.0
	while sim.t < limit and not sim.over:
		if not sim.choice.is_empty(): _answer(sim)
		nav.drive(sim, inp, SectorSim.TICK)
		sim.step(inp)
		var hit := false
		for e in sim.events:
			if sim.t > float(opt["skip"]) and e["k"] in kinds and (not e.has("mine") or e["mine"]): hit = true
		if hit: break
		sim.events.clear()
	if float(opt["hurt"]) > 0.0: sim.player.hull *= 1.0 - float(opt["hurt"])
	flight.loaded.connect(func():
		print("loaded in %d ms" % (Time.get_ticks_msec() - t0))
		flight.view.intro = 1.0
		flight.stage.reveal(1.0, Vector3.ZERO)
		flight.hints = opt["say"] == "tips"
		flight.hud.hints = flight.hints
		flight.fly()
		_go = true)


func _answer(sim: SectorSim) -> void:
	var ids: Array = sim.choice["options"].map(func(o): return o["id"])
	var want: String = {"crane": "fight", "rematch": "leave", "vendor": "leave", "quarantine": "purge"}.get(sim.choice["kind"], ids[0])
	if not sim.answer(want): sim.answer("leave")


func _open(what: String) -> void:
	flight.autopilot = false
	match what:
		"menu": flight.open_menu()
		"shop": flight.open_shop()
		"chart":
			flight.autopilot = true
			flight.hud.toggle_chart()
		"options":
			flight.open_menu()
			var w := OptionsBox.make(flight.desk.shut)
			flight.desk.open(w, flight.desk.shut)
			_tab(w)
		"help":
			flight.open_menu()
			flight.desk.open(HelpBox.make(flight.desk.shut, int(opt["tab"])), flight.desk.shut)
		"abandon":
			flight.open_menu()
			flight._abandon()
		"vendor": flight.sim._discover(_marker("vendor"))
		"quarantine": flight.sim._discover(_marker("quarantine"))
		"crane": flight.sim.ask("crane", {"cost": 50, "disk": true, "options": [{"id": "fight", "label": "Challenge it", "detail": "Win the Master Disk in a fight.", "cost": 0}, {"id": "tribute", "label": "Offer tribute", "detail": "It respects a gift.", "cost": 50}, {"id": "leave", "label": "Back away slowly", "detail": "The gate opens. The disk stays.", "cost": 0}]})
		"rematch": flight.sim.ask("rematch", {"place": 2, "time": 61.3, "disk": true, "options": [{"id": "again", "label": "Race again", "detail": "Same course, fresh tank.", "cost": 0}, {"id": "leave", "label": "Accept 2nd place", "detail": "The gate opens. The Master Disk stays with the winner.", "cost": 0}]})
		"perk":
			var E := load("res://src/sim/missions/endless.gd")
			flight.sim.ask("perk", {"wave": 3, "options": [E.PERKS[0], E.PERKS[5], E.PERKS[9]].map(func(o):
				var d: Dictionary = o.duplicate()
				d["cost"] = 0
				return d)})


func _tab(w: Node) -> void:
	for c in w.find_children("*", "TabContainer", true, false):
		(c as TabContainer).current_tab = int(opt["tab"])


func _marker(kind: String) -> SimThings.Marker:
	var m := SimThings.Marker.new()
	m.kind = kind
	m.pos = flight.sim.player.pos
	return m


func _process(_d: float) -> void:
	if not _go:
		return
	_n += 1
	RenderingServer.render_loop_enabled = (_n - int(opt["warm"])) % int(opt["every"]) >= int(opt["every"]) - 3 or _n >= int(opt["warm"]) - 3 and _n <= int(opt["warm"])
	if _n == 6 and opt["say"] not in ["", "tips"]:
		flight.hud.say(opt["say"], str(Book.factions().get(opt["say"], {"pilots": [opt["say"]]})["pilots"][0]), opt["say"], "Seams holding? Good. Fly safe out there, and call it in if you see a rip.", 9.0)
	var start := int(opt["warm"])
	if opt["open"] != "" and _n == start - 16:
		_open(opt["open"])
	if _n >= start and (_n - start) % int(opt["every"]) == 0 and _k < int(opt["shots"]):
		await RenderingServer.frame_post_draw
		if opt["out"] != "":
			get_viewport().get_texture().get_image().save_png("%s%d.png" % [opt["out"], _k])
		_k += 1
		if _k >= int(opt["shots"]):
			get_tree().quit()
