class_name Smoke
extends Node
## Self-test for a finished build: `SystemFrontierReimagined -- --smoke` opens every window, flies
## a few seconds of all twelve sectors, the Recycle Bin and a test flight, checks the save and
## quits. It keeps its files in a folder of its own.

const SHAPES := [Vector2i(960, 720), Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1760, 720)]

var main: Main
var _bad := 0
var _seen := 0


func _ready() -> void:
	Vault.folder = "user://smoke_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Vault.folder)
	for f in DirAccess.get_files_at(Vault.folder): DirAccess.remove_absolute(Vault.folder.path_join(f))
	seed(3)
	_run()


func _need(ok: bool, text: String) -> void:
	_seen += 1
	if not ok:
		_bad += 1
		print("SMOKE FAIL ", text)


func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## Waits up to half a minute for a state of the main program. Without it nothing else can be checked.
func _until(state: int, what: String) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 30000:
		if main.state == state and main.curtain.shut <= 0.0: return
		await get_tree().process_frame
	_need(false, "%s never happened" % what)
	print("SMOKE FAILED: gave up")
	get_tree().quit(1)
	await get_tree().create_timer(60.0).timeout


## Without a real window (CI) the canvas shape is set by hand, from an old tablet to a long phone.
func _shape(size: Vector2i) -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().root.size = size


func _window(what: String) -> void:
	await _frames(6)
	_need(main.desk.busy(), "%s did not open" % what)
	var room := main.get_viewport().get_visible_rect().size
	if main.desk.top() is Win:
		var w := main.desk.top() as Win
		_need(w.position.x >= 0 and w.position.y >= 0 and w.position.x + w.size.x <= room.x + 1 and w.position.y + w.size.y <= room.y + 1, "%s does not fit: %s in %s" % [what, Rect2(w.position, w.size), room])
		for t in w.find_children("*", "TabContainer", true, false):
			for i in (t as TabContainer).get_tab_count():
				(t as TabContainer).current_tab = i
				await _frames(2)
	main.desk.shut_all()
	await _frames(2)


## The frame-rate guard: shrinks the picture only while that helps, and forgets on request.
func _pace() -> void:
	var kept: Variant = Options.get_v("steady")
	Options.data["steady"] = true
	var p := Pace.new()
	add_child(p)
	p.judge(59.0)
	_need(p.scale == 1.0, "a smooth picture was shrunk")
	p.judge(40.0)
	_need(p.scale < 1.0, "a slow picture was not shrunk")
	p.judge(47.0)
	_need(p.scale < 0.8, "a picture that is still slow should shrink again")
	p.judge(47.5)
	_need(absf(p.scale - Pace.STEP) < 0.001, "a step that bought nothing was kept: %.2f" % p.scale)
	p.judge(20.0)
	_need(absf(p.scale - Pace.STEP) < 0.001, "the guard should have settled")
	p.reset()
	for i in 12: p.judge(12.0 + i)
	_need(p.scale >= Pace.FLOOR, "the picture became too small")
	p.reset()
	_need(p.scale == 1.0 and is_equal_approx(get_tree().root.scaling_3d_scale, Options.SCALES[Options.quality()]), "reset did not restore the resolution")
	p.queue_free()
	Options.data["steady"] = kept


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	await _until(Main.DESKTOP, "the desktop")
	_pace()
	for shape in SHAPES:
		_shape(shape)
		for q in ["slots", "bin", "workshop", "options", "help", "new", "exit"]:
			main._asked(q)
			await _window(q)
		main.open_launch()
		await _window("launch menu")
	main._create(0, {"pilot": "Smoke", "team": "Unbound", "drive": "GAMES", "seed": 9, "ship": Campaign.ship_spec("red_falcon")})
	await _until(Main.MAP, "the star map")
	for shape in SHAPES:
		_shape(shape)
		await _frames(3)
		for tab in 5:
			main.open_ship(tab)
			await _window("ship")
		main.open_crews()
		await _window("crews")
		_need(main.charts.sheet.position.x >= main.charts.explorer.position.x + main.charts.explorer.size.x, "Explorer and Properties overlap at %s" % shape)
	for i in Campaign.SECTORS:
		_shape(SHAPES[1 + i % 3])
		if i == Campaign.SECTORS - 1:
			main.launch(i)
			_need(Campaign.locked(main.camp, i) and main.state == Main.MAP, "the Inkwell opens too early")
			await _window("locked message")
			for d in main.camp["dirs"]: if d["disk"] == "waiting": d["disk"] = "taken"
		main.launch(i)
		await _until(Main.FLIGHT, "sector %d" % i)
		main.flight.autopilot = true
		await _frames(150)
		var kind := main.flight.sim.kind
		_need(main.flight.sim.t > 1.0 or main.flight.sim.over, "%s stands still" % kind)
		if main.state == Main.FLIGHT: main.flight._end(i not in [1, 2], "Smoke test.", i == 2)
		if i != 2:
			await _until(Main.REPORT, "the report")
			await _window("%s report" % kind)
			main.home(main.last_report)
		await _until(Main.MAP, "the way back")
		await _frames(4)
		main.desk.shut_all()
	_need(Campaign.cleared(main.camp) == 10, "%d sectors cleared" % Campaign.cleared(main.camp))
	var again := Vault.load_slot(0)
	_need(not again.is_empty() and Campaign.cleared(again) == 10 and int(again["wallet"]["credits"]) == int(main.camp["wallet"]["credits"]), "the save does not match")
	main.leave_map()
	await _until(Main.DESKTOP, "leaving the map")
	main.empty_bin(Campaign.ship_spec("wisp_needle"), "standard")
	await _until(Main.FLIGHT, "the Recycle Bin")
	main.flight.autopilot = true
	await _frames(150)
	main.flight._end(false, "Smoke test.", false)
	await _window("Recycle Bin report")
	main.home()
	await _until(Main.DESKTOP, "back from the bin")
	main.test_flight(Campaign.ship_spec("cargo_warden"), 0)
	await _until(Main.FLIGHT, "the test flight")
	await _frames(30)
	main.flight._end(false, "", true)
	await _until(Main.DESKTOP, "back from the test flight")
	_need(main.desk.busy(), "the workshop reopens")
	print("SMOKE %s: %d checks, %d failed, %.0f s, canvas %s" % ["OK" if _bad == 0 else "FAILED", _seen, _bad, (Time.get_ticks_msec() - t0) / 1000.0, main.get_viewport().get_visible_rect().size])
	for f in DirAccess.get_files_at(Vault.folder): DirAccess.remove_absolute(Vault.folder.path_join(f))
	DirAccess.remove_absolute(Vault.folder)
	get_tree().quit(0 if _bad == 0 else 1)
