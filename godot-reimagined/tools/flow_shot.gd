extends Node
## Drives the whole program and captures what a player would see.
##   godot --path . --resolution 1600x720 --fixed-fps 15 res://tools/flow_shot.tscn -- --out=/tmp/f_ --do="wait:12;shot:desktop;open_slots;wait:6;shot:slots"
## Steps: wait:frames, shot:name, tab:index, step:wizard page, camp:cleared/credits, clear:index, end:win|lose|quit,
## run:seconds (flies the sector with the navigator), home, bin (starts the Recycle Bin), device:touch|pad|keys, board:shape, try, press:action, or any method of Main with arguments.

var opt := {"out": "/tmp/flow_", "do": "", "q": "2", "drive": "SYSTEM", "team": "Menders", "hull": "red_falcon", "device": "touch", "inset": ""}
var main: Main
var _steps: Array = []
var _busy := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var s := a.trim_prefix("--")
		var at := s.find("=")
		if at > 0: opt[s.left(at)] = s.substr(at + 1)
	Options.data["quality"] = int(opt["q"])
	Options.apply()
	if opt["inset"] != "":
		var v: PackedStringArray = str(opt["inset"]).split(",")
		Look.test_inset = Vector4(float(v[0]), float(v[1]), float(v[2]), float(v[3]))
	Controls.device = opt["device"]
	Options.data["flying"] = opt.get("flying", "thrusters")
	Recorder.safe = int(opt.get("safe", "0"))          # runs side by side share one start record and take each other for falls
	Vault.folder = "user://shots_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Vault.folder)
	seed(4)
	for s in str(opt["do"]).split(";", false): _steps.append(s.split(":"))
	if not _steps.is_empty() and _steps[0][0] == "camp": _camp(_steps.pop_front())
	RenderingServer.render_loop_enabled = false
	main = Main.new()
	main.quick = true
	add_child(main)
	_run()


func _camp(s: PackedStringArray) -> void:
	var c := Campaign.create({"pilot": "Ada", "team": opt["team"], "drive": opt["drive"], "seed": 5, "ship": Campaign.ship_spec(opt["hull"])})
	for i in int(s[1]):
		c["dirs"][i]["cleared"] = true
		c["dirs"][i]["grade"] = [3, 2, 3, 1, 2, 3, 0, 2, 3, 3, 2, 3][i]
		c["dirs"][i]["best"] = 60.0 + i * 7.0
		if c["dirs"][i]["disk"] != "": c["dirs"][i]["disk"] = "taken"
	c["wallet"]["credits"] = int(s[2]) if s.size() > 2 else 640
	c["wallet"]["salvage"] = {"alloy": 6, "circuits": 3, "data": 2}
	c["stats"]["time"] = 1260.0
	c["upgrades"]["speed"] = 2
	c["upgrades"]["power"] = 3
	c["components"]["engine_core"] = true
	Vault.save_slot(0, c)
	Options.data["last_slot"] = 0


func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _run() -> void:
	while main.state == Main.BOOT or main.curtain.shut > 0.0: await get_tree().process_frame
	for s in _steps:
		match str(s[0]):
			"near":                                           # near:bumper or near:rock puts the ship beside one, near:x:-0.5 sets the turn bar
				var p := main.flight.sim.player
				main.flight.autopilot = false
				if s.size() > 2: Controls.touch["aim"] = Vector2(float(s[2]), 0)
				var few := 0
				for h in main.flight.sim.hazards:                   # the most crowded spot
					if h.kind != s[1]: continue
					var n := main.flight.sim.hazards.filter(func(q): return q.kind == s[1] and main.flight.sim.dist(q.pos, h.pos) < 520.0).size()
					if n > few:
						few = n
						p.pos = h.pos + Vector2(-20, 110)
				p.vel = Vector2(160, -20)
				p.invuln = 0.0
			"crash":                                          # crash:speed throws the ship at a rock, crash:0 only sets the scene
				var p := main.flight.sim.player
				main.flight.autopilot = false
				Controls.touch["thrust"] = true
				p.a = -0.9
				p.vel = Vector2(float(s[1]), 0)
				var h := main.flight.sim.add_hazard("rock", p.pos + Vector2(float(s[1]) * float(s[2]), 12), 42.0)
				h.vel = Vector2.ZERO
			"wait": await _frames(int(s[1]))
			"shot":
				RenderingServer.render_loop_enabled = true
				await _frames(3)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s%s.png" % [opt["out"], s[1]])
				print("%s: %d draws, %d prims" % [s[1], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
				RenderingServer.render_loop_enabled = false
			"tab":
				for t in main.desk.top().find_children("*", "TabContainer", true, false): (t as TabContainer).current_tab = int(s[1])
			"scroll":
				for t in main.desk.top().find_children("*", "ScrollContainer", true, false):
					if (t as Control).is_visible_in_tree(): (t as ScrollContainer).scroll_vertical = int(s[1])
			"step":
				for w in main.desk.top().find_children("*", "", true, false):
					if w is WizardBox: w._go(int(s[1]))
			"wiz":                                            # wiz:drive:CUSTOM
				for w in main.desk.top().find_children("*", "", true, false):
					if w is WizardBox:
						w.o[s[1]] = s[2]
						w._show()
			"board":                                          # board:Claw opens the drawing board with a shape
				for w in main.desk.top().find_children("*", "", true, false):
					if w is WorkshopBox: w._draw_own()
				for w in main.desk.top().find_children("*", "", true, false):
					if w is DrawBox and s.size() > 1:
						var shape := Sketch.shape(str(s[1]))
						w._remember()
						w._put([shape.sheets[0], shape.sheets[1]])
			"try":                                            # test flight with the first design
				main.test_flight(Vault.hangar()[0], 0)
			"choose": main.charts.choose(int(s[1]))
			"over": main.charts.overview(true)
			"device":
				Controls._use(str(s[1]))
			"press":
				var e := InputEventAction.new()
				e.action = str(s[1])
				e.pressed = true
				Input.parse_input_event(e)
				await _frames(2)
			"flying":
				while main.state != Main.FLIGHT: await get_tree().process_frame
				await _frames(int(s[1]) if s.size() > 1 else 14)
			"run": _fast(float(s[1]))
			"home": main.home(main.last_report)
			"bin": main.empty_bin(Campaign.ship_spec(opt["hull"]), "standard")
			"end":
				match str(s[1]):
					"win":
						var m := main.flight.sim.mission
						m.disk_taken = bool(main.flight.cfg.get("disk", false))
						main.flight.sim.wallet["credits"] = int(main.flight.sim.wallet["credits"]) + 74
						main.flight.sim.tally["bounty"] = 74
						main.flight.sim.stats["kills"] = 5
						main.flight._end(true, "", false)
					"lose": main.flight._end(false, "Hit by One-Staple Jim once too often.", false)
					"quit": main.flight._end(false, "", true)
			_:
				var args := []
				for a in s.slice(1): args.append(int(a) if str(a).is_valid_int() else a)
				main.callv(str(s[0]), args)
	for f in DirAccess.get_files_at(Vault.folder): DirAccess.remove_absolute(Vault.folder.path_join(f))
	DirAccess.remove_absolute(Vault.folder)
	get_tree().quit()


## Lets the navigator fly for a while without drawing.
func _fast(seconds: float) -> void:
	var sim := main.flight.sim
	var nav := Navigator.new()
	var inp := PilotInput.new()
	var stop := sim.t + seconds
	while sim.t < stop and not sim.over:
		if not sim.choice.is_empty():
			var want: String = {"crane": "fight", "rematch": "leave", "vendor": "leave", "quarantine": "purge"}.get(sim.choice["kind"], sim.choice["options"][0]["id"])
			if not sim.answer(want): sim.answer("leave")
		nav.drive(sim, inp, SectorSim.TICK)
		sim.step(inp)
		sim.events.clear()
