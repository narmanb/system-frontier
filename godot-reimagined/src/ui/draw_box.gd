class_name DrawBox
extends Node
## The drawing board: paint a ship from above on squared paper and watch it being folded.
## Closing the window keeps the drawing; Undo is there for everything else.

const TOOLS := [["Draw", "paint"], ["Erase", "cross"], ["Fill", "blot"]]
const SIZES := [1, 2, 3, 5]
const EXTRAS := [[Sketch.GLASS, "Glass"], [Sketch.LAMP, "Light"], [Sketch.ENGINE, "Engine"], [Sketch.GUN, "Gun"]]

var sketch: Sketch
var board: Board
var _done := Callable()
var _stand: ShipStand
var _tell: Label
var _undo: Button
var _redo: Button
var _past: Array = []
var _future: Array = []
var _shape := 0
var _swatches := {}


## `done(code)` gets the drawing when the window closes, or "" when too little is left of it.
static func make(code: String, done: Callable, room: Vector2) -> Win:
	var b := DrawBox.new()
	b.sketch = Sketch.from_code(code) if code != "" else Sketch.shape("Dart")
	b._done = done
	var wide := room.x >= 1180.0
	var w := Win.make("Drawing Board", "paint", true, 10)
	w.on_close = func(): b._done.call(b.sketch.code() if b.sketch.usable() else "")
	w.add_child(b)
	var row := Look.hbox(10)
	w.body.add_child(row)

	var tools := Look.vbox(6)
	row.add_child(tools)
	var side := Vector2(176, 52) if wide else Vector2(150, 52)
	var group := ButtonGroup.new()
	for i in TOOLS.size():
		tools.add_child(b._toggle(str(TOOLS[i][0]), str(TOOLS[i][1]), side, group, i == 0, func(): b.board.tool = i))
	var brush := Look.button("Brush 1", Callable(), "", side)
	brush.pressed.connect(func():
		b.board.brush = SIZES[(SIZES.find(b.board.brush) + 1) % SIZES.size()]
		brush.text = "Brush %d" % b.board.brush)
	tools.add_child(brush)
	tools.add_child(b._toggle("Mirror", "ships", side, null, true, Callable(), func(on: bool): b.board.mirror = on))
	b._undo = Look.button("Undo", b._step.bind(true), "left", side)
	tools.add_child(b._undo)
	b._redo = Look.button("Redo", b._step.bind(false), "right", side)
	tools.add_child(b._redo)
	tools.add_child(Look.button("Shapes", b._next_shape, "ship", side))
	tools.add_child(Look.gap(0, 0, true))
	tools.add_child(Look.button("Done", w.close, "check", Vector2(side.x, 62)))

	b.board = Board.new()
	b.board.sketch = b.sketch
	b.board.cell = 21.0 if wide else 18.0
	b.board.custom_minimum_size = Vector2.ONE * b.board.cell * Sketch.SIDE
	b.board.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.board.began.connect(b._remember)
	b.board.changed.connect(b._drawn)
	b.board.refused.connect(func(): b._say("Fill needs a closed outline, with hull under it."))
	b.board.mode.connect(func(on: bool): b._say("A or Enter paints, B or Esc puts the pen down." if on else ""))
	row.add_child(Look.field(b.board, Color("#24407a"), Vector4(4, 4, 4, 4)))

	var right := Look.vbox(7)
	row.add_child(right)
	var broad := 330.0 if wide else 284.0
	b._stand = ShipStand.make(Vector2(broad - 8.0, 212 if wide else 150))
	b._stand.lens = 19.0
	right.add_child(Look.field(b._stand, Look.INK, Vector4(4, 4, 4, 4)))
	var sheets := OptionsBox.pick([["Hull", Sketch.HULL], ["Top sheet", Sketch.TOP]], Sketch.HULL, func(v):
		b.board.sheet = v
		b._say("Glued onto the hull. It only sticks where there is hull." if v == Sketch.TOP else ""))
	for c in sheets.get_children(): (c as Button).custom_minimum_size = Vector2(broad * 0.5 - 2.0, 54)
	right.add_child(sheets)
	var paints := GridContainer.new()
	paints.columns = 6
	paints.add_theme_constant_override("h_separation", 4)
	paints.add_theme_constant_override("v_separation", 4)
	var pens := ButtonGroup.new()
	for i in Sketch.PAINTS.size(): paints.add_child(b._swatch(i + 1, Vector2((broad - 20.0) / 6.0, 44), pens))
	right.add_child(paints)
	var extras := GridContainer.new()
	extras.columns = 2
	extras.add_theme_constant_override("h_separation", 4)
	extras.add_theme_constant_override("v_separation", 4)
	for q in EXTRAS: extras.add_child(b._swatch(q[0], Vector2(broad * 0.5 - 2.0, 46), pens, q[1]))
	right.add_child(extras)
	b._tell = Look.para("", 18, Look.DIM)
	b._tell.custom_minimum_size = Vector2(broad, 46)
	right.add_child(b._tell)
	b.board.ink = Sketch.PAINTS.size() + 1
	b._use(1)
	b._drawn()
	b._say("")
	return w


func _toggle(text: String, icon: String, size: Vector2, group: ButtonGroup, on: bool, act: Callable, flip := Callable()) -> Button:
	var t := Look.button(text, act, icon, size)
	t.toggle_mode = true
	t.button_group = group
	t.button_pressed = on
	var down := Look.box(BevelBox.PRESSED, Color("#fff6d8"))
	t.add_theme_stylebox_override("pressed", down)
	t.add_theme_stylebox_override("hover_pressed", down)
	if flip.is_valid(): t.toggled.connect(flip)
	return t


func _swatch(v: int, size: Vector2, group: ButtonGroup, text := "") -> Button:
	var s := Button.new()
	s.theme = Look.theme()
	s.custom_minimum_size = size
	s.toggle_mode = true
	s.button_group = group
	s.text = text
	var c := Sketch.color(v)
	var pad := Vector4(4, 2, 4, 2)
	for q in ["normal", "hover"]: s.add_theme_stylebox_override(q, Look.box(BevelBox.RAISED, c, pad))
	for q in ["pressed", "hover_pressed"]: s.add_theme_stylebox_override(q, Look.box(BevelBox.PRESSED, c, pad))
	var ink := Look.INK if c.get_luminance() > 0.35 else Color("#fffdf4")
	for q in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: s.add_theme_color_override(q, ink)
	s.add_theme_font_size_override("font_size", 20)
	s.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if text == "" else HORIZONTAL_ALIGNMENT_LEFT
	s.pressed.connect(func():
		Sound.ui("ui_click")
		_use(v))
	_swatches[v] = s
	return s


func _use(v: int) -> void:
	board.ink = v
	for k in _swatches:
		_swatches[k].set_pressed_no_signal(k == v)
		_swatches[k].icon = Look.icon("check") if k == v else null
	_say({Sketch.ENGINE: "Paint a block at the back: it becomes an engine.", Sketch.GUN: "Paint a block at the front: it becomes a gun.", Sketch.LAMP: "Glows in the dark."}.get(v, ""))


func _say(text: String) -> void:
	if text == "":
		text = "Nose up. The Workshop still decides speed, armour and guns." if sketch.usable() else "Draw at least %d squares of hull." % Sketch.LEAST
	_tell.text = text


# ------------------------------------------------------------------ history

func _copy() -> Array:
	return [sketch.sheets[0].duplicate(), sketch.sheets[1].duplicate()]


func _remember() -> void:
	_past.append(_copy())
	if _past.size() > 80: _past.pop_front()
	_future.clear()


func _step(back: bool) -> void:
	var from := _past if back else _future
	if from.is_empty(): return
	(_future if back else _past).append(_copy())
	_put(from.pop_back())


func _put(sheets: Array) -> void:
	for i in 2: sketch.sheets[i] = sheets[i]
	_drawn()


func _next_shape() -> void:
	_remember()
	var s := Sketch.shape(Sketch.SHAPES[_shape])
	_put([s.sheets[0], s.sheets[1]])
	_say("%s, %d of %d. Undo brings your drawing back." % [Sketch.SHAPES[_shape], _shape + 1, Sketch.SHAPES.size()])
	_shape = (_shape + 1) % Sketch.SHAPES.size()


func _drawn() -> void:
	board.queue_redraw()
	_undo.disabled = _past.is_empty()
	_redo.disabled = _future.is_empty()
	if sketch.usable():
		_stand.show_ship({"kit": "hull:" + ModelBank.DRAWN + sketch.code()}, sketch.livery())
	_say("")


## The sheet of squared paper. A finger, the mouse or a gamepad cursor paints on it.
class Board extends Control:
	signal began                       ## right before a stroke changes something
	signal changed                     ## a stroke has ended
	signal refused
	signal mode(on: bool)              ## the gamepad took or left the pen

	var sketch: Sketch
	var cell := 21.0
	var tool := 0
	var brush := 1
	var mirror := true
	var ink := 1
	var sheet := 0: set = _turn_sheet
	var spot := Vector2i(12, 12)       ## last square under the finger or the cursor
	var pen := false                   ## a gamepad or the keyboard holds the pen
	var _down := false
	var _hover := false
	var _kept: Array = []

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		mouse_exited.connect(func():
			_hover = false
			queue_redraw())
		focus_exited.connect(_leave)

	func _turn_sheet(v: int) -> void:
		sheet = v
		queue_redraw()

	func _leave() -> void:
		if _down: _lift()
		if pen:
			pen = false
			mode.emit(false)
		queue_redraw()

	func _square(p: Vector2) -> Vector2i:
		return Vector2i((p / cell).floor())

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				pen = false
				spot = _square(e.position)
				_press()
			elif _down: _lift()
			accept_event()
		elif e is InputEventMouseMotion:
			_hover = true
			var to := _square(e.position)
			if to != spot:
				if _down: _line(spot, to)
				spot = to
				queue_redraw()
		elif e.is_action_pressed("ui_accept"):
			if not pen:
				pen = true
				Sound.ui("ui_click")
				mode.emit(true)
			else: _press()
			queue_redraw()
			accept_event()
		elif pen:
			if e.is_action_released("ui_accept") and _down:
				_lift()
				accept_event()
			elif e.is_action_pressed("ui_cancel"):
				_leave()
				accept_event()
			else:
				for q in [["ui_left", Vector2i.LEFT], ["ui_right", Vector2i.RIGHT], ["ui_up", Vector2i.UP], ["ui_down", Vector2i.DOWN]]:
					if e.is_action_pressed(q[0], true):
						var to: Vector2i = (spot + q[1]).clamp(Vector2i.ZERO, Vector2i.ONE * (Sketch.SIDE - 1))
						if _down: _line(spot, to)
						spot = to
						queue_redraw()
						accept_event()

	## The state before the stroke is only handed out if the stroke changes something.
	func _press() -> void:
		if tool == 2:
			_fill()
			return
		_down = true
		_kept = [sketch.sheets[0].duplicate(), sketch.sheets[1].duplicate()]
		_dab(spot)
		queue_redraw()

	func _lift() -> void:
		_down = false
		_settle()

	func _settle() -> void:
		var now := [sketch.sheets[0].duplicate(), sketch.sheets[1].duplicate()]
		if now == _kept:
			queue_redraw()
			return
		for i in 2: sketch.sheets[i] = _kept[i]
		began.emit()
		for i in 2: sketch.sheets[i] = now[i]
		Sound.ui("ui_move")
		changed.emit()

	func _fill() -> void:
		_kept = [sketch.sheets[0].duplicate(), sketch.sheets[1].duplicate()]
		var ok := sketch.pour(sheet, spot.x, spot.y, ink)
		if ok and mirror: sketch.pour(sheet, Sketch.SIDE - 1 - spot.x, spot.y, ink)
		if ok: _settle()
		elif sketch.at(sheet, spot.x, spot.y) != ink:
			Sound.ui("ui_deny")
			refused.emit()

	func _line(a: Vector2i, b: Vector2i) -> void:
		var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
		for i in range(1, n + 1): _dab(Vector2i((Vector2(a).lerp(b, i / float(n))).round()))

	func _dab(c: Vector2i) -> void:
		var v := 0 if tool == 1 else ink
		var from := -((brush - 1) / 2)
		for dy in brush:
			for dx in brush:
				if brush == 5 and (dx in [0, 4]) and (dy in [0, 4]): continue      # round corners
				var q := c + Vector2i(from + dx, from + dy)
				sketch.put(sheet, q.x, q.y, v)
				if mirror: sketch.put(sheet, Sketch.SIDE - 1 - q.x, q.y, v)

	func _draw() -> void:
		var all := Vector2.ONE * cell * Sketch.SIDE
		draw_rect(Rect2(Vector2.ZERO, all), Color("#24407a"))
		for i in Sketch.SIDE + 1:
			var c := Color(0.75, 0.87, 1.0, 0.30 if (i - 12) % 5 in [0, 1] and i % 5 == 2 else 0.13)
			draw_line(Vector2(i * cell, 0), Vector2(i * cell, all.y), c, 1.0)
			draw_line(Vector2(0, i * cell), Vector2(all.x, i * cell), c, 1.0)
		if mirror: draw_dashed_line(Vector2(all.x * 0.5, 0), Vector2(all.x * 0.5, all.y), Color(1, 0.95, 0.75, 0.55), 2.0, 8.0)
		_squares(Vector2.ZERO, cell, Rect2i(0, 0, Sketch.SIDE, Sketch.SIDE))
		if pen or _hover or _down:
			var n := 1 if tool == 2 else brush
			var from := spot - Vector2i.ONE * ((n - 1) / 2)
			var mark := Color("#fffdf4") if tool != 1 else Color("#ff8f7a")
			draw_rect(Rect2(Vector2(from) * cell, Vector2.ONE * n * cell), mark, false, 2.0)
			if mirror: draw_rect(Rect2(Vector2(Sketch.SIDE - from.x - n, from.y) * cell, Vector2.ONE * n * cell), Color(mark, 0.5), false, 2.0)
		if has_focus() and not pen and Controls.device != Controls.TOUCH: draw_rect(Rect2(Vector2.ZERO, all).grow(-2), Color("#ffd76a"), false, 3.0)
		if _down and Controls.device == Controls.TOUCH: _glass_over()

	func _squares(at: Vector2, size_: float, part: Rect2i) -> void:
		for y in range(part.position.y, part.end.y):
			for x in range(part.position.x, part.end.x):
				var r := Rect2(at + Vector2(x - part.position.x, y - part.position.y) * size_, Vector2.ONE * size_)
				var h := sketch.at(Sketch.HULL, x, y)
				var t := sketch.at(Sketch.TOP, x, y)
				if h > 0: _square_of(r, h, 1.0 if sheet == Sketch.HULL else 0.42)
				if t > 0:
					if sheet == Sketch.TOP: _square_of(r, t, 1.0)
					else: draw_rect(r.grow(-size_ * 0.28), Sketch.color(t))      # a peek at the other sheet

	func _square_of(r: Rect2, v: int, a: float) -> void:
		draw_rect(r.grow(-0.5), Color(Sketch.color(v), a))
		match v:
			Sketch.ENGINE: draw_circle(r.get_center(), r.size.x * 0.26, Color(0.75, 0.18, 0.08, a))
			Sketch.GUN: draw_rect(Rect2(r.position + Vector2(r.size.x * 0.40, 1), Vector2(r.size.x * 0.2, r.size.y - 2)), Color(1, 0.84, 0.4, a))
			Sketch.GLASS: draw_line(r.position + r.size * Vector2(0.2, 0.7), r.position + r.size * Vector2(0.7, 0.2), Color(1, 1, 1, 0.8 * a), 2.0)
			Sketch.LAMP: draw_circle(r.get_center(), r.size.x * 0.2, Color(1, 1, 1, a))

	## A finger hides what it paints, so the squares under it show up large in the far corner.
	func _glass_over() -> void:
		var big := cell * 1.7
		var n := 7
		var wide := big * n
		var left := spot.x * 2 > Sketch.SIDE
		var at := Vector2(6.0 if left else cell * Sketch.SIDE - wide - 6.0, 6.0)
		if spot.y < 13: at.y = cell * Sketch.SIDE - wide - 6.0
		draw_rect(Rect2(at, Vector2.ONE * wide).grow(4), Look.INK)
		draw_rect(Rect2(at, Vector2.ONE * wide), Color("#2f5296"))
		_squares(at, big, Rect2i(spot - Vector2i.ONE * 3, Vector2i.ONE * n))
		draw_rect(Rect2(at + Vector2.ONE * big * 3, Vector2.ONE * big), Color("#fffdf4"), false, 3.0)
