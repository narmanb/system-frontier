class_name Smoke
extends Node
## Self-test for a finished build: `SystemFrontierReimagined -- --smoke` opens every window, flies
## a few seconds of all twelve sectors, the Recycle Bin and a test flight, checks the save and
## quits. It keeps its files in a folder of its own.

const SHAPES := [Vector2i(960, 720), Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1760, 720)]

var _flying := "thrusters"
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
		await _reach(what, w)
		_need(w.position.x >= 0 and w.position.y >= 0 and w.position.x + w.size.x <= room.x + 1 and w.position.y + w.size.y <= room.y + 1, "%s does not fit: %s in %s" % [what, Rect2(w.position, w.size), room])
		for t in w.find_children("*", "TabContainer", true, false):
			for i in (t as TabContainer).get_tab_count():
				(t as TabContainer).current_tab = i
				await _frames(2)
				await _reach("%s, page %d" % [what, i + 1], w)
	main.desk.shut_all()
	await _frames(2)


const PADS := {JOY_BUTTON_DPAD_LEFT: SIDE_LEFT, JOY_BUTTON_DPAD_UP: SIDE_TOP, JOY_BUTTON_DPAD_RIGHT: SIDE_RIGHT, JOY_BUTTON_DPAD_DOWN: SIDE_BOTTOM}


## Everything the D-pad can reach inside `box` from the current focus, with the presses that lead there.
func _roads(box: Control) -> Dictionary:
	var from := main.get_viewport().gui_get_focus_owner()
	if from == null or not box.is_ancestor_of(from): return {}
	var out := {from: []}
	var queue: Array[Control] = [from]
	while not queue.is_empty():
		var c: Control = queue.pop_front()
		for b in PADS:
			if c is Slider and PADS[b] in [SIDE_LEFT, SIDE_RIGHT]: continue
			var n := c.find_valid_focus_neighbor(PADS[b])
			if n and box.is_ancestor_of(n) and not out.has(n):
				out[n] = out[c] + [b]
				queue.append(n)
	return out


func _reach(what: String, box: Control) -> void:
	if Controls.device == Controls.TOUCH: return
	var owner_ := main.get_viewport().gui_get_focus_owner()
	if owner_ == null or not box.is_ancestor_of(owner_):
		Win.focus_first(box)
		await _frames(2)
	var roads := _roads(box)
	var lost := []
	for c: Control in box.find_children("*", "Control", true, false):
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not (c is BaseButton and (c as BaseButton).disabled) and not roads.has(c):
			lost.append("%s '%s'" % [c.get_class(), c.get("text")])
	_need(lost.is_empty(), "%s: the D-pad does not reach %s" % [what, lost])


func _press(b: JoyButton) -> void:
	_send(_button(b), true)
	await _frames(2)
	_send(_button(b), false)
	await _frames(4)


func _says(c: Control, text: String) -> bool:
	if str(c.get("text")).begins_with(text): return true
	for l: Label in c.find_children("*", "Label", true, false):
		if l.text.begins_with(text): return true
	return false


## Finds the control that says `text`, walks there on the D-pad and presses A.
func _pick(text: String, box: Control) -> void:
	var roads := _roads(box)
	for c: Control in roads:
		if _says(c, text):
			for b in roads[c]: await _press(b)
			_need(main.get_viewport().gui_get_focus_owner() == c, "the D-pad got lost on the way to '%s'" % text)
			await _press(JOY_BUTTON_A)
			return
	_need(false, "a gamepad finds no '%s'" % text)


## From the desktop into a flight, out of it and back, with nothing but a gamepad.
func _pad_only() -> void:
	Controls._use(Controls.TOUCH)
	await _press(JOY_BUTTON_DPAD_DOWN)
	_need(main.get_viewport().gui_get_focus_owner() != null, "a gamepad finds nothing to start from")
	await _pick("New campaign", main.desktop.welcome)
	_need(main.desk.busy(), "the wizard did not open")
	for i in 4: await _press(JOY_BUTTON_A)
	await _until(Main.MAP, "a campaign made with a gamepad")
	var first: int = main.charts.sel
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	_need(main.charts.sel != first, "RB does not browse the sectors")
	await _press(JOY_BUTTON_LEFT_SHOULDER)
	_need(main.charts.sel == first, "LB does not browse back")
	await _press(JOY_BUTTON_A)
	await _until(Main.FLIGHT, "a launch with a gamepad")
	await _frames(20)
	await _press(JOY_BUTTON_START)
	await _pick("Abandon", main.flight.desk.top())
	await _pick("Abandon", main.flight.desk.top())
	await _until(Main.MAP, "leaving a flight with a gamepad")
	await _frames(4)
	await _press(JOY_BUTTON_B)
	await _until(Main.DESKTOP, "leaving the map with a gamepad")
	await _press(JOY_BUTTON_B)
	_need(main.desk.busy(), "B on the desktop does not ask about leaving")
	await _press(JOY_BUTTON_B)
	_need(not main.desk.busy(), "B does not close a question")
	Controls._use(Controls.KEYS)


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
	_need(p.scale == 1.0 and is_equal_approx(get_tree().root.scaling_3d_scale, Options.scale()), "reset did not restore the resolution")
	p.queue_free()
	Options.data["steady"] = kept


func _touch(finger: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = main.get_viewport().get_screen_transform() * at
	e.pressed = down
	Input.parse_input_event(e)


## With one thumb on the stick, other fingers must still reach the buttons and small windows.
func _fingers() -> Variant:
	Options.data["flying"] = "thrusters"
	var before := Controls.device
	Controls._use(Controls.TOUCH)
	main.flight.autopilot = false
	await _frames(2)
	var hud := main.flight.hud
	var room := main.get_viewport().get_visible_rect().size
	hud.pad.enabled = false                    # as while loading; a phone sends no change of device
	main.flight.fly()
	await _frames(1)
	_need(hud.pad.enabled, "the touch controls slept on after take-off")
	hud._says.clear()
	hud._comms.visible = false
	hud.say("Nib", "Nib", "", "A long message that nobody wants to wait for.", 60.0)
	await _frames(4)
	for i in 2:                                 # the first tap shows all of it, the second closes it
		_need(hud._comms.visible, "the message left too early")
		_touch(0, hud._comms.get_global_rect().get_center(), true)
		await _frames(1)
		_touch(0, hud._comms.get_global_rect().get_center(), false)
		await _frames(4)
	_need(not hud._comms.visible, "two taps did not close a message")
	_touch(0, Vector2(190, room.y - 160), true)
	await _frames(2)
	_need("stick" in hud.pad._roles.values(), "the first finger did not take the stick")
	var inp := main.flight.view.inp
	var drag := InputEventScreenDrag.new()
	var b := hud.pad.bar()
	_touch(0, Vector2.ZERO, false)
	await _frames(1)
	_touch(0, b.get_center(), true)
	drag.position = main.get_viewport().get_screen_transform() * (b.get_center() + Vector2(b.size.x * 0.4, 6))
	Input.parse_input_event(drag)
	_touch(1, hud.pad.spots()["thrust"].get_center(), true)
	await _frames(3)
	_need(inp.turn > 0.6 and inp.thrust > 0.9 and not inp.fire and is_nan(inp.aim), "the left thumb should turn while THRUST burns: %s %s" % [inp.turn, inp.thrust])
	_touch(1, Vector2.ZERO, false)
	_touch(1, hud.pad._seam(hud.pad.spots()).get_center(), true)
	await _frames(3)
	_touch(0, Vector2.ZERO, false)
	await _frames(3)
	_need(absf(inp.turn - 0.8) < 0.03, "the turn bar should stay where it was left, not at %.2f" % inp.turn)
	_touch(0, b.get_center() - Vector2(b.size.x * 0.25, 0), true)
	_touch(0, Vector2.ZERO, false)
	await _frames(3)
	_need(absf(inp.turn + 0.5) < 0.03, "halfway to the left should be half a turn, not %.2f" % inp.turn)
	_touch(0, b.get_center() + Vector2(5, 0), true)
	_touch(0, Vector2.ZERO, false)
	await _frames(3)
	_need(inp.turn == 0.0, "the middle of the turn bar should fly straight")
	Options.data["bar"] = "spring"
	_touch(0, b.end - Vector2(4, 4), true)
	await _frames(3)
	_need(inp.turn > 0.9, "the end of the bar should be a full turn")
	_touch(0, Vector2.ZERO, false)
	await _frames(3)
	_need(inp.turn == 0.0, "the springy bar should go back")
	Options.data["bar"] = "stay"
	_touch(0, Vector2(190, room.y - 160), true)
	await _frames(1)
	_need(inp.thrust > 0.9 and inp.fire, "between THRUST and FIRE should do both")
	_touch(1, Vector2.ZERO, false)
	await _frames(2)
	_need(not Controls.touch["thrust"] and not Controls.touch["fire"], "THRUST or FIRE stayed pressed")
	Options.data["flying"] = "easy"
	_need(not hud.pad.spots().has("thrust"), "Easy flying should have no THRUST button")
	_touch(0, Vector2.ZERO, false)
	await _frames(1)
	_touch(0, Vector2(190, room.y - 160), true)
	drag.position = main.get_viewport().get_screen_transform() * Vector2(290, room.y - 160)
	Input.parse_input_event(drag)
	main.flight.sim.player.a = 0.0
	await _frames(3)
	_need(not is_nan(inp.aim) and inp.thrust > 0.2 and not inp.thrusters, "Easy flying should go where the thumb points")
	Options.data["flying"] = "thrusters"
	_touch(1, hud.pad.spots()["fire"].get_center(), true)
	await _frames(2)
	_need(Controls.touch["fire"], "the second finger did not fire")
	for finger in [2, 3]:
		_touch(finger, hud.radar.get_global_rect().get_center(), true)
		_touch(finger, hud.radar.get_global_rect().get_center(), false)
		await _frames(3)
		_need(hud._radar_size == (1 if finger == 2 else 0), "a third finger did not resize the radar")
	_touch(2, hud._nav.get_global_rect().get_center(), true)
	_touch(2, hud._nav.get_global_rect().get_center(), false)
	await _frames(2)
	_need(hud._notes.size() > 0 or hud._note.visible, "another finger did not reach the tray")
	_touch(1, Vector2.ZERO, false)
	_touch(0, Vector2.ZERO, false)
	await _frames(2)
	_need(not Controls.touch["fire"] and Controls.touch["aim"] == Vector2.ZERO, "the controls stayed pressed")
	Controls.navigator = false
	main.flight.autopilot = true
	Controls._use(before)
	return true


## A real key, button, stick or trigger, as the system would send it.
func _key(code: Key) -> InputEvent:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	return e


func _button(b: JoyButton) -> InputEvent:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	return e


func _axis(a: JoyAxis, v: float) -> InputEvent:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	return e


func _click(b: MouseButton) -> InputEvent:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.position = main.get_viewport().get_screen_transform() * _pointer()
	e.global_position = e.position
	return e


func _pointer() -> Vector2:
	return main.get_viewport().get_visible_rect().size * Vector2(0.7, 0.3)


func _send(e: InputEvent, down: bool) -> void:
	var it := e.duplicate() as InputEvent
	if it is InputEventJoypadMotion:
		if not down: (it as InputEventJoypadMotion).axis_value = 0.0
	else:
		it.set("pressed", down)
	Input.parse_input_event(it)


## Holds `e` for a moment. `seen` must come true meanwhile.
func _try(what: String, e: InputEvent, seen: Callable) -> void:
	var p := main.flight.sim.player
	p.hull = p.max_hull
	p.fuel = p.max_fuel
	p.heat = 0.0
	p.jammed = false
	p.missile_cd = 0.0
	p.fold_cd = 0.0
	p.stun = 0.0
	_send(e, true)
	var ok := false
	for i in 8:
		await get_tree().process_frame
		ok = ok or bool(seen.call())
	_send(e, false)
	for i in 3:
		await get_tree().process_frame
		ok = ok or bool(seen.call())
	_need(ok, "%s did nothing" % what)


## Every key and button of the README does its work in a real flight, without a touch.
func _buttons() -> Variant:
	Options.data["flying"] = "thrusters"
	var before := Controls.device
	var f := main.flight
	var sim := f.sim
	var inp := f.view.inp
	var desk := f.desk
	f.autopilot = false
	await _frames(2)
	var thrusts := func() -> bool: return inp.thrust > 0.3
	var left := func() -> bool: return inp.turn < -0.5
	var right := func() -> bool: return inp.turn > 0.5
	var fires := func() -> bool: return inp.fire
	var folds := func() -> bool: return sim.player.fold_t > 0.0
	var darts := func(n: int) -> bool: return int(sim.wallet["missiles"]) < n
	var aims := func(want: Vector2) -> bool: return not is_nan(inp.aim) and Vector2.from_angle(inp.aim).dot(want) > 0.7
	var keys := func() -> bool: return Controls.device == Controls.KEYS and not f.hud.pad.visible
	var pads := func() -> bool: return Controls.device == Controls.PAD and not f.hud.pad.visible
	sim.wallet["missiles"] = 9

	Controls._use(Controls.TOUCH)
	await _try("The first key", _key(KEY_W), keys)
	for k in [KEY_W, KEY_UP]: await _try("Thrust " + OS.get_keycode_string(k), _key(k), thrusts)
	for k in [KEY_A, KEY_LEFT]: await _try("Left " + OS.get_keycode_string(k), _key(k), left)
	for k in [KEY_D, KEY_RIGHT]: await _try("Right " + OS.get_keycode_string(k), _key(k), right)
	await _try("Fire Space", _key(KEY_SPACE), fires)
	for k in [KEY_X, KEY_SHIFT]: await _try("Dart " + OS.get_keycode_string(k), _key(k), darts.bind(int(sim.wallet["missiles"])))
	for k in [KEY_C, KEY_F]: await _try("Fold " + OS.get_keycode_string(k), _key(k), folds)

	var move := InputEventMouseMotion.new()
	move.position = main.get_viewport().get_screen_transform() * _pointer()
	move.global_position = move.position
	move.relative = Vector2(90, 0)
	Input.parse_input_event(move)
	await _try("The right mouse button", _click(MOUSE_BUTTON_RIGHT), func() -> bool: return thrusts.call() and aims.call(Vector2(0.7, -0.5).normalized()))
	await _try("The left mouse button", _click(MOUSE_BUTTON_LEFT), fires)
	Controls.mouse_steer = false
	var far: float = Options.get_v("camera")
	await _try("The mouse wheel", _click(MOUSE_BUTTON_WHEEL_DOWN), func() -> bool: return float(Options.get_v("camera")) != far)
	Options.set_v("camera", far)

	Controls._use(Controls.TOUCH)
	await _try("The first button", _button(JOY_BUTTON_X), pads)
	Options.data["flying"] = "easy"
	await _try("The stick, up", _axis(JOY_AXIS_LEFT_Y, -1.0), aims.bind(Vector2.UP))
	await _try("The stick, right", _axis(JOY_AXIS_LEFT_X, 1.0), func() -> bool: return aims.call(Vector2.RIGHT))
	sim.player.a = PI
	sim.player.spin = 0.0
	await _try("The stick flies", _axis(JOY_AXIS_LEFT_X, -1.0), thrusts)
	Options.data["flying"] = "thrusters"
	await _try("The stick turns left", _axis(JOY_AXIS_LEFT_X, -1.0), left)
	await _try("The stick turns right", _axis(JOY_AXIS_LEFT_X, 1.0), right)
	await _try("Thrust A", _button(JOY_BUTTON_A), thrusts)
	await _try("Thrust LT", _axis(JOY_AXIS_TRIGGER_LEFT, 1.0), thrusts)
	await _try("D-pad up", _button(JOY_BUTTON_DPAD_UP), thrusts)
	await _try("D-pad left", _button(JOY_BUTTON_DPAD_LEFT), left)
	await _try("D-pad right", _button(JOY_BUTTON_DPAD_RIGHT), right)
	await _try("Fire RT", _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0), fires)
	for b in [JOY_BUTTON_RIGHT_SHOULDER]: await _try("Fire button %d" % b, _button(b), fires)
	for b in [JOY_BUTTON_X, JOY_BUTTON_LEFT_SHOULDER]: await _try("Dart button %d" % b, _button(b), darts.bind(int(sim.wallet["missiles"])))
	await _try("Fold B", _button(JOY_BUTTON_B), folds)

	for it in [["Q", _key(KEY_Q)], ["Y", _button(JOY_BUTTON_Y)]]:
		await _try("Navigator " + it[0], it[1], func() -> bool: return Controls.navigator)
		Controls.navigator = false
	for it in [["Tab", _key(KEY_TAB)], ["Back", _button(JOY_BUTTON_BACK)]]:
		var size: int = f.hud._radar_size
		await _try("Chart " + it[0], it[1], func() -> bool: return f.hud._radar_size != size)
	for it in [["T", _key(KEY_T), _key(KEY_ESCAPE)], ["right stick", _button(JOY_BUTTON_RIGHT_STICK), _button(JOY_BUTTON_B)]]:
		await _try("Tinker " + it[0], it[1], desk.busy)
		await _try("Closing the shop", it[2], func() -> bool: return not desk.busy() and not f.view.held)
	for it in [["Esc", _key(KEY_ESCAPE), _key(KEY_ENTER)], ["P", _key(KEY_P), _key(KEY_P)], ["Start", _button(JOY_BUTTON_START), _button(JOY_BUTTON_A)]]:
		await _try("Pause " + it[0], it[1], func() -> bool: return desk.busy() and f.view.held)
		_need(main.get_viewport().gui_get_focus_owner() != null, "the menu gives the %s player nothing to press" % it[0])
		var shots := [false]
		await _try("Resuming after " + it[0], it[2], func() -> bool:
			shots[0] = shots[0] or inp.fire
			return not desk.busy() and not f.view.held)
		_need(not shots[0], "closing the menu with %s fired a shot" % it[0])
	_send(_button(JOY_BUTTON_START), true)
	_send(_button(JOY_BUTTON_START), false)
	await _frames(3)
	_touch(0, Vector2(560, 610), true)
	await _frames(2)
	_need(desk.busy() and Controls.device == Controls.TOUCH and not f.hud.pad.enabled, "the touch controls woke up behind the menu")
	_touch(0, Vector2(560, 610), false)
	await _frames(2)
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	_need(not desk.busy() and f.hud.pad.enabled, "Android's Back did not close the menu")
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	_need(desk.busy() and f.view.held, "Android's Back did not pause the flight")
	f.close_menu()
	Controls.navigator = false
	f.autopilot = true
	Controls._use(before)
	return true


## The drawing board with a finger, with a gamepad, and the ship that comes out of it.
func _drawing() -> Variant:
	var before := Controls.device
	Controls._use(Controls.TOUCH)
	main.open_workshop()
	await _frames(6)
	var shop: WorkshopBox = main.desk.top().find_children("*", "", true, false).filter(func(n): return n is WorkshopBox)[0]
	shop._draw_own()
	await _frames(20)
	var box: DrawBox = main.desk.top().find_children("*", "", true, false).filter(func(n): return n is DrawBox)[0]
	var b := box.board
	box._put(Sketch.new().sheets)
	var where := func(x: int, y: int) -> Vector2: return b.get_global_rect().position + (Vector2(x, y) + Vector2(0.5, 0.5)) * b.cell
	_touch(0, where.call(8, 4), true)
	await _frames(1)
	for y in [12, 20]:
		var e := InputEventScreenDrag.new()
		e.position = main.get_viewport().get_screen_transform() * (where.call(8, y) as Vector2)
		Input.parse_input_event(e)
		await _frames(1)
	_touch(0, where.call(8, 20), false)
	await _frames(2)
	_need(box.sketch.count() == 34, "a finger should paint 17 squares and their mirror image, not %d" % box.sketch.count())
	box._step(true)
	_need(box.sketch.count() == 0, "undo did not take the stroke back")
	box._step(false)
	_need(box.sketch.count() == 34, "redo did not bring the stroke back")
	b.tool = 2
	b.spot = Vector2i(12, 10)
	b._press()
	_need(box.sketch.count() == 34, "fill ran out of an open outline")
	b.tool = 0
	Controls._use(Controls.PAD)
	b.grab_focus()
	b.spot = Vector2i(9, 12)
	await _press(JOY_BUTTON_A)
	_need(b.pen, "A does not take the pen")
	for i in 3:
		await _press(JOY_BUTTON_A)
		await _press(JOY_BUTTON_DPAD_RIGHT)
	_need(box.sketch.at(Sketch.HULL, 11, 12) > 0 and box.sketch.at(Sketch.HULL, 13, 12) > 0, "a gamepad does not paint")
	await _press(JOY_BUTTON_B)
	_need(not b.pen and main.desk.top().is_ancestor_of(b), "B should only put the pen down")
	var kept := box.sketch.code()
	await _press(JOY_BUTTON_B)
	await _frames(4)
	var own: Dictionary = Vault.hangar()[shop.at]
	_need(own.get("drawn", false) and own["drawing"] == kept, "the drawing was not kept")
	main.test_flight(own, 0)
	await _until(Main.FLIGHT, "a test flight with a drawn ship")
	main.flight.autopilot = true
	await _frames(40)
	_need(main.flight.sim.player.kit == own["kit"] and main.flight.sim.t > 0.3, "the drawn ship does not fly")
	main.flight._end(false, "", true)
	await _until(Main.DESKTOP, "back with the drawn ship")
	main.desk.shut_all()
	await _frames(2)
	Vault.save_hangar([])
	Controls._use(before)
	return true


func _run() -> void:
	_flying = str(Options.get_v("flying"))
	var t0 := Time.get_ticks_msec()
	await _until(Main.DESKTOP, "the desktop")
	_pace()
	await _pad_only()
	_need(await _drawing() == true, "_drawing broke off before its end")
	for shape in SHAPES:
		_shape(shape)
		for q in ["slots", "bin", "workshop", "options", "help", "new", "exit"]:
			main._asked(q)
			await _window(q)
		main.open_drawing("", func(_code): pass)
		await _window("drawing board")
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
		if i == 0: _need(await _fingers() == true, "_fingers broke off before its end")
		if i == 3: _need(await _buttons() == true, "_buttons broke off before its end")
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
	Options.data["flying"] = _flying                 # leave the settings as they were
	Options.save_file()
	print("SMOKE %s: %d checks, %d failed, %.0f s, canvas %s" % ["OK" if _bad == 0 else "FAILED", _seen, _bad, (Time.get_ticks_msec() - t0) / 1000.0, main.get_viewport().get_visible_rect().size])
	for f in DirAccess.get_files_at(Vault.folder): DirAccess.remove_absolute(Vault.folder.path_join(f))
	DirAccess.remove_absolute(Vault.folder)
	get_tree().quit(0 if _bad == 0 else 1)
