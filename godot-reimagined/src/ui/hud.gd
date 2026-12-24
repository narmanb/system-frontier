class_name Hud
extends CanvasLayer
## The in-flight desktop: a taskbar with segmented gauges along the top, small tool windows
## for orders and radar, balloons, comms, and the touch controls.

signal menu_asked
signal tinker_asked

const BAR_H := 58.0

var view: FlightView
var sim: SectorSim
var title := ""                         ## "C:\\KERNEL"
var hints := false                      ## first flights: Nib explains things
var root: Control
var marks: HudMarks
var pad: TouchPad
var radar: Radar

var _strip: PanelContainer
var _strip_box: BevelBox
var _corner: Control
var _menu: Button
var _task: Label
var _gauges := {}
var _counts := {}
var _warrant: Control
var _clock: Label
var _mute: Button
var _nav: Button
var _tinker: Button
var _orders: PanelContainer
var _orders_list: VBoxContainer
var _orders_key := ""
var _orders_t := 9.0
var _orders_open := true
var _orders_pin := false
var _radar_win: PanelContainer
var _radar_bar: Control
var _radar_name: Label
var _radar_field: Control
var _radar_size := 0                    ## 0 small, 1 the large sector chart, 2 only its title bar
var _taps: Array = []                   ## [control, action] for fingers after the first
var _note: PanelContainer
var _note_text: Label
var _note_icon: TextureRect
var _notes: Array = []
var _note_t := 0.0
var _comms: PanelContainer
var _comms_face: TextureRect
var _comms_name: Label
var _comms_team: Label
var _comms_text: Label
var _comms_box: BevelBox
var _says: Array = []
var _say_t := 0.0
var _said := 0.0
var _ticker: PanelContainer
var _ticker_name: Label
var _ticker_info: Label
var _ticker_gauge: Gauge
var _banner: Label
var _banner_sub: Label
var _banner_t := 0.0
var _banner_len := 1.0
var _dark: ColorRect
var _hurt := 0.0
var _stars := -1.0
var _narrow := false
var _t := 0.0
var _hint_state := {}
var _quiet := 0.0                       ## seconds since the last message
var _tip_id := ""                       ## the last tip Nib gave


func begin(v: FlightView, name_ := "", with_hints := false) -> void:
	layer = 10
	view = v
	sim = v.sim
	title = name_
	hints = with_hints
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Look.theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(root)
	_dark = ColorRect.new()
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/vignette.gdshader")
	_dark.material = mat
	_dark.visible = false
	root.add_child(_dark)
	marks = HudMarks.new()
	marks.view = view
	marks.sim = sim
	root.add_child(marks)
	_build_banner()
	_build_orders()
	_build_radar()
	_build_ticker()
	_build_note()
	_build_comms()
	pad = TouchPad.new()
	pad.sim = sim
	root.add_child(pad)
	_build_strip()
	pad.blocked = [_strip, _corner, _orders, _radar_win, _comms]
	_taps = [[_menu, func(): menu_asked.emit()], [_tinker, func(): tinker_asked.emit()], [_nav, _toggle_nav], [_mute, _toggle_mute],
		[_orders, toggle_orders], [_radar_bar, _radar_tapped.bind(true)], [_radar_win, _radar_tapped.bind(false)], [_corner, func(): menu_asked.emit()], [_comms, hurry]]
	view.told.connect(_told)
	Controls.device_changed.connect(_device)
	Options.changed.connect(_apply_options)
	get_viewport().size_changed.connect(_layout)
	_device(Controls.device)
	_apply_options()
	_layout()
	_refresh(0.0)


func _exit_tree() -> void:
	if Controls.device_changed.is_connected(_device):
		Controls.device_changed.disconnect(_device)
	if Options.changed.is_connected(_apply_options):
		Options.changed.disconnect(_apply_options)


# ------------------------------------------------------------------ building

func _mini(title_: String) -> Array:
	## A little tool window: [panel, body, title label, title bar].
	var p := PanelContainer.new()
	var f := Look.box(BevelBox.WINDOW, Look.FACE, Vector4(4, 4, 4, 4))
	f.shadow = 0.6
	p.add_theme_stylebox_override("panel", f)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := Look.vbox(3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(col)
	var bar := PanelContainer.new()
	var tb := Look.box(BevelBox.TITLE, Look.NAVY, Vector4(7, 0, 5, 1))
	tb.face2 = Look.SKY
	bar.add_theme_stylebox_override("panel", tb)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bar)
	var l := Look.label(title_, 18, Color("#fffdf4"), true)
	l.clip_text = true
	bar.add_child(l)
	return [p, col, l, bar]


func _build_strip() -> void:
	_strip = PanelContainer.new()
	_strip_box = Look.box(BevelBox.RAISED, Look.FACE, Vector4(6, 5, 6, 6))
	_strip.add_theme_stylebox_override("panel", _strip_box)
	_strip.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_strip)
	var row := Look.hbox(8)
	_strip.add_child(row)
	_menu = Look.tool("Launch", "menu", func(): menu_asked.emit())
	_menu.custom_minimum_size = Vector2(136, 46)
	row.add_child(_menu)
	# the running task
	var tb := PanelContainer.new()
	var tbox := Look.box(BevelBox.PRESSED, Color("#dcd8cd"), Vector4(8, 3, 10, 3))
	tb.add_theme_stylebox_override("panel", tbox)
	tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Look.hbox(7)
	tb.add_child(th)
	th.add_child(Look.pic(str(Book.mission(sim.kind)["icon"]), 32))
	_task = Look.label("", 20, Look.INK, true)
	_task.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	th.add_child(_task)
	row.add_child(tb)
	for g in [["hull", "hull", Color("#2f9a55"), 0.35], ["shield", "shield", Color("#2f86d8"), 0.0], ["heat", "heat", Color("#e8861c"), 0.0], ["fuel", "fuel", Color("#1f8f92"), 0.22]]:
		if g[0] == "shield" and sim.player.max_shield <= 0.0:
			continue
		var h := Look.hbox(3)
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(Look.pic(g[1], 30))
		var bar := Gauge.make(64, 30, g[2])
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.low = g[3]
		bar.fill_low = Color("#d6402f")
		h.add_child(bar)
		row.add_child(h)
		_gauges[g[0]] = bar
	for c in [["star", "star"], ["dart", "dart"], ["law", "law"]]:
		var h := Look.hbox(2)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(Look.pic(c[1], 30))
		var l := Look.label("0", 22, Look.INK, true)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		row.add_child(h)
		_counts[c[0]] = l
		if c[0] == "law": _warrant = h
	_tinker = Look.tool("", "tinker", func(): tinker_asked.emit())
	_tinker.custom_minimum_size = Vector2(56, 46)
	_tinker.visible = false
	row.add_child(_tinker)
	# the tray
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel", Look.box(BevelBox.WELL, Color("#c1bcb0"), Vector4(6, 2, 9, 2)))
	var tr := Look.hbox(4)
	tray.add_child(tr)
	_nav = Look.tray_button("compass", func(): _toggle_nav())
	tr.add_child(_nav)
	_mute = Look.tray_button("sound", _toggle_mute)
	tr.add_child(_mute)
	_clock = Look.label("0:00", 20, Look.INK, true)
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_clock.custom_minimum_size.x = 46
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(_clock)
	row.add_child(tray)
	# a generous invisible target around the menu button, right into the corner
	_corner = Control.new()
	_corner.mouse_filter = Control.MOUSE_FILTER_STOP
	_corner.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			menu_asked.emit())
	root.add_child(_corner)
	root.move_child(_corner, _strip.get_index())


func _build_orders() -> void:
	var w := _mini("Orders")
	_orders = w[0]
	_orders_list = Look.vbox(2)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 6)
	m.add_theme_constant_override("margin_right", 6)
	m.add_theme_constant_override("margin_bottom", 4)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(_orders_list)
	(w[1] as VBoxContainer).add_child(m)
	_orders.mouse_filter = Control.MOUSE_FILTER_STOP
	_orders.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			toggle_orders())
	(w[2] as Label).text = title if title != "" else "Orders"
	root.add_child(_orders)


func _build_radar() -> void:
	var w := _mini("Radar")
	_radar_win = w[0]
	_radar_name = w[2]
	_radar_bar = w[3]
	radar = Radar.new()
	radar.view = view
	radar.chart = view.stage.chart()
	_radar_field = Look.field(radar, Look.INK, Vector4(4, 4, 4, 4))
	_radar_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(w[1] as VBoxContainer).add_child(_radar_field)
	var marks_ := TitleMarks.new()
	marks_.hud = self
	_radar_bar.add_child(marks_)
	_radar_win.mouse_filter = Control.MOUSE_FILTER_STOP
	_radar_win.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_radar_tapped(_radar_bar.get_global_rect().grow(5).has_point(_radar_win.get_global_transform() * (e as InputEventMouseButton).position)))
	root.add_child(_radar_win)


## The two little title bar buttons: roll up, and small or large.
class TitleMarks extends Control:
	var hud: Hud

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ink := Color("#fffdf4")
		var r := Rect2(size.x - 18, size.y * 0.5 - 6, 13, 12)
		draw_rect(r, ink, false, 1.5)
		draw_line(r.position + Vector2(0, 2), r.position + Vector2(r.size.x, 2), ink, 2.5)
		if hud._radar_size == 1:
			draw_line(r.position + Vector2(4, 7), r.end - Vector2(4, 5), ink, 2.0)
		draw_line(Vector2(size.x - 42, r.end.y - 1), Vector2(size.x - 30, r.end.y - 1), ink, 2.5)


## The title bar rolls the window up and down; the picture itself switches between small and large.
func _radar_tapped(on_bar: bool) -> void:
	if on_bar:
		_radar_to(0 if _radar_size == 2 else 2)
	else:
		_radar_to(0 if _radar_size == 1 else 1)


func _radar_to(mode: int) -> void:
	_radar_size = mode
	Sound.ui("ui_click")
	_layout()


func _build_ticker() -> void:
	var w := _mini("")
	_ticker = w[0]
	_ticker_name = w[2]
	var col := Look.vbox(0)
	_ticker_gauge = Gauge.make(480, 28, Color("#b0266e"))
	_ticker_gauge.block = 17.0
	_ticker_info = Look.label("", 26, Look.INK, true)
	_ticker_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ticker_info.custom_minimum_size.x = 340
	col.add_child(_ticker_gauge)
	col.add_child(_ticker_info)
	(w[1] as VBoxContainer).add_child(col)
	root.add_child(_ticker)
	_ticker.visible = false


func _build_note() -> void:
	_note = PanelContainer.new()
	_note.add_theme_stylebox_override("panel", Look.box(BevelBox.TIP, Look.TIP, Vector4(10, 6, 14, 7)))
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := Look.hbox(9)
	_note.add_child(row)
	_note_icon = Look.pic("info", 34)
	row.add_child(_note_icon)
	_note_text = Look.label("", 22)
	_note_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_note_text)
	_note.visible = false
	root.add_child(_note)


func _build_comms() -> void:
	_comms = PanelContainer.new()
	_comms_box = Look.box(BevelBox.WINDOW, Look.FACE, Vector4(6, 6, 6, 6))
	_comms_box.shadow = 0.7
	_comms.add_theme_stylebox_override("panel", _comms_box)
	_comms.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: hurry())
	var row := Look.hbox(10)
	_comms.add_child(row)
	var frame := Look.portrait("Nib", 92)
	_comms_face = frame.get_child(0)
	row.add_child(frame)
	var col := Look.vbox(3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var bar := PanelContainer.new()
	var tb := Look.box(BevelBox.TITLE, Look.NAVY, Vector4(8, 1, 8, 2))
	tb.face2 = Look.SKY
	bar.add_theme_stylebox_override("panel", tb)
	col.add_child(bar)
	var head := Look.hbox(8)
	bar.add_child(head)
	_comms_name = Look.label("", 20, Color("#fffdf4"), true)
	head.add_child(_comms_name)
	_comms_team = Look.label("", 18, Color("#cfe4ff"))
	head.add_child(_comms_team)
	_comms_text = Look.para("", 23)
	_comms_text.add_theme_constant_override("line_spacing", -1)
	col.add_child(_comms_text)
	_comms.visible = false
	for c in _comms.find_children("*", "Control", true, false): (c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_comms)


func _build_banner() -> void:
	Look._fonts()
	_banner = Label.new()
	_banner.add_theme_font_override("font", Look.display)
	_banner.add_theme_color_override("font_color", Color("#fff8e6"))
	_banner.add_theme_color_override("font_outline_color", Color("#14152e"))
	_banner.add_theme_color_override("font_shadow_color", Color(0.04, 0.03, 0.14, 0.45))
	_banner.add_theme_constant_override("outline_size", 22)
	_banner.add_theme_constant_override("shadow_offset_x", 7)
	_banner.add_theme_constant_override("shadow_offset_y", 11)
	_banner.add_theme_constant_override("shadow_outline_size", 22)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_banner)
	_banner_sub = Label.new()
	_banner_sub.add_theme_font_override("font", Look.bold)
	_banner_sub.add_theme_font_size_override("font_size", 30)
	_banner_sub.add_theme_color_override("font_color", Color("#fff8e6"))
	_banner_sub.add_theme_color_override("font_outline_color", Color("#14152e"))
	_banner_sub.add_theme_constant_override("outline_size", 12)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_banner_sub)
	_banner.visible = false
	_banner_sub.visible = false


# ------------------------------------------------------------------ layout

func _layout() -> void:
	var full := get_viewport().get_visible_rect().size
	var safe := Look.safe_rect(get_viewport())
	_narrow = safe.size.x < 1420.0
	marks.safe = safe
	pad.safe = safe
	_strip.position = Vector2(-3, -3)
	_strip.size = Vector2(full.x + 6, BAR_H + 3 + safe.position.y)
	_strip_box.content_margin_left = safe.position.x + 9
	_strip_box.content_margin_right = full.x - safe.end.x + 9
	_strip_box.content_margin_top = safe.position.y + 7
	_corner.position = Vector2.ZERO
	_corner.size = Vector2(safe.position.x + 170, BAR_H + safe.position.y + 26)
	var y := BAR_H + safe.position.y + 8
	_orders.position = Vector2(safe.position.x + 8, y)
	# the large chart leaves room for the thumb buttons under it
	var wide := 196.0
	if _radar_size == 1: wide = 400.0 if pad.enabled else minf(560.0, safe.size.x * 0.36)
	_radar_name.text = "Sector Chart" if _radar_size == 1 else "Radar"
	_radar_field.visible = _radar_size != 2
	radar.custom_minimum_size = Vector2(wide, roundf(wide * sim.size.y / sim.size.x))
	_radar_name.custom_minimum_size.x = 196.0 if _radar_size == 2 else 0.0
	(_radar_bar.get_child(1) as Control).queue_redraw()
	_radar_win.reset_size()
	_radar_win.position = Vector2(safe.end.x - _radar_win.get_combined_minimum_size().x - 8, y)
	_comms.custom_minimum_size.x = 540.0 if _narrow else 620.0
	(_dark.material as ShaderMaterial).set_shader_parameter("canvas", full)
	_place()


func _place() -> void:
	var full := get_viewport().get_visible_rect().size
	var safe := pad.safe
	var mid := safe.get_center().x
	var y := BAR_H + safe.position.y + 8
	if _ticker.visible:
		_ticker.reset_size()
		_ticker.position = Vector2(mid - _ticker.size.x * 0.5, y).round()
		y += _ticker.size.y + 8
	if _note.visible:
		_note.reset_size()
		var k := clampf(_note_t * 6.0, 0.0, 1.0)
		_note.position = Vector2(mid - _note.size.x * 0.5, y - 14.0 * (1.0 - k)).round()
		_note.modulate.a = k
	if _comms.visible:
		_comms.reset_size()
		var k := clampf(_said * 5.0, 0.0, 1.0) * clampf(_say_t * 5.0, 0.0, 1.0)
		_comms.position = Vector2(mid - _comms.size.x * 0.5, (safe.end.y - _comms.size.y - 12 + 30.0 * (1.0 - k)) if not (_narrow and pad.visible) else y - 30.0 * (1.0 - k)).round()
		_comms.modulate.a = k
	if _banner.visible:
		var fs := _banner.get_theme_font_size("font_size")
		_banner.size = Vector2(full.x, fs * 1.3)
		_banner.position = Vector2(mid - full.x * 0.5, full.y * 0.40 - fs * 0.65)
		_banner.pivot_offset = _banner.size * 0.5
		_banner_sub.size = Vector2(full.x, 40)
		_banner_sub.position = Vector2(mid - full.x * 0.5, _banner.position.y + _banner.size.y + 2)


func _device(kind: String) -> void:
	pad.visible = kind == Controls.TOUCH
	pad.enabled = kind == Controls.TOUCH and not view.held and sim.choice.is_empty()
	if kind != Controls.TOUCH:
		pad.release()
	if _radar_size == 1: _layout()


## The engine turns only the first finger into clicks. While one thumb steers, taps by the
## others arrive here.
func _input(e: InputEvent) -> void:
	if not (e is InputEventScreenTouch) or not e.pressed or e.index == 0 or view == null or view.held:
		return
	var p := (root.make_input_local(e) as InputEventScreenTouch).position
	for t in _taps:
		var c: Control = t[0]
		if c.is_visible_in_tree() and c.get_global_rect().grow(5).has_point(p):
			get_viewport().set_input_as_handled()
			if c in [_menu, _tinker, _nav, _mute]: Sound.ui("ui_click")
			(t[1] as Callable).call()
			return


func _apply_options() -> void:
	_mute.icon = Look.icon("mute" if Options.get_v("mute") else "sound")
	view.shake_scale = float(Options.get_v("shake"))
	view.reach = float(Options.get_v("camera"))


# ------------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	if sim == null or sim.player == null:
		return
	if view.held:
		return
	_t += dt
	_refresh(dt)


func _refresh(dt: float) -> void:
	var p := sim.player
	var hull: Gauge = _gauges["hull"]
	hull.value = p.health()
	hull.pulse = p.health() < 0.3
	if _gauges.has("shield"):
		(_gauges["shield"] as Gauge).value = p.shield / p.max_shield
	var heat: Gauge = _gauges["heat"]
	heat.value = p.heat / 100.0
	heat.ghost = 0.0
	heat.fill = Color("#d6402f") if p.jammed or p.heat > 86.0 else Color("#e8861c")
	heat.pulse = p.jammed
	var fuel: Gauge = _gauges["fuel"]
	fuel.value = p.fuel / p.max_fuel
	fuel.ghost = 0.0
	fuel.pulse = p.fuel < p.max_fuel * 0.12
	# stars count up instead of jumping
	var credits := float(sim.wallet["credits"])
	if _stars < 0.0: _stars = credits
	_stars = move_toward(_stars, credits, dt * maxf(30.0, absf(credits - _stars) * 5.0))
	(_counts["star"] as Label).text = Look.money(roundi(_stars))
	(_counts["dart"] as Label).text = str(sim.wallet["missiles"])
	var w := int(sim.wallet["warrant"])
	_warrant.visible = w > 0
	(_counts["law"] as Label).text = str(w)
	_clock.text = "%d:%02d" % [int(sim.t) / 60, int(sim.t) % 60]
	var name_ := str(Book.mission(sim.kind)["name"])
	_task.text = sim.mission.status() if _narrow else "%s  %s" % [name_, sim.mission.status()]
	_nav.modulate = Color.WHITE if Controls.navigator else Color(1, 1, 1, 0.45)
	var need := (p.fuel < p.max_fuel * 0.16 or p.health() < 0.35) and int(sim.wallet["credits"]) >= 8 and not p.dead and sim.leaving <= 0.0
	_tinker.visible = need
	if need: _tinker.modulate = Color.WHITE if fposmod(_t, 0.8) < 0.5 else Color(1.25, 1.1, 0.8)
	_orders_tick(dt)
	_ticker_tick()
	_note_tick(dt)
	_say_tick(dt)
	_banner_tick(dt)
	_dark_tick(dt)
	if hints: _hint_tick()
	_place()


func _orders_tick(dt: float) -> void:
	var steps := sim.mission.steps()
	_orders_t = maxf(0.0, _orders_t - dt)
	var open := _orders_pin or _orders_t > 0.0
	var key := str(open)
	for s in steps: key += str(s["text"]) + str(s["done"])
	if key == _orders_key:
		return
	var texts := ""
	for s in steps: texts += str(s["done"])
	if _hint_state.get("orders", "") != texts:
		_hint_state["orders"] = texts
		_orders_t = maxf(_orders_t, 6.0)
		open = true
	_orders_key = key
	_orders_open = open
	for c in _orders_list.get_children():
		c.queue_free()
		_orders_list.remove_child(c)
	var shown := 0
	for i in steps.size():
		var s: Dictionary = steps[i]
		if not open and (s["done"] or shown >= 1) and not (i == steps.size() - 1 and shown == 0):
			continue
		shown += 1
		var row := Look.hbox(6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mark := Look.pic("check" if s["done"] else "right", 20)
		if not s["done"]: mark.modulate = Color(1, 1, 1, 0.75)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mark)
		row.add_child(Look.label(str(s["text"]), 20, Look.DIM if s["done"] else Look.INK))
		_orders_list.add_child(row)
	_orders.reset_size()


## Tab, or Back on a gamepad: orders and the large sector chart together.
func toggle_chart() -> void:
	var open := _radar_size != 1
	if open != _orders_open or not open: toggle_orders()
	_radar_to(1 if open else 0)


func toggle_orders() -> void:
	_orders_pin = not _orders_open
	_orders_t = 0.0
	_orders_key = ""
	Sound.ui("ui_click")


func _toggle_mute() -> void:
	Options.set_v("mute", not Options.get_v("mute"))


func _toggle_nav() -> void:
	Controls.navigator = not Controls.navigator
	Controls.release()
	note("Navigator is flying. Touch the controls to take over." if Controls.navigator else "You have the ship.", "compass", 2.4)


func _ticker_tick() -> void:
	var m := sim.mission
	var show := false
	var bar := false
	match sim.kind:
		"boss", "blackhole", "duel", "endless":
			for s in sim.ships:
				if s.boss in ["blot", "crane", "shredder"] or s.champion:
					show = true
					bar = true
					_ticker_name.text = s.name if s.boss != "" else "%s, champion of the %s" % [s.name, s.team]
					_ticker_gauge.value = s.health()
					_ticker_gauge.fill = {"blot": Color("#b0266e"), "crane": Color("#3b86cf"), "shredder": Color("#6f6a61")}.get(s.boss, Color("#d6402f"))
					_ticker_gauge.pulse = s.shielded
			if sim.kind == "endless" and not bar:
				show = m.wave > 0
				_ticker_name.text = "Recycle Bin"
				_ticker_info.text = "Wave %d     %s     %s pts" % [m.wave, m.status(), Look.money(m.score)]
		"race":
			show = true
			_ticker_name.text = "Comet Post Race"
			_ticker_info.text = "%s     Lap %d/%d     %d:%04.1f" % [m._ordinal(m.place()), m.lap(), m.LAPS, int(m.clock) / 60, fposmod(m.clock, 60.0)]
	_ticker.visible = show
	_ticker_gauge.visible = bar
	_ticker_info.visible = not bar


# ------------------------------------------------------------------ messages

func note(text: String, icon := "info", hold := 3.0) -> void:
	for n in _notes:
		if n[0] == text:
			return
	_notes.append([text, icon, hold])
	if _notes.size() > 4:
		_notes.remove_at(1)


func _note_tick(dt: float) -> void:
	if _note.visible:
		_note_t += dt
		var hold := float(_notes[0][2]) if _notes.size() < 2 else minf(float(_notes[0][2]), 1.5)
		if _note_t > hold:
			_notes.pop_front()
			_note.visible = false
	if not _note.visible and not _notes.is_empty():
		_note_t = 0.0
		_note_text.text = _notes[0][0]
		_note_icon.texture = Look.icon(_notes[0][1])
		_note.visible = true
		Sound.play("note", 0.55)


## A message window with the speaker's portrait. `who` is a portrait name.
func say(who: String, name_: String, team: String, text: String, hold := 0.0, voice := "say_soft") -> void:
	if _says.size() >= 2:
		_says.pop_back()
	_says.append([who, name_, team, text, hold if hold > 0.0 else 1.6 + text.length() * 0.042, voice])
	if _comms.visible and _said > 1.6:
		_say_t = minf(_say_t, 0.2)


## A tap on the message: first the whole text at once, then away with it.
func hurry() -> void:
	if not _comms.visible: return
	if _comms_text.visible_characters < _comms_text.text.length():
		_said = 100.0
		_comms_text.visible_characters = -1
	else:
		_say_t = 0.0
	Sound.ui("ui_click")


func _say_tick(dt: float) -> void:
	if _comms.visible:
		_said += dt
		_say_t -= dt
		_comms_text.visible_characters = int(_said * 70.0)
		if _say_t <= 0.0:
			_comms.visible = false
			_says.pop_front()
	if not _comms.visible and not _says.is_empty():
		var s: Array = _says[0]
		if s[0] != "Nib": _tip_id = ""
		_said = 0.0
		_say_t = s[4]
		_comms_face.texture = Look.face(s[0])
		_comms_name.text = s[1]
		_comms_team.text = s[2]
		_comms_text.text = s[3]
		_comms_text.visible_characters = 0
		_comms.visible = true
		Sound.play(s[5], 0.6)


const VOICE := {"Menders": "say_soft", "Pulpkin": "say_odd", "Vellum": "say_law", "Registry": "say_law", "Tatterjacks": "say_rough", "Silverfish": "say_odd", "Unbound": "say_soft", "Comet Post": "say_soft"}


func banner(text: String, sub := "", size_ := 120, hold := 1.6, color := Color("#fff8e6")) -> void:
	_banner.text = text
	_banner_sub.text = sub
	_banner.add_theme_font_size_override("font_size", size_)
	_banner.add_theme_color_override("font_color", color)
	_banner.visible = true
	_banner_sub.visible = sub != ""
	_banner_t = 0.0
	_banner_len = hold


func _banner_tick(dt: float) -> void:
	if not _banner.visible:
		return
	_banner_t += dt
	var a := clampf(_banner_t / 0.16, 0.0, 1.0)
	var out := smoothstep(_banner_len - 0.3, _banner_len, _banner_t)
	var pop := 1.0 + 0.5 * pow(1.0 - a, 2.0) - 0.06 * sin(clampf((_banner_t - 0.16) / 0.2, 0.0, 1.0) * PI)
	_banner.scale = Vector2(pop, pop * (1.0 - out * 0.96))      # folds flat on its way out
	_banner.modulate.a = a
	_banner_sub.modulate.a = a * (1.0 - out)
	if _banner_t >= _banner_len:
		_banner.visible = false
		_banner_sub.visible = false


func _dark_tick(dt: float) -> void:
	_hurt = maxf(0.0, _hurt - dt * 1.5)
	var p := sim.player
	var want := _hurt
	if p.health() < 0.3 and not p.dead:
		want = maxf(want, 0.30 + 0.16 * sin(_t * 5.0))
	if p.dead:
		want = 0.8
	_dark.visible = want > 0.02 and (bool(Options.get_v("flash")) or p.health() < 0.3)
	if _dark.visible:
		(_dark.material as ShaderMaterial).set_shader_parameter("amount", want)


# ------------------------------------------------------------------ events

func _told(e: Dictionary) -> void:
	var pos: Vector2 = e.get("pos", sim.player.pos)
	match str(e["k"]):
		"note": note(e["text"], e["icon"], e["hold"])
		"say": say(e["team"], e["who"], e["team"], e["text"], 0.0, VOICE.get(e["team"], "say_soft"))
		"hurt":
			_hurt = minf(1.0, _hurt + 0.12 + float(e["hull"]) * 0.035)
			if e["from"] != Vector2.INF and e["n"] > 1.0:
				marks.struck(e["from"], float(e["n"]))
			if e["n"] > 1.0:
				Controls.rumble(0.3, clampf(float(e["n"]) / 14.0, 0.2, 1.0), 0.16)
		"file":
			marks.rise("+%d" % roundi(e["value"]) if not e["blotted"] else "INK!", pos, HudMarks.GOLD if not e["blotted"] else Color("#ff7ab8"), 28)
		"pickup":
			match str(e["kind"]):
				"star": marks.rise("+%d" % roundi(e["amount"]), pos, HudMarks.GOLD, 22)
				"fuel": marks.rise("Fuel", pos, Color("#8fd8ff"), 22)
				"tape": marks.rise("+%d hull" % roundi(e["amount"]), pos, Color("#9ff0b0"), 22)
				"darts": marks.rise("+%d darts" % roundi(e["amount"]), pos, Color("#ffb0a0"), 22)
				"disk": pass
				_: marks.rise("+1 %s" % e["kind"], pos, Color("#d8c8ff"), 24)
		"relation":
			if absf(float(e["amount"])) >= 4.0:
				marks.rise("%s %+d" % [e["team"], roundi(e["amount"])], sim.player.pos, Color("#9ff0b0") if e["amount"] > 0 else Color("#ff9a8a"), 20)
		"clean": marks.rise("Cleaned", pos, Color("#a8ffd8"), 24)
		"link": marks.rise("Quick link!" if e["quick"] else "Linked", pos, Color("#a8f0ff"), 28)
		"wrong":
			note("Out of order. Block %d comes next." % e["want"], "blocks", 2.0)
			Sound.ui("ui_deny")
		"deny": Sound.ui("ui_deny")
		"count":
			var n := int(e["n"])
			banner(str(n) if n > 0 else "GO!", "", 190, 0.95 if n > 0 else 0.8, Color("#fff8e6") if n > 0 else HudMarks.GOLD)
		"ring":
			if not e["last"]:
				marks.rise("Ring %d" % e["n"], pos, HudMarks.GOLD, 26)
		"wave": banner("WAVE %d" % e["n"], "%d ships inbound" % e["count"], 130, 1.8)
		"wave_clear": banner("ALL CLEAR", "+%d points" % e["bonus"], 110, 1.7, HudMarks.GOLD)
		"champion": banner("CHAMPION", "%s of the %s" % [e["name"], e["team"]], 110, 1.9)
		"disk": banner("MASTER DISK", "Recovered", 120, 2.2, HudMarks.GOLD)
		"boss_stage":
			if int(e.get("stage", 0)) > 0:
				banner(["", "IT SPLITS", "IT FLOODS"][clampi(int(e["stage"]), 0, 2)], "", 110, 1.6, Color("#ff7ab8"))
		"gate": banner("GATE OPEN", "", 96, 1.4, Color("#a8f0ff"))
		"inspect": _hint_state["inspect"] = e["k01"]
		"cool": marks.rise("Guns ready", sim.player.pos, Color("#d8f4ff"), 20)


# ------------------------------------------------------------------ first flight

## Nib explains one thing at a time, only when it matters, and leaves pauses in between.
func _hint_tick() -> void:
	if view.intro < 1.0 or sim.player.dead or not Options.get_v("hints"):
		return
	var p := sim.player
	if _comms.visible:
		_quiet = 0.0
		if _tip_id in ["helm", "bar"] and p.vel.length() > 60.0: _say_t = minf(_say_t, 0.2)     # understood
		return
	_quiet += get_process_delta_time()
	var seen: Dictionary = Options.get_v("tips_seen")
	var real := Controls.thrusters()
	if not seen.has("helm"):
		if real: _tip("helm", {"touch": "Slide the bar to turn. Hold THRUST to fly. No brakes!", "keys": "A and D turn, W is thrust. No brakes!", "pad": "Left stick turns. Hold A or LT to thrust. No brakes!"}[Controls.device])
		else: _tip("helm", {"touch": "Left thumb steers. Push further to fly.", "keys": "A and D turn, W is thrust.", "pad": "Left stick steers. Push further to fly."}[Controls.device])
	elif real and Controls.device == Controls.TOUCH and not seen.has("bar") and _quiet > 1.0:
		_tip("bar", "The turn bar stays where you leave it. Tap its middle to fly straight.")
	elif real and not seen.has("spin") and absf(p.spin) > 4.0:
		_tip("spin", "Spinning! Steer against it to catch the ship.")
	if _quiet < 7.0:
		return
	if p.heat > 60.0 and not seen.has("heat"):
		_tip("heat", "Watch the heat. At the top, the guns lock.")
	elif not seen.has("fire") and _foe_near(620.0):
		_tip("fire", "Company! %s shoots, %s is a homing dart." % [Controls.hint("fire"), Controls.hint("dart")])
	elif real and Controls.device == Controls.TOUCH and seen.has("fire") and not seen.has("both"):
		_tip("both", "Press between THRUST and FIRE to do both.")
	elif not seen.has("fold") and sim.t - p.hurt_at < 3.0:
		_tip("fold", "%s dashes right through shots." % Controls.hint("fold"))
	elif not seen.has("files") and sim.files.any(func(f: LooseFile) -> bool: return f.blotted and sim.dist(p.pos, f.pos) < 480.0):
		_tip("files", "That pink file is infected. Shoot the ink off first.")
	elif not seen.has("drift") and p.vel.length() > p.max_speed * 0.8 and sim.t > 20.0:
		_tip("drift", "To stop, turn round and thrust the other way.")
	elif p.fuel < p.max_fuel * 0.4 and not seen.has("fuel"):
		_tip("fuel", "Fuel is low. Blue canisters refill the tank.")
	elif sim.gate_open and not seen.has("gate"):
		_tip("gate", "The gate is open. Follow the gold arrow.")


func _foe_near(reach: float) -> bool:
	for s in sim.ships:
		if not s.dead and PilotAI.is_hostile(sim, s) and sim.dist(s.pos, sim.player.pos) < reach:
			return true
	return false


func _tip(id: String, text: String) -> void:
	var seen: Dictionary = (Options.get_v("tips_seen") as Dictionary).duplicate()
	seen[id] = true
	Options.set_v("tips_seen", seen)
	_tip_id = id
	say("Nib", "Nib", "Navigator", text, 0.0, "say_odd")
