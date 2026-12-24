extends Node
## Autoload "Controls": one place that knows about touch, keys, mouse and gamepads.
## The HUD's touch pad writes into `touch`; `fill()` merges everything into a PilotInput.

signal device_changed(kind: String)

const TOUCH := "touch"
const KEYS := "keys"
const PAD := "pad"
const TILT := 0.875                    ## screen-vertical foreshortening of the flight plane

var device := KEYS
## Written by the touch pad: aim vector (length 0..1) and held buttons.
var touch := {"aim": Vector2.ZERO, "thrust": false, "fire": false, "dart": false, "fold": false}
var navigator := false                 ## autopilot is flying
var mouse_steer := false
var mouse_dir := Vector2.RIGHT         ## from the ship to the pointer, on screen
var _nav := Navigator.new()
var _dart := false
var _fold := false
var _spent := false                    ## the fire button closed a window: let go before it shoots again
var _held_aim := NAN
var _mouse_moved := 0.0
var _felt := 0.0
var _felt_until := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# the engine's own menu actions know only keys: A presses, B goes back
	for it in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new()
		e.device = -1
		e.button_index = it[1]
		InputMap.action_add_event(it[0], e)
	device = TOUCH if DisplayServer.is_touchscreen_available() and OS.has_feature("mobile") else KEYS


func _use(kind: String) -> void:
	if device != kind:
		device = kind
		device_changed.emit(kind)


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		_use(TOUCH)
	elif e is InputEventJoypadButton:
		if e.pressed: _use(PAD)
	elif e is InputEventJoypadMotion:
		if absf(e.axis_value) > 0.45: _use(PAD)
	elif e is InputEventKey:
		if e.pressed and not e.echo:
			_use(KEYS)
			if e.is_action("turn_left") or e.is_action("turn_right"):
				mouse_steer = false
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.pressed: _use(KEYS)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION:
		_mouse_moved = minf(200.0, _mouse_moved + e.relative.length())
	if e.is_action_pressed("dart"): _dart = true
	if e.is_action_pressed("fold"): _fold = true


## Forget held buttons, for instance when a menu opens.
func release() -> void:
	touch["aim"] = Vector2.ZERO
	touch["thrust"] = false
	touch["fire"] = false
	touch["dart"] = false
	touch["fold"] = false
	_dart = false
	_fold = false
	_spent = Input.is_action_pressed("fire")
	_mouse_moved = 0.0


func thrusters() -> bool:
	return str(Options.get_v("flying")) != "easy"


func hint(action: String) -> String:
	var table := {
		KEYS: {"fire": "Space", "dart": "X", "fold": "C", "nav": "Q", "pause": "Esc", "steer": "A D W", "thrust": "W", "ok": "Enter", "back": "Esc"},
		PAD: {"fire": "RT", "dart": "X", "fold": "B", "nav": "Y", "pause": "Start", "steer": "Left stick", "thrust": "A", "ok": "A", "back": "B"},
		TOUCH: {"fire": "FIRE", "dart": "DART", "fold": "FOLD", "nav": "NAV", "pause": "Menu", "steer": "Left thumb", "thrust": "THRUST", "ok": "Tap", "back": "Back"}}
	return str(table[device].get(action, ""))


## Shakes the gamepad, and the device itself on phones and handhelds. Strengths run 0..1.
func rumble(weak: float, strong: float, time: float) -> void:
	if not Options.get_v("rumble"):
		return
	var ms := Time.get_ticks_msec()
	if ms < _felt_until and strong <= _felt * 1.25:    # a blow never cuts off a harder one
		return
	_felt_until = ms + int(time * 1000.0)
	_felt = strong
	if device == PAD:
		for id in Input.get_connected_joypads():
			Input.start_joy_vibration(id, weak, strong, time)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(clampi(int(time * 320.0), 14, 160), clampf(maxf(weak, strong), 0.12, 1.0))


func fill(inp: PilotInput, sim: SectorSim) -> void:
	_spent = _spent and Input.is_action_pressed("fire")
	inp.fire = Input.is_action_pressed("fire") and not _spent or bool(touch["fire"])
	inp.dart = _dart or bool(touch["dart"])
	inp.fold = _fold or bool(touch["fold"])
	_dart = false
	_fold = false
	var cone := deg_to_rad(9.0) * float(Options.get_v("assist"))
	var stick := Vector2(Input.get_axis("aim_left", "aim_right"), Input.get_axis("aim_up", "aim_down"))
	var t: Vector2 = touch["aim"]
	var manual := false
	var real := thrusters()
	var burn := maxf(Input.get_action_strength("thrust"), 1.0 if touch["thrust"] else 0.0)
	if real and (t.x != 0.0 or touch["thrust"] or absf(stick.x) > 0.20):
		manual = true
		inp.assist = cone
		if t.x != 0.0:
			inp.turn = t.x                                     # the turn bar: halfway is half the turn
		else:
			var x := stick.x if absf(stick.x) > 0.20 else Input.get_axis("turn_left", "turn_right")
			inp.turn = signf(x) * pow(clampf((absf(x) - 0.10) / 0.75, 0.0, 1.0), 1.35)      # fine near the middle
		inp.thrust = burn
	elif not real and t.length() > 0.12:
		manual = true
		inp.assist = cone
		_steer(inp, sim, t, 0.52)
	elif not real and stick.length() > 0.24:
		manual = true
		inp.assist = cone
		_steer(inp, sim, stick, 0.50)
		inp.thrust = maxf(inp.thrust, Input.get_action_strength("thrust"))
	else:
		inp.turn = Input.get_axis("turn_left", "turn_right")
		inp.thrust = Input.get_action_strength("thrust")
		inp.assist = cone if device != KEYS else cone * 0.45
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and device == KEYS:
			mouse_steer = true
			inp.thrust = 1.0
		if device == KEYS and _mouse_moved > 60.0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			mouse_steer = true
		if mouse_steer and device == KEYS:
			inp.fire = inp.fire or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
			if mouse_dir.length() > 24.0:
				inp.aim = Vector2(mouse_dir.x, mouse_dir.y / TILT).angle()
			manual = manual or inp.thrust > 0.1
		manual = manual or absf(inp.turn) > 0.1 or inp.thrust > 0.1
	if Options.get_v("autofire") and device != KEYS and not inp.fire and not sim.player.jammed and sim.player.heat < 82.0:
		inp.fire = _lined_up(sim)
	if navigator:
		if manual or inp.fire or inp.fold:
			navigator = false
			_nav = Navigator.new()
		else:
			var keep := inp.dart
			_nav.drive(sim, inp, SectorSim.TICK)
			inp.dart = inp.dart or keep
	inp.thrusters = real


## Easy flying: point where you want to go. a light push only turns the ship, a firm push flies it.
func _steer(inp: PilotInput, sim: SectorSim, v: Vector2, engage: float) -> void:
	var p := v.length()
	inp.aim = Vector2(v.x, v.y / TILT).angle()
	var want := smoothstep(engage, 0.92, p)
	# ease off while the nose is still far from the wanted heading, so turns stay tight
	var off := absf(angle_difference(sim.player.a, inp.aim))
	inp.thrust = want * (1.0 if off < 0.9 else lerpf(1.0, 0.25, clampf((off - 0.9) / 1.4, 0.0, 1.0)))


func _lined_up(sim: SectorSim) -> bool:
	for s in sim.ships:
		if not s.dead and PilotAI.is_hostile(sim, s):
			var d := sim.to(sim.player.pos, s.pos)
			if d.length() < 470.0 and absf(angle_difference(sim.player.a, d.angle())) < 0.16:
				return true
	return false
