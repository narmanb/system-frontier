class_name OptionsBox
extends RefCounted
## The Options window: tabs for display, sound, controls and game. Changes apply at once.

static func make(close: Callable) -> Win:
	var w := Win.make("Options", "gear", true)
	w.on_close = close
	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(840, 470)
	tabs.theme = Look.theme()
	w.body.add_child(tabs)
	tabs.add_child(_display())
	tabs.add_child(_sound())
	tabs.add_child(_controls())
	tabs.add_child(_game())
	for i in 4:
		tabs.set_tab_icon(i, Look.icon(["screen", "sound", "pad", "file"][i]))
	tabs.tab_changed.connect(func(_i): Sound.ui("ui_move"))
	w.add_child(TabKeys.new(tabs))
	var foot := Look.hbox(12)
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_child(Look.label("Changes apply immediately.", Look.SMALL, Look.DIM))
	foot.add_child(Look.gap(0, 0, true))
	foot.add_child(Look.button("OK", close, "check", Vector2(170, 68)))
	w.body.add_child(foot)
	return w


## Shoulder buttons and Page keys flip through tabs.
class TabKeys extends Node:
	var tabs: TabContainer

	func _init(t: TabContainer) -> void:
		tabs = t
		tabs.tab_focus_mode = Control.FOCUS_NONE

	func _ready() -> void:
		(get_parent() as Win).whisper("LB and RB turn pages", "Page Up and Page Down turn pages")

	func _unhandled_input(e: InputEvent) -> void:
		var d := 0
		if e.is_action_pressed("tab_next"): d = 1
		elif e.is_action_pressed("tab_prev"): d = -1
		if d != 0:
			get_viewport().set_input_as_handled()
			tabs.current_tab = posmod(tabs.current_tab + d, tabs.get_tab_count())
			Win.focus_first(tabs.get_current_tab_control())


static func page(name_: String) -> Array:
	var s := Scroller.new()
	s.name = name_
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var pad := MarginContainer.new()                # keeps the text clear of the scroll bar
	pad.add_theme_constant_override("margin_right", 16)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(pad)
	var col := Look.vbox(12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(col)
	return [s, col]


static func row(text: String, c: Control, note := "") -> Control:
	var h := Look.hbox(14)
	h.custom_minimum_size.y = 58
	var v := Look.vbox(-2)
	v.custom_minimum_size.x = 250
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(Look.label(text))
	if note != "":
		v.add_child(Look.label(note, 18, Look.DIM))
	h.add_child(v)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(c)
	return h


static func slider(key: String, lo: float, hi: float, percent := true) -> Control:
	var h := Look.hbox(12)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = float(Options.get_v(key))
	s.custom_minimum_size = Vector2(200, 56)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(s)
	var l := Look.label("", Look.BODY, Look.INK, true)
	l.custom_minimum_size.x = 74
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	var show := func(v: float): l.text = "%d%%" % roundi(v * 100.0) if percent else "%.1f" % v
	show.call(s.value)
	s.value_changed.connect(func(v: float):
		show.call(v)
		Options.set_v(key, v)
		if key in ["master", "effects"]: Sound.play("ui_move", 0.6))
	return h


static func check(text: String, key: String) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = bool(Options.get_v(key))
	c.custom_minimum_size.y = 60
	c.theme = Look.theme()
	c.toggled.connect(func(on: bool):
		Options.set_v(key, on)
		Sound.ui("ui_click"))
	return c


## A row of buttons where one stays pressed. options: [[label, value]...]
static func pick(options: Array, value: Variant, act: Callable) -> HBoxContainer:
	var h := Look.hbox(4)
	var g := ButtonGroup.new()
	for o in options:
		var b := Look.button(o[0], Callable(), "", Vector2(100, 62))
		b.toggle_mode = true
		b.button_group = g
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.button_pressed = o[1] == value
		var on := Look.box(BevelBox.PRESSED, Color("#e9e4d6"), Vector4(18, 12, 14, 8))
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_stylebox_override("hover_pressed", on)
		b.toggled.connect(func(p: bool): if p: act.call(o[1]))
		h.add_child(b)
	return h


static func _display() -> Control:
	var p := page("Display")
	var col: VBoxContainer = p[1]
	var about := Look.label("", Look.SMALL, Look.DIM)
	var tell := func(q: int): about.text = ["70% resolution, hard shadows, thinner effects. Best battery life.", "90% resolution, soft shadows. Suggested for phones and handhelds.", "Full resolution, 4x smoothing, sharp soft shadows. For PCs and fast phones."][q]
	tell.call(Options.quality())
	col.add_child(row("Picture quality", pick([["Low", 0], ["Medium", 1], ["High", 2]], Options.quality(), func(v):
		Options.set_v("quality", v)
		tell.call(v)), "New sectors use it fully"))
	col.add_child(about)
	col.add_child(row("Frame rate", pick([["Display", 0], ["60", 60], ["30", 30]], int(Options.get_v("fps")), func(v): Options.set_v("fps", v))))
	col.add_child(check("Lower the 3D resolution when frames arrive late", "steady"))
	col.add_child(row("Camera distance", slider("camera", 0.8, 1.3), "" if OS.has_feature("mobile") else "Mouse wheel, + and -"))
	col.add_child(row("Screen shake", slider("shake", 0.0, 1.0)))
	var line := Look.hbox(20)
	line.add_child(check("Damage flash", "flash"))
	line.add_child(check("Full screen" if OS.has_feature("mobile") else "Full screen (F11)", "fullscreen"))
	col.add_child(line)
	return p[0]


static func _sound() -> Control:
	var p := page("Sound")
	var col: VBoxContainer = p[1]
	col.add_child(row("Master volume", slider("master", 0.0, 1.0)))
	col.add_child(row("Music", slider("music", 0.0, 1.0)))
	col.add_child(row("Effects", slider("effects", 0.0, 1.0)))
	col.add_child(check("Mute everything", "mute"))
	return p[0]


static func _controls() -> Control:
	var p := page("Controls")
	var col: VBoxContainer = p[1]
	col.add_child(row("Flying", pick([["Thrusters", "thrusters"], ["Easy", "easy"]], Options.get_v("flying"), func(v): Options.set_v("flying", v)), "Easy: point where to go"))
	col.add_child(row("Aim assist", pick([["Off", 0.0], ["Light", 0.5], ["Full", 1.0]], float(Options.get_v("assist")), func(v): Options.set_v("assist", v))))
	col.add_child(row("Turn bar", pick([["Stays put", "stay"], ["Springs back", "spring"]], Options.get_v("bar"), func(v): Options.set_v("bar", v)), "Touch, with Thrusters"))
	col.add_child(row("Touch stick", pick([["Follows thumb", "float"], ["Fixed", "fixed"]], Options.get_v("stick"), func(v): Options.set_v("stick", v)), "Touch, with Easy"))
	col.add_child(row("Touch button size", slider("touch_scale", 0.75, 1.35)))
	col.add_child(row("Touch button opacity", slider("touch_alpha", 0.25, 1.0)))
	var line := Look.hbox(20)
	line.add_child(check("Left-handed layout", "lefty"))
	line.add_child(check("Fire when lined up", "autofire"))
	line.add_child(check("Vibration", "rumble"))
	col.add_child(line)
	line.ready.connect(func(): Look.chain(line))
	return p[0]


static func _game() -> Control:
	var p := page("Game")
	var col: VBoxContainer = p[1]
	col.add_child(check("Show pilot names", "names"))
	col.add_child(check("Flight tips from Nib", "hints"))
	var b := Look.button("Show every tip again", func():
		Options.set_v("tips_seen", {})
		Options.set_v("hints", true), "help", Vector2(320, 68))
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(b)
	var t := Look.para("The game keeps its saves and settings on this device. It never goes online.", Look.SMALL, Look.DIM)
	col.add_child(t)
	return p[0]
