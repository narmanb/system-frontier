class_name Flight
extends Node3D
## One sortie. Cuts the sector on a worker thread, folds the models it needs, then runs the
## simulation, its view and the in-flight desktop until the sector is won, lost or abandoned.

signal loaded
signal ended(result: Dictionary)

var cfg := {}
var sim: SectorSim
var stage: SectorStage
var view: FlightView
var hud: Hud
var desk: Desk
var title := ""
var hints := false
var livery: Array = []
var autopilot := false                  ## demo and capture mode
var progress := 0.0
var step_name := ""

var _task := -1
var _queue: Array = []
var _queued := 1
var _phase := 0                         ## 0 idle, 1 cutting, 2 folding, 3 flying, 4 over
var _nav := Navigator.new()
var _menu: LaunchMenu
var _asking := false
var _biome := ""
var _quality := 2
var _warm: Warmup


## `config` is what SectorSim.setup() takes plus "biome".
func prepare(config: Dictionary, livery_: Array, title_: String) -> void:
	cfg = config
	livery = livery_
	title = title_
	_quality = Options.quality()
	_biome = str(config["biome"])
	sim = SectorSim.new()
	sim.setup(cfg)
	stage = SectorStage.new()
	var clear := sim.clearings()
	step_name = "%s.map" % _biome
	_task = WorkerThreadPool.add_task(func(): stage.compute(_biome, int(cfg.get("seed", 1)), sim.size, clear, _quality), true, "cut sector")
	_queue = ModelBank.shopping_list(cfg, livery, _biome)
	_queued = _queue.size()
	_phase = 1


func _process(_dt: float) -> void:
	match _phase:
		1:                                   # fold models while the land is being cut
			_fold(9000)
			progress = 0.05 + 0.60 * (1.0 - float(_queue.size()) / _queued) + (0.15 if WorkerThreadPool.is_task_completed(_task) else 0.0)
			if WorkerThreadPool.is_task_completed(_task) and _queue.is_empty():
				WorkerThreadPool.wait_for_task_completion(_task)
				_task = -1
				_phase = 2
				step_name = "stage.fold"
				progress = 0.82
		2:
			add_child(stage)
			stage.raise()
			view = FlightView.new()
			add_child(view)
			view.begin(sim, stage, livery, _quality)
			view.held = true
			view.pilot = _pilot
			view.told.connect(_told)
			view.finished.connect(_finished)
			desk = Desk.new()
			add_child(desk)
			hud = Hud.new()
			add_child(hud)
			hud.begin(view, title, hints)
			hud.menu_asked.connect(open_menu)
			hud.tinker_asked.connect(open_shop)
			hud.visible = false
			_warm = Warmup.make(Space.v3(view.focus_u) + Vector3(0, 0.5, 0))
			add_child(_warm)
			progress = 0.95
			_phase = 20
		20, 21, 22:                          # let the new materials compile unseen
			_phase += 1
		23:
			_warm.queue_free()
			progress = 1.0
			_phase = 25
			loaded.emit()
		3:
			_run()


func _fold(budget_usec: int) -> void:
	var t0 := Time.get_ticks_usec()
	while not _queue.is_empty() and Time.get_ticks_usec() - t0 < budget_usec:
		var job: Array = _queue.pop_front()
		step_name = job[0]
		(job[1] as Callable).call()


## The curtain is up: hand over the controls.
func fly() -> void:
	_phase = 3
	view.held = false
	hud.visible = true
	hud.pad.enabled = Controls.device == Controls.TOUCH      # it slept while the sector was loading
	Controls.release()
	Controls.navigator = false
	Controls.mouse_steer = false
	Sound.music("blot" if sim.kind == "boss" else ("race" if sim.kind == "race" else ("space" if sim.is_space else "planet")))
	Sound.play("depart", 0.7)
	if sim.kind != "race":
		hud.banner(str(Book.mission(sim.kind)["name"]).to_upper(), title, 84, 2.4)


func _run() -> void:
	var p := sim.player
	if p == null:
		return
	Sound.intensity(view.intensity)
	Sound.engine_power = p.thrust if not view.held and not p.dead else 0.0
	Sound.alarm = p.health() < 0.24 and not p.dead and not view.held and not sim.over
	Controls.mouse_dir = view.get_viewport().get_mouse_position() - view.screen_of(view.player_at())
	if _asking and sim.choice.is_empty():
		_asking = false


func _pilot(inp: PilotInput) -> void:
	if autopilot:
		_nav.drive(sim, inp, SectorSim.TICK)
	else:
		Controls.fill(inp, sim)


# ------------------------------------------------------------------ dialogs

func _told(e: Dictionary) -> void:
	if e["k"] == "ask":
		if autopilot:
			_auto_answer.call_deferred()
		else:
			_ask.call_deferred()


func _auto_answer() -> void:
	var ids: Array = sim.choice["options"].map(func(o): return o["id"])
	var want: String = {"crane": "fight", "rematch": "leave", "vendor": "leave", "quarantine": "purge"}.get(sim.choice["kind"], ids[0])
	if not sim.answer(want): sim.answer("leave")


func _ask() -> void:
	if sim.choice.is_empty() or _asking:
		return
	_asking = true
	Controls.release()
	hud.pad.enabled = false
	hud.pad.release()
	var w := AskBox.make(sim, _answer)
	var quit := Callable()
	for o in sim.choice["options"]:
		if o["id"] == "leave": quit = _answer.bind("leave")
	desk.open(w, quit)
	desk.calm()


func _answer(id: String) -> void:
	if sim.answer(id):
		Sound.play("ui_buy" if id not in ["leave", "fight", "again"] else "ui_close", 0.7)
		desk.shut()
		_asking = false
		Controls.release()
		hud.pad.enabled = Controls.device == Controls.TOUCH
	else:
		Sound.ui("ui_deny")


func flying() -> bool:
	return _phase == 3 and not sim.over and not sim.player.dead and sim.leaving <= 0.0


func _hold(on: bool) -> void:
	view.held = on
	hud.pad.enabled = not on and Controls.device == Controls.TOUCH
	Controls.release()
	hud.pad.release()
	Sound.duck(0.75 if on else 0.0)
	if on: Sound.quiet_loops()


func open_menu() -> void:
	if _phase != 3 or desk.busy() or sim.over:
		return
	_hold(true)
	Sound.ui("ui_open")
	var items := [
		["Resume", "play", close_menu],
		["Orders", str(Book.mission(sim.kind)["icon"]), func(): _briefing()],
		["Call the Tinker", "tinker", func(): _swap(open_shop), flying(), "Field shop"],
		["Navigator", "compass", func():
			close_menu()
			hud._toggle_nav(), flying(), "On" if Controls.navigator else "Off"],
		["Options", "gear", func(): desk.open(OptionsBox.make(desk.shut), desk.shut)],
		["How to fly", "help", func(): desk.open(HelpBox.make(desk.shut), desk.shut)],
		[],
		["Abandon sector...", "exit", func(): _abandon()]]
	_menu = LaunchMenu.make(items)
	desk.open(_menu, close_menu, Vector2(Look.safe_rect(get_viewport()).position.x + 6, Hud.BAR_H + 4))


func close_menu() -> void:
	desk.shut_all()
	_hold(false)


func _swap(next: Callable) -> void:
	desk.shut_all()
	_hold(false)
	next.call()


func _briefing() -> void:
	var m := Book.mission(sim.kind)
	var text := str(m["text"])
	for s in sim.mission.steps():
		text += "\n%s  %s" % ["[x]" if s["done"] else "[  ]", s["text"]]
	desk.message(str(m["name"]), str(m["icon"]), text, [["OK", Callable(), "check"]])


func open_shop() -> void:
	if not flying() or desk.busy():
		return
	_hold(true)
	Sound.play("hook", 0.7)
	desk.open(AskBox.shop(sim, close_menu), close_menu)


func _abandon() -> void:
	desk.message("Abandon Sector", "warn", "Leave %s now? Everything collected in this sector goes back where you found it." % title, [
		["Abandon", func():
			desk.shut_all()
			_end(false, "Sector abandoned.", true), "exit"],
		["Stay", Callable(), "check"]])


func _unhandled_input(e: InputEvent) -> void:
	if _phase != 3 or autopilot:
		return
	if e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _menu and is_instance_valid(_menu) and _menu.is_inside_tree():
			close_menu()
		elif not desk.busy():
			open_menu()
	elif desk.busy():
		return
	elif e.is_action_pressed("orders"): hud.toggle_chart()
	elif e.is_action_pressed("navigator"): hud._toggle_nav()
	elif e.is_action_pressed("tinker"): open_shop()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_look(-0.05 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.05)
	elif e is InputEventKey and e.pressed:
		if e.unicode in [43, 61]: _look(-0.05)          # + and =
		elif e.unicode == 45: _look(0.05)               # -


func _look(step: float) -> void:
	Options.set_v("camera", clampf(snappedf(float(Options.get_v("camera")) + step, 0.05), 0.8, 1.3))


func _notification(what: int) -> void:
	if _phase != 3 or autopilot:
		return
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			if is_inside_tree() and not desk.busy() and flying():
				open_menu()


## Android Back.
func back() -> void:
	if _phase == 3:
		if desk.busy(): desk.back()
		else: open_menu()


# ------------------------------------------------------------------ the end

func _finished(won: bool) -> void:
	_end(won, sim.reason, false)


func _end(won: bool, reason: String, abandoned: bool) -> void:
	if _phase == 4:
		return
	_phase = 4
	view.held = true
	hud.pad.visible = false
	hud.pad.release()
	Sound.engine_power = 0.0
	Sound.alarm = false
	Sound.quiet_loops()
	var m := sim.mission
	ended.emit({"won": won, "abandoned": abandoned, "reason": reason, "kind": sim.kind, "wallet": sim.wallet.duplicate(true), "tally": sim.tally.duplicate(true),
		"stats": sim.stats.duplicate(true), "time": sim.t - (m.spare if m else 0.0), "files_total": sim.files_total, "disk": m.disk_taken if m else false, "bonus": m.bonus if m else 0,
		"placed": m.placed if m else 0, "health": sim.player.health(), "wave": m.get("wave") if sim.kind == "endless" else 0, "score": m.get("score") if sim.kind == "endless" else 0})


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if stage and not stage.is_inside_tree():
		stage.free()
	if sim:
		sim.dispose()
