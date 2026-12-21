class_name Win
extends PanelContainer
## A desktop window: title bar with icon and boxes, a body to fill, an optional status bar.
## Drag it by the title bar with a finger or the mouse.

signal closed

var title := ""
var body: VBoxContainer
var status: Label
var active := true: set = set_active
var can_drag := true
var on_close := Callable()
var _bar: PanelContainer
var _bar_box: BevelBox
var _name: Label
var _grab := Vector2.INF
var _boxes: HBoxContainer
var _opened := 0.0


static func make(title_: String, icon_name := "", closable := true, pad := 14, small := false) -> Win:
	var w := Win.new()
	w.title = title_
	w.theme = Look.theme()
	var frame := Look.box(BevelBox.WINDOW, Look.FACE, Vector4(6, 6, 6, 6))
	frame.shadow = 1.0
	w.add_theme_stylebox_override("panel", frame)
	var col := Look.vbox(0)
	w.add_child(col)
	w._bar = PanelContainer.new()
	w._bar_box = Look.box(BevelBox.TITLE, Look.NAVY, Vector4(8, 3, 4, 3))
	w._bar_box.face2 = Look.SKY
	w._bar.add_theme_stylebox_override("panel", w._bar_box)
	w._bar.mouse_filter = Control.MOUSE_FILTER_STOP
	w._bar.gui_input.connect(w._drag)
	col.add_child(w._bar)
	var row := Look.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w._bar.add_child(row)
	var bar_h := 34.0 if small else 46.0
	if icon_name != "":
		row.add_child(Look.pic(icon_name, bar_h - 8.0))
	w._name = Look.label(title_, Look.SMALL if small else Look.TITLE, Color("#fffdf4"), true)
	w._name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w._name.clip_text = true
	w._name.custom_minimum_size.y = bar_h - 6.0
	w._name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(w._name)
	w._boxes = Look.hbox(3)
	row.add_child(w._boxes)
	if closable:
		w._boxes.add_child(_box_button("cross", bar_h - 6.0, w.close))
	var wrap := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		wrap.add_theme_constant_override("margin_" + side, pad)
	wrap.add_theme_constant_override("margin_top", pad)
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(wrap)
	w.body = Look.vbox(10)
	w.body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.add_child(w.body)
	return w


static func _box_button(icon_name: String, side: float, act: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(side + 8.0, side)
	b.focus_mode = Control.FOCUS_NONE
	var pad := Vector4(6, 5, 6, 5)
	b.add_theme_stylebox_override("normal", Look.box(BevelBox.RAISED, Look.FACE, pad))
	b.add_theme_stylebox_override("hover", Look.box(BevelBox.RAISED, Look.FACE.lightened(0.1), pad))
	b.add_theme_stylebox_override("pressed", Look.box(BevelBox.PRESSED, Look.FACE, pad))
	b.icon = Look.icon(icon_name)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(func():
		Sound.ui("ui_close")
		act.call())
	return b


## Adds a sunken status bar with one or more cells along the bottom.
func add_status(texts: Array) -> Array:
	var col := get_child(0) as VBoxContainer
	var row := Look.hbox(3)
	col.add_child(row)
	var out := []
	for i in texts.size():
		var l := Look.label(texts[i], Look.SMALL)
		l.clip_text = true
		l.custom_minimum_size.y = 26
		var f := Look.field(l, Look.FACE, Vector4(10, 3, 10, 4))
		(f.get_theme_stylebox("panel") as BevelBox).w = 1.0
		if i == 0:
			f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			f.size_flags_stretch_ratio = 2.0
		else:
			f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(f)
		out.append(l)
	status = out[0]
	return out


## A quiet line in the title bar for gamepads and keyboards, such as how to turn pages.
func whisper(pad: String, keys: String) -> void:
	var l := Look.label("", 18, Color(1, 1, 1, 0.72))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boxes.add_sibling(l)
	_boxes.get_parent().move_child(l, _boxes.get_index())
	var tell := func(kind: String) -> void: l.text = {Controls.PAD: pad, Controls.KEYS: keys}.get(kind, "")
	tell.call(Controls.device)
	Controls.device_changed.connect(tell)
	tree_exited.connect(func(): if Controls.device_changed.is_connected(tell): Controls.device_changed.disconnect(tell))


func retitle(text: String) -> void:
	title = text
	_name.text = text


func set_active(on: bool) -> void:
	active = on
	if _bar_box:
		_bar_box.face = Look.NAVY if on else Look.NAVY_OFF
		_bar_box.face2 = Look.SKY if on else Look.SKY_OFF
		_bar.queue_redraw()


func close() -> void:
	closed.emit()
	if on_close.is_valid():
		on_close.call()
	else:
		queue_free()


func _drag(e: InputEvent) -> void:
	if not can_drag:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_grab = get_global_mouse_position() - global_position if e.pressed else Vector2.INF
		if e.pressed:
			move_to_front()
	elif e is InputEventMouseMotion and _grab != Vector2.INF:
		var room := get_viewport_rect().size
		var p := get_global_mouse_position() - _grab
		global_position = Vector2(clampf(p.x, -size.x * 0.6, room.x - size.x * 0.4), clampf(p.y, 0.0, room.y - 60.0))


## Centres the window and lets it unfold from a line, like a card being opened.
func pop(at := Vector2.INF, foot := 0.0) -> void:
	_fit(at, foot)
	_settle.call_deferred(at, foot)
	scale = Vector2(0.86, 0.06)
	var t := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(self, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sound.ui("ui_open")


func _fit(at: Vector2, foot: float) -> void:
	var room := get_viewport_rect().size - Vector2(0, foot)
	reset_size()
	position = ((room - size) * 0.5).round().max(Vector2(0, 4)) if at == Vector2.INF else at
	pivot_offset = size * 0.5


## Wrapped text only knows its height once it has a width, so the window is measured again.
func _settle(at: Vector2, foot: float) -> void:
	for i in 2:
		await get_tree().process_frame
		if not is_inside_tree(): return
		_fit(at, foot)


## Focuses a control a moment from now, unless it has gone by then.
static func take_focus(c: Control) -> void:
	Win._take.call_deferred(c)


static func _take(c: Variant) -> void:
	if is_instance_valid(c) and (c as Control).is_visible_in_tree():
		(c as Control).grab_focus()


## Puts the keyboard or pad focus on `n` or the first usable control inside it. A window can
## name a better one in its meta "first".
static func focus_first(n: Node) -> bool:
	if n.has_meta("first") and is_instance_valid(n.get_meta("first")) and (n.get_meta("first") as Control).is_visible_in_tree():
		take_focus(n.get_meta("first"))
		return true
	if n is Control and (n as Control).focus_mode == Control.FOCUS_ALL and (n as Control).is_visible_in_tree() and not (n is BaseButton and (n as BaseButton).disabled):
		take_focus(n)
		return true
	for c in n.get_children():
		if focus_first(c): return true
	return false
