class_name Main
extends Node
## The whole program: boots, shows the desktop, opens campaigns on the star map, launches
## sorties behind a paper curtain and books what comes back.

enum { BOOT, DESKTOP, MAP, BUSY, FLIGHT, REPORT, OFF }

var state := BOOT
var map: StarMap
var furniture: CanvasLayer
var bar: Taskbar
var desktop: Desktop
var charts: MapDesk
var desk: Desk
var curtain: Curtain
var flight: Flight
var camp := {}
var slot := -1
var sector := -1
var mode := "campaign"                  ## what the current flight is: campaign, bin, test
var quick := false                      ## tests skip waits
var last_report := {}
var pace := Pace.new()                  ## guards the frame rate while flying

var _task := -1
var _next: StarMap
var _bin := {}                          ## ship and difficulty of the last Recycle Bin run
var _design := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	furniture = CanvasLayer.new()
	furniture.layer = 5
	add_child(furniture)
	desk = Desk.new()
	desk.layer = 22
	desk.foot = Taskbar.H
	add_child(desk)
	curtain = Curtain.new()
	add_child(curtain)
	bar = Taskbar.make(open_launch)
	bar.theme = Look.theme()
	bar.visible = false
	Controls.device_changed.connect(_device)
	add_child(pace)
	if "--smoke" in OS.get_cmdline_user_args():
		quick = true
		var s := Smoke.new()
		s.main = self
		add_child(s)
	_boot()


func _boot() -> void:
	if Recorder.safe >= Recorder.LAST: get_tree().node_added.connect(_plain)
	if Recorder.trouble() and not quick:
		var stop := StopScreen.new()
		add_child(stop)
		await stop.chosen
		stop.queue_free()
	Recorder.step("cutting the planets")
	var last := _last()
	var drive := str(last["drive"]) if not last.is_empty() else "SYSTEM"
	cut_map(drive, last["dirs"] if not last.is_empty() else Campaign.build_dirs(drive, [], 1))
	var screen := BootScreen.new()
	screen.hold = func(): return not _cut_done()
	add_child(screen)
	Sound.play("boot", 0.8)
	if quick:
		while not _cut_done(): await get_tree().process_frame
	else:
		await screen.done
	Recorder.step("building the star map")
	raise_map()
	await _unfold(screen)
	Recorder.step("desktop windows")
	curtain.shut = 1.0
	furniture.add_child(bar)
	bar.visible = true
	show_desktop()
	await _frames(3)
	screen.queue_free()
	Recorder.step("opening the curtain")
	await curtain.draw_open(0.8)
	Recorder.done()


## Draws the first 3D scene one piece at a time behind the start-up screen. Shaders compile
## here instead of during the first move, and if the graphics driver gives up, the recorder
## knows at which piece.
func _unfold(screen: BootScreen) -> void:
	var pieces := map.pieces()
	map.process_mode = Node.PROCESS_MODE_DISABLED
	for p in pieces: (p[1] as Node3D).visible = false
	Recorder.step("first empty 3D picture")
	await _frames(2)
	for p in pieces:
		Recorder.step("drawing: " + p[0])
		screen.note("Unfolding %s" % p[0])
		(p[1] as Node3D).visible = true
		await _frames(1)
	await _frames(1)
	map.process_mode = Node.PROCESS_MODE_INHERIT


## Safe Mode 3: every 3D thing in one of the engine's own materials. Ground, sky and globes take
## the middle colour of their shader, the rest keep the colours painted on them.
static var _bare := {}

func _plain(n: Node) -> void:
	if not n is GeometryInstance3D or n is Label3D: return
	var c := Color.WHITE
	var was: Material = (n as GeometryInstance3D).material_override
	if was == null and n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as MeshInstance3D).mesh.get_surface_count() > 0:
		was = (n as MeshInstance3D).mesh.surface_get_material(0)
	if was is ShaderMaterial:
		var sheets: Variant = (was as ShaderMaterial).get_shader_parameter("sheet_color")
		if sheets != null and len(sheets) > 3:
			var mid: Variant = sheets[3]
			c = mid if mid is Color else Color(mid.x, mid.y, mid.z)
	if not _bare.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.vertex_color_use_as_albedo = c == Color.WHITE
		m.vertex_color_is_srgb = true
		m.roughness = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bare[c] = m
	(n as GeometryInstance3D).material_override = _bare[c]


func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _last() -> Dictionary:
	var s := int(Options.get_v("last_slot"))
	if s >= 0 and s < Vault.SLOTS and Vault.slot_exists(s): return Vault.load_slot(s)
	for i in Vault.SLOTS:
		if Vault.slot_exists(i):
			var c := Vault.load_slot(i)
			if not c.is_empty():
				Options.set_v("last_slot", i)
				return c
	return {}


# ------------------------------------------------------------------ the star map in the background

func cut_map(drive: String, dirs: Array) -> void:
	_next = StarMap.new()
	_task = WorkerThreadPool.add_task(_next.compute.bind(drive, dirs, Options.quality()), true, "cut star map")


func _cut_done() -> bool:
	return _task < 0 or WorkerThreadPool.is_task_completed(_task)


func raise_map() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if map:
		if map.is_inside_tree(): remove_child(map)
		map.queue_free()
	map = _next
	_next = null
	add_child(map)
	move_child(map, 0)
	map.raise()


func _clear_furniture() -> void:
	desk.shut_all()
	for n in [desktop, charts]:
		if n:
			furniture.remove_child(n)
			n.queue_free()
	desktop = null
	charts = null


# ------------------------------------------------------------------ desktop

func show_desktop() -> void:
	_clear_furniture()
	state = DESKTOP
	camp = {}
	slot = -1
	desktop = Desktop.new()
	furniture.add_child(desktop)
	furniture.move_child(desktop, 0)
	desktop.setup(_last())
	desktop.asked.connect(_asked)
	bar.show_wallet({})
	bar.show_tasks([])
	map.free = Vector4(0.10, 0, 0, 0.09)
	map.open_title()
	Sound.duck(0.0)
	Sound.music("desktop")
	_device(Controls.device)


func _asked(what: String) -> void:
	if state != DESKTOP: return
	match what:
		"continue": open_slot(int(Options.get_v("last_slot")))
		"slots": open_slots()
		"new": new_campaign()
		"bin": open_bin()
		"workshop": open_workshop()
		"options": desk.open(OptionsBox.make(desk.shut), desk.shut)
		"help": desk.open(HelpBox.make(desk.shut), desk.shut)
		"exit": ask_exit()


func open_slots() -> void:
	desk.shut_all()
	desk.open(SlotsBox.make(open_slot, new_campaign, _erase, desk.shut), desk.shut)


func _erase(n: int) -> void:
	var c := Vault.load_slot(n)
	desk.message("Confirm Delete", "trash_full", "Delete %s's campaign? It does not go to the Recycle Bin. It is just gone." % (str(c["pilot"]) if not c.is_empty() else "this"), [
		["Delete", func():
			Vault.erase_slot(n)
			Sound.play("shred", 0.7)
			show_desktop()
			open_slots(), "trash_full"],
		["Keep it", Callable(), "check"]])


func new_campaign(n := -1) -> void:
	if n < 0:
		for i in Vault.SLOTS:
			if n < 0 and not Vault.slot_exists(i): n = i
	if n < 0:                                         # all three are in use
		desk.message("No Free Slot", "warn", "All three campaign slots are in use. Delete one first, or carry on with one of them.", [["Show them", open_slots, "drive"]])
		return
	desk.shut_all()
	desk.open(WizardBox.make(func(o: Dictionary): _create(n, o), desk.shut), desk.shut)


func _create(n: int, o: Dictionary) -> void:
	var c := Campaign.create(o)
	if not Vault.save_slot(n, c): _save_failed()
	open_slot(n)


# ------------------------------------------------------------------ campaign map

func open_slot(n: int) -> void:
	if state not in [DESKTOP, MAP]: return
	var c := Vault.load_slot(n)
	if c.is_empty():
		desk.message("Cannot Open", "error", "This campaign cannot be read. %s" % Vault.note, [["OK", Callable(), "check"]])
		return
	var note := Vault.note
	camp = c
	slot = n
	Options.set_v("last_slot", n)
	await show_map()
	if note != "": desk.message("Restored", "save", note, [["OK", Callable(), "check"]])


func show_map() -> void:
	state = BUSY
	_clear_furniture()
	Sound.play("ui_open", 0.6)
	if map.drive != camp["drive"]:
		await curtain.draw_shut()
		var box := LoadingBox.make("Unfolding", "drive", Campaign.drive_info(camp)["letter"], str(Campaign.drive_info(camp)["star"]), str(Campaign.drive_info(camp)["blurb"]))
		_pin(box.win)
		cut_map(camp["drive"], camp["dirs"])
		var p := 0.05
		while not _cut_done():
			p = move_toward(p, 0.9, 0.012)
			box.refresh(p, "%s.map" % str(camp["drive"]).to_lower())
			await get_tree().process_frame
		raise_map()
		box.win.queue_free()
		furnish()
		map.on_title = false
		await _frames(3)
		await curtain.draw_open()
	else:
		map.close_title()
		furnish()


func _pin(w: Win) -> void:
	curtain.root.add_child(w)
	w.pop()


## Puts the Explorer, Properties and wallet around the map.
func furnish(focus := -1, animate := -1) -> void:
	state = MAP
	map.show_campaign(camp, Campaign.livery(camp), animate)
	charts = MapDesk.new()
	furniture.add_child(charts)
	furniture.move_child(charts, 0)
	charts.begin(camp, map)
	charts.launch.connect(launch)
	var i := focus if focus >= 0 else Campaign.suggested(camp)
	charts.choose(maxi(0, i), true)
	bar.show_tasks([["Ship", "ship", open_ship], ["Crews", "network", open_crews]])
	bar.show_wallet(camp)
	bar.visible = true
	Sound.duck(0.0)
	Sound.music("desktop")


func save() -> void:
	if slot >= 0 and not camp.is_empty() and not Vault.save_slot(slot, camp): _save_failed()


func _save_failed() -> void:
	desk.message("Save Error", "error", "The campaign could not be written to this device. Free some space, then make any purchase to try again.", [["OK", Callable(), "check"]])


## Something in the campaign was bought or changed.
func _spent() -> void:
	bar.show_wallet(camp)
	map.show_campaign(camp, Campaign.livery(camp))
	if charts: charts.refresh()
	save()


func open_ship(tab := 0) -> void:
	if state != MAP: return
	desk.shut_all()
	desk.open(ShipBox.make(camp, _spent, desk.shut, tab), desk.shut)


func open_crews() -> void:
	if state != MAP: return
	desk.shut_all()
	desk.open(CrewsBox.make(camp, _spent, desk.shut), desk.shut)


func leave_map() -> void:
	if state != MAP: return
	save()
	Sound.play("ui_close", 0.6)
	show_desktop()


# ------------------------------------------------------------------ sorties

func launch(i: int) -> void:
	if state != MAP: return
	if Campaign.locked(camp, i):
		var need := Campaign.DISKS_NEEDED - Campaign.disks(camp)
		Sound.ui("ui_deny")
		desk.message("Access Denied", "lock", "The Inkwell opens to four Master Disks. You are %d short. Look for the disk symbol in the Explorer." % need, [["OK", Callable(), "check"]])
		return
	sector = i
	mode = "campaign"
	var m := Book.mission(camp["dirs"][i]["kind"])
	fly(Campaign.sortie(camp, i), Campaign.livery(camp), Campaign.path_of(camp, i), m, str(camp["dirs"][i]["name"]))


func fly(cfg: Dictionary, livery: Array, title: String, m: Dictionary, from: String) -> void:
	state = BUSY
	desk.shut_all()
	Sound.play("ui_open", 0.5)
	await curtain.draw_shut()
	Recorder.step("flight: %s" % title)
	_drop_flight()
	_clear_furniture()
	bar.visible = false
	if map.is_inside_tree(): remove_child(map)
	var box := LoadingBox.make("Copying Files", str(m["icon"]), from, str(m["name"]), str(m["text"]))
	_pin(box.win)
	Sound.music("")
	flight = Flight.new()
	add_child(flight)
	move_child(flight, 0)
	flight.hints = bool(Options.get_v("hints"))
	flight.ended.connect(_landed)
	flight.prepare(cfg, livery, title)
	var t0 := Time.get_ticks_msec()
	while flight.progress < 1.0 or (not quick and Time.get_ticks_msec() - t0 < 1300):
		box.refresh(flight.progress, flight.step_name)
		await get_tree().process_frame
	box.refresh(1.0, "done")
	await _frames(2)
	box.win.queue_free()
	state = FLIGHT
	curtain.draw_open(0.7)
	flight.fly()
	pace.watching = true
	get_tree().create_timer(4.0).timeout.connect(Recorder.done)


func _drop_flight() -> void:
	if flight:
		remove_child(flight)
		flight.queue_free()
		flight = null


func _landed(res: Dictionary) -> void:
	state = REPORT
	pace.watching = false
	desk.foot = 0.0
	match mode:
		"campaign": _landed_campaign(res)
		"bin": _landed_bin(res)
		"test": home()


func _landed_campaign(res: Dictionary) -> void:
	var rep := Campaign.settle(camp, sector, res)
	last_report = rep if res["won"] else {}
	save()
	if res["abandoned"]:
		home()
		return
	await _pause(0.5)
	if res["won"]:
		desk.open(ReportBox.make(camp, rep, res, home.bind(rep)), home.bind(rep))
		desk.calm()
	else:
		Sound.duck(0.6)
		var file := str(camp["ship"]["name"]).to_upper().replace(" ", "_") + ".SHP"
		desk.message("Ship Error", "error", "%s\n%s will be restored from backup. Nothing is lost except the trip." % [res["reason"], file], [["Try again", retry, "play"], ["Star map", home, "map"]], "Nib", 640.0)


func _landed_bin(res: Dictionary) -> void:
	if res["abandoned"] and int(res["score"]) <= 0:
		home()
		return
	var place := Vault.add_record(int(res["score"]), int(res["wave"]), int(res["stats"]["kills"]), str(_bin["ship"]["name"]), str(_bin["diff"]))
	await _pause(0.5)
	desk.open(ReportBox.endless(res, place, str(_bin["ship"]["name"]), retry, home), home)
	desk.calm()


func _pause(t: float) -> void:
	if not quick: await get_tree().create_timer(t).timeout


func retry() -> void:
	if state != REPORT: return
	if mode == "bin":
		empty_bin(_bin["ship"], _bin["diff"])
	else:
		state = MAP
		launch(sector)


## Back from a flight to wherever it was launched from.
func home(rep := {}) -> void:
	if state != REPORT: return
	state = BUSY
	desk.shut_all()
	await curtain.draw_shut()
	desk.foot = Taskbar.H
	_drop_flight()
	Sound.quiet_loops()
	add_child(map)
	move_child(map, 0)
	bar.visible = true
	if mode != "campaign":
		show_desktop()
		if mode == "test": open_workshop(_design)
		await _frames(2)
		await curtain.draw_open()
		return
	map.on_title = false
	var fresh: bool = not rep.is_empty() and rep["first"]
	furnish(sector, sector if fresh else -1)
	await _frames(2)
	await curtain.draw_open()
	if not fresh: return
	Sound.play("clean", 0.8)
	await _pause(2.3)
	if state != MAP: return
	if rep["ending"]:
		Sound.play("win", 0.9)
		desk.open(ReportBox.ending(camp, desk.shut), desk.shut)
	elif not desk.busy() and charts and charts.sel == sector and Campaign.suggested(camp) >= 0:
		charts.choose(Campaign.suggested(camp))


# ------------------------------------------------------------------ Recycle Bin and workshop

func open_bin() -> void:
	desk.shut_all()
	desk.open(BinBox.make(empty_bin, desk.shut, str(_bin["ship"]["id"]) if not _bin.is_empty() else ""), desk.shut)


func empty_bin(ship: Dictionary, diff: String) -> void:
	_bin = {"ship": ship, "diff": diff}
	mode = "bin"
	var who := _last()
	fly(Campaign.endless_sortie(ship, diff, str(who["team"]) if not who.is_empty() else "Menders", str(who["pilot"]) if not who.is_empty() else "Operator"), ship["livery"], "Recycle Bin", Book.mission("endless"), "Recycle Bin")


func open_workshop(first := 0) -> void:
	desk.shut_all()
	var w := WorkshopBox.make(test_flight, open_drawing, desk.shut, first)
	desk.open(w, w.close)


## The drawing board, on top of whatever is open. `done` gets the finished drawing.
func open_drawing(code: String, done: Callable) -> void:
	var w := DrawBox.make(code, func(new_code: String):
		desk.shut()
		done.call(new_code), get_viewport().get_visible_rect().size)
	desk.open(w, w.close)


func test_flight(ship: Dictionary, index: int) -> void:
	_design = index
	mode = "test"
	var cfg := Campaign.endless_sortie(ship, "relaxed", "Menders", "Test Pilot")
	cfg.merge({"kind": "normal", "threat": 1, "files": 6, "name": "TEST_RANGE", "difficulty": 0.6}, true)
	fly(cfg, ship["livery"], "Test flight", {"name": "Test Flight", "icon": "gear", "text": "A quiet corner of space for trying out a new fold. Nothing here counts."}, "Workshop")


# ------------------------------------------------------------------ Launch menu, exit, input

func open_launch() -> void:
	if desk.busy():
		if desk.top() is LaunchMenu: desk.shut()
		return
	if state not in [DESKTOP, MAP]: return
	var tail := [[], ["Options", "gear", _swap.bind(_asked_any.bind("options"))], ["Help", "help", _swap.bind(_asked_any.bind("help"))], []]
	var items := []
	if state == MAP:
		items = [["Ship", "ship", _swap.bind(open_ship), true, "Upgrades"], ["Armoury", "gun", _swap.bind(open_ship.bind(3)), true, "Refit"], ["Crews", "network", _swap.bind(open_crews)]] + tail + [["Desktop", "home", _swap.bind(leave_map), true, "Saved"]]
	else:
		items = [["Campaigns", "drive", _swap.bind(open_slots)], ["Recycle Bin", "bin", _swap.bind(open_bin)], ["Workshop", "ship", _swap.bind(open_workshop)]] + tail + [["Shut Down...", "exit", _swap.bind(ask_exit)]]
	var m := LaunchMenu.make(items)
	desk.open(m, desk.shut, Vector2(Look.safe_rect(get_viewport()).position.x + 6, 0), false)
	m.position.y = bar.position.y - m.size.y - 2
	Sound.ui("ui_open")


func _swap(act: Callable) -> void:
	desk.shut()
	act.call()


func _asked_any(what: String) -> void:
	desk.open(OptionsBox.make(desk.shut) if what == "options" else HelpBox.make(desk.shut), desk.shut)


func ask_exit() -> void:
	desk.message("Shut Down", "exit", "Fold everything up and leave?", [["Shut down", shut_down, "exit"], ["Stay", Callable(), "check"]])


func shut_down() -> void:
	state = OFF
	save()
	Options.save_file()
	Sound.music("")
	Sound.play("shutdown", 0.8)
	await curtain.draw_shut()
	var l := Look.label("It is now safe to put your scissors away.", 34, Color("#ffb52e"), true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.root.add_child(l)
	await get_tree().create_timer(1.4).timeout
	get_tree().quit()


func _back() -> void:
	match state:
		FLIGHT: flight.back()
		REPORT: desk.back()
		DESKTOP: if not desk.back(): ask_exit()
		MAP: if not desk.back(): leave_map()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("mute"):
		Options.set_v("mute", not Options.get_v("mute"))
	elif e.is_action_pressed("fullscreen") and not OS.has_feature("mobile"):
		Options.set_v("fullscreen", not Options.get_v("fullscreen"))
	elif state in [DESKTOP, MAP] and e.is_action_pressed("pause"):
		if desk.busy(): desk.back()
		else: open_launch()
	elif desk.busy():
		return
	elif state in [DESKTOP, MAP] and e.is_action_pressed("ui_cancel"): _back()
	elif state == MAP and e.is_action_pressed("tab_next"): charts.step(1)
	elif state == MAP and e.is_action_pressed("tab_prev"): charts.step(-1)
	else:
		return
	get_viewport().set_input_as_handled()


## A pad or the keyboard needs something in focus to start from.
func _device(kind: String) -> void:
	if kind == Controls.TOUCH:
		var f := get_viewport().gui_get_focus_owner()
		if f and not f is LineEdit and not f is TextEdit: f.release_focus()
	elif get_viewport().gui_get_focus_owner() == null:
		if desk.busy(): Win.focus_first(desk.top())
		elif state == DESKTOP and desktop: Win.focus_first(desktop.welcome.body.get_child(0).get_child(1))
		elif state == MAP and charts: Win.take_focus(charts.rows[charts.sel])


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE: Recorder.away(true)
		NOTIFICATION_APPLICATION_RESUMED: Recorder.away(false)
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST: _back()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			if slot >= 0 and not camp.is_empty(): Vault.save_slot(slot, camp)


func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task)
	for n in [_next, map]:
		if n and not (n as Node).is_inside_tree(): (n as Node).free()
