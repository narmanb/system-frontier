class_name Look
extends RefCounted
## The interface kit: palette, typefaces, icon atlas and one Theme for every window.

const FACE := Color("#cbc6ba")
const FIELD := Color("#fbf7ec")
const INK := Color("#1e1d26")
const DIM := Color("#6f6a61")
const NAVY := Color("#18256a")
const SKY := Color("#3b86cf")
const NAVY_OFF := Color("#77726a")
const SKY_OFF := Color("#aaa598")
const PICK := Color("#1f3d94")
const TEAL := Color("#1f7f82")
const TIP := Color("#fff6cf")
const LIGHT_CARD := Color("#fff8ea")
const RED := Color("#d6402f")
const GREEN := Color("#2f9a55")
const GOLD := Color("#e8a01c")

const BODY := 24
const SMALL := 20
const TITLE := 24

static var _theme: Theme
static var _icons := {}
static var _atlas: Texture2D
static var _map := {}
static var regular: FontFile
static var bold: FontFile
static var display: FontFile


static func _fonts() -> void:
	if regular == null:
		regular = load("res://art/fonts/desk.ttf")
		bold = load("res://art/fonts/desk_bold.ttf")
		display = load("res://art/fonts/scissor.ttf")


static func icon(name: String) -> AtlasTexture:
	if _atlas == null:
		_atlas = load("res://art/ui/icons.png")
		var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/ui/icons.json"))
		for i in j["names"].size():
			_map[j["names"][i]] = Rect2((i % int(j["cols"])) * j["cell"], (i / int(j["cols"])) * j["cell"], j["cell"], j["cell"])
	if not _icons.has(name):
		var t := AtlasTexture.new()
		t.atlas = _atlas
		t.region = _map.get(name, _map["info"])
		_icons[name] = t
	return _icons[name]


static var _faces: Texture2D
static var _face_map := {}

## Comms portrait of a crew ("Menders", "Tinker", "Blot"...).
static func face(who: String) -> AtlasTexture:
	if _faces == null:
		_faces = load("res://art/ui/faces.png")
		var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/ui/faces.json"))
		for i in j["names"].size():
			var t := AtlasTexture.new()
			t.atlas = _faces
			t.region = Rect2((i % int(j["cols"])) * j["cell"], (i / int(j["cols"])) * j["cell"], j["cell"], j["cell"])
			_face_map[j["names"][i]] = t
	return _face_map.get(who, _face_map["Nib"])


static func portrait(who: String, size := 96.0) -> PanelContainer:
	var r := TextureRect.new()
	r.texture = face(who)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.custom_minimum_size = Vector2(size, size)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := field(r, INK, Vector4(4, 4, 4, 4))
	f.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	f.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return f


## Part of the canvas clear of camera holes and rounded corners. `test_inset` fakes one.
static var test_inset := Vector4.ZERO

static func safe_rect(vp: Viewport) -> Rect2:
	var full := vp.get_visible_rect()
	var pad := test_inset
	if OS.has_feature("mobile"):
		var win := Vector2(DisplayServer.window_get_size())
		var area := Rect2(DisplayServer.get_display_safe_area())
		if win.x > 0.0 and area.size.x > 0.0:
			var k := full.size / win
			pad = Vector4(area.position.x * k.x, area.position.y * k.y, (win.x - area.end.x) * k.x, (win.y - area.end.y) * k.y)
			pad = Vector4(clampf(pad.x, 0, 140), clampf(pad.y, 0, 60), clampf(pad.z, 0, 140), clampf(pad.w, 0, 60))
	return Rect2(full.position + Vector2(pad.x, pad.y), full.size - Vector2(pad.x + pad.z, pad.y + pad.w))


static func box(kind: int, face := FACE, pad := Vector4(10, 8, 10, 8)) -> BevelBox:
	return BevelBox.make(kind, face, pad)


static func theme() -> Theme:
	if _theme:
		return _theme
	_fonts()
	var t := Theme.new()
	t.default_font = regular
	t.default_font_size = BODY
	t.set_color("font_color", "Label", INK)
	t.set_constant("line_spacing", "Label", 2)
	# buttons
	var pad := Vector4(16, 10, 16, 10)
	var down := Vector4(18, 12, 14, 8)
	for c in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", c, box(BevelBox.RAISED, FACE, pad))
		t.set_stylebox("hover", c, box(BevelBox.RAISED, FACE.lightened(0.10), pad))
		t.set_stylebox("pressed", c, box(BevelBox.PRESSED, FACE, down))
		t.set_stylebox("hover_pressed", c, box(BevelBox.PRESSED, FACE, down))
		t.set_stylebox("disabled", c, box(BevelBox.RAISED, FACE, pad))
		t.set_stylebox("focus", c, box(BevelBox.FOCUS))
		for q in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(q, c, INK)
		t.set_color("font_disabled_color", c, Color("#968f84"))
		t.set_color("icon_disabled_color", c, Color(1, 1, 1, 0.4))
		t.set_font("font", c, bold)
		t.set_font_size("font_size", c, BODY)
		t.set_constant("h_separation", c, 10)
		t.set_constant("icon_max_width", c, 40)
	# check boxes and radio buttons draw their own marks
	for c in ["CheckBox"]:
		for q in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			t.set_stylebox(q, c, _empty(Vector4(6, 8, 8, 8)))
		t.set_stylebox("focus", c, box(BevelBox.FOCUS))
		for q in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(q, c, INK)
		t.set_color("font_disabled_color", c, Color("#968f84"))
		t.set_font_size("font_size", c, BODY)
		t.set_constant("h_separation", c, 12)
		t.set_icon("checked", c, _mark(true, false))
		t.set_icon("unchecked", c, _mark(false, false))
		t.set_icon("radio_checked", c, _mark(true, true))
		t.set_icon("radio_unchecked", c, _mark(false, true))
	# panels and fields
	t.set_stylebox("panel", "Panel", box(BevelBox.WINDOW))
	t.set_stylebox("panel", "PanelContainer", box(BevelBox.WINDOW))
	t.set_stylebox("normal", "LineEdit", box(BevelBox.SUNKEN, FIELD, Vector4(12, 10, 12, 10)))
	t.set_stylebox("focus", "LineEdit", box(BevelBox.FOCUS))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_font_size("font_size", "LineEdit", BODY)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ScrollContainer", box(BevelBox.FOCUS))
	# scroll bars
	for c in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", c, box(BevelBox.FLAT, Color("#ddd9ce"), Vector4(13, 13, 13, 13)))
		t.set_stylebox("scroll_focus", c, box(BevelBox.FLAT, Color("#ddd9ce"), Vector4(13, 13, 13, 13)))
		t.set_stylebox("grabber", c, box(BevelBox.RAISED))
		t.set_stylebox("grabber_highlight", c, box(BevelBox.RAISED, FACE.lightened(0.1)))
		t.set_stylebox("grabber_pressed", c, box(BevelBox.RAISED, FACE.darkened(0.05)))
	# sliders
	var groove := box(BevelBox.SUNKEN, Color("#8f8a80"), Vector4(4, 5, 4, 5))
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", box(BevelBox.FLAT, PICK, Vector4(4, 5, 4, 5)))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(BevelBox.FLAT, PICK, Vector4(4, 5, 4, 5)))
	t.set_stylebox("focus", "HSlider", box(BevelBox.FOCUS))
	for q in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(q, "HSlider", _knob())
	# tabs
	t.set_stylebox("panel", "TabContainer", box(BevelBox.RAISED, FACE, Vector4(18, 18, 18, 16)))
	t.set_stylebox("tab_selected", "TabContainer", box(BevelBox.TAB, FACE, Vector4(14, 10, 14, 10)))
	t.set_stylebox("tab_unselected", "TabContainer", box(BevelBox.TAB_OFF, FACE, Vector4(12, 12, 12, 8)))
	t.set_stylebox("tab_hovered", "TabContainer", box(BevelBox.TAB_OFF, FACE.lightened(0.08), Vector4(12, 12, 12, 8)))
	t.set_stylebox("tab_disabled", "TabContainer", box(BevelBox.TAB_OFF, FACE.darkened(0.05), Vector4(12, 12, 12, 8)))
	t.set_stylebox("tab_focus", "TabContainer", box(BevelBox.FOCUS))
	t.set_color("font_selected_color", "TabContainer", INK)
	t.set_color("font_unselected_color", "TabContainer", INK)
	t.set_color("font_hovered_color", "TabContainer", INK)
	t.set_font_size("font_size", "TabContainer", 22)
	t.set_constant("side_margin", "TabContainer", 6)
	t.set_constant("icon_max_width", "TabContainer", 28)
	t.set_constant("icon_separation", "TabContainer", 6)
	t.set_stylebox("separator", "HSeparator", box(BevelBox.LINE))
	t.set_constant("separation", "HSeparator", 12)
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("separation", "HBoxContainer", 10)
	_theme = t
	return t


static func _empty(pad: Vector4) -> StyleBoxEmpty:
	var e := StyleBoxEmpty.new()
	e.content_margin_left = pad.x
	e.content_margin_top = pad.y
	e.content_margin_right = pad.z
	e.content_margin_bottom = pad.w
	return e


## Check and radio marks, rasterised once.
static func _mark(on: bool, round_: bool) -> ImageTexture:
	const N := 34
	var img := Image.create(N * 2, N * 2, false, Image.FORMAT_RGBA8)
	for y in N * 2:
		for x in N * 2:
			var p := Vector2(x + 0.5, y + 0.5) * 0.5
			var c := Color(0, 0, 0, 0)
			if round_:
				var d := p.distance_to(Vector2(17, 17))
				var tl := (p.x + p.y) < 34.0
				if d < 15.5: c = BevelBox.SHADE if tl else BevelBox.LIGHT
				if d < 13.5: c = BevelBox.DARK if tl else BevelBox.SOFT
				if d < 11.5: c = FIELD
				if on and d < 5.8: c = INK
			else:
				var e := minf(minf(p.x, p.y), minf(34 - p.x, 34 - p.y))
				var tl := (p.x + p.y) < 34.0
				if e > 2.0: c = BevelBox.SHADE if tl else BevelBox.LIGHT
				if e > 4.0: c = BevelBox.DARK if tl else BevelBox.SOFT
				if e > 6.0: c = FIELD
				if on:
					var a := Geometry2D.get_closest_point_to_segment(p, Vector2(10.5, 17), Vector2(15, 22))
					var b := Geometry2D.get_closest_point_to_segment(p, Vector2(15, 22), Vector2(24, 11))
					if minf(absf(p.y - a.y) + absf(p.x - a.x), absf(p.y - b.y) + absf(p.x - b.x)) < 3.6: c = INK
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(Vector2i(N, N))
	return t


static func _knob() -> ImageTexture:
	const W := 26
	const H := 46
	var img := Image.create(W * 2, H * 2, false, Image.FORMAT_RGBA8)
	for y in H * 2:
		for x in W * 2:
			var p := Vector2(x + 0.5, y + 0.5) * 0.5
			var low := H - 12.0 + absf(p.x - W * 0.5) * -0.9 + 12.0       # pointed foot
			if p.y > low: continue
			var c := FACE.lightened(0.06)
			var right := W - p.x
			var foot := low - p.y
			if p.x < 2.0 or p.y < 2.0: c = BevelBox.LIGHT
			elif right < 2.0 or foot < 2.0: c = BevelBox.DARK
			elif p.x < 4.0 or p.y < 4.0: c = BevelBox.SOFT
			elif right < 4.0 or foot < 4.0: c = BevelBox.SHADE
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(Vector2i(W, H))
	return t


# ------------------------------------------------------------------ small builders

static func label(text: String, size := BODY, color := INK, strong := false) -> Label:
	_fonts()
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if strong:
		l.add_theme_font_override("font", bold)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func para(text: String, size := BODY, color := INK) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func pic(name: String, size := 48.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon(name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func button(text: String, act: Callable, icon_name := "", min_size := Vector2(150, 68)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.theme = theme()
	if icon_name != "":
		b.icon = icon(icon_name)
		b.expand_icon = false
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.pressed.connect(func():
		Sound.ui("ui_click")
		if act.is_valid(): act.call())
	b.focus_entered.connect(func(): Sound.play("ui_move", 0.35))
	return b


## A wide button with an icon, a bold line, a smaller line and an optional price.
static func offer(icon_name: String, title: String, detail: String, cost: int, act: Callable, min_size := Vector2(420, 84), able := true) -> Button:
	var b := button("", act, "", min_size)
	b.disabled = not able
	var row := hbox(12)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon_name != "":
		var p := pic(icon_name, 52)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(p)
	var col := vbox(-2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var a := label(title, BODY, INK, true)
	a.clip_text = true
	col.add_child(a)
	if detail != "":
		var d := label(detail, SMALL, DIM)
		d.clip_text = true
		col.add_child(d)
	row.add_child(col)
	if cost > 0:
		row.add_child(price(cost))
	if not able:
		row.modulate = Color(1, 1, 1, 0.45)
	b.add_child(row)
	return b


static func price(cost: int, size := BODY) -> HBoxContainer:
	var h := hbox(4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := pic("star", size + 8.0)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(p)
	var l := label(money(cost), size, INK, true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h


static func hbox(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func field(child: Control, face := FIELD, pad := Vector4(10, 8, 10, 8)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(BevelBox.SUNKEN, face, pad))
	p.add_child(child)
	return p


## Left and right walk along this row, whatever lies above it.
static func chain(row: Control) -> void:
	var last: Control = null
	for c: Control in row.get_children():
		if c.focus_mode != Control.FOCUS_ALL: continue
		if last:
			last.focus_neighbor_right = last.get_path_to(c)
			c.focus_neighbor_left = c.get_path_to(last)
		last = c


static func gap(w := 0.0, h := 0.0, grow := false) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if grow:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## A labelled frame around some content.
static func group(title: String, child: Control) -> MarginContainer:
	var m := MarginContainer.new()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(BevelBox.GROUP, FACE, Vector4(16, 32, 16, 14)))
	p.add_child(child)
	m.add_child(p)
	var head := MarginContainer.new()
	head.add_theme_constant_override("margin_left", 14)
	head.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", box(BevelBox.FLAT, FACE, Vector4(6, 0, 6, 0)))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(label(title, SMALL, INK, true))
	head.add_child(tag)
	m.add_child(head)
	return m


static func money(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + s + out


# ------------------------------------------------------------------ taskbar pieces

## A raised taskbar button. Never takes focus: pads reach the same things through menus.
static func tool(text: String, icon_name: String, act: Callable, size := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = icon(icon_name)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_constant_override("icon_max_width", 34)
	b.add_theme_constant_override("h_separation", 6)
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, box(BevelBox.PRESSED if s == "pressed" else BevelBox.RAISED, FACE if s != "hover" else FACE.lightened(0.1), Vector4(9, 4, 11, 4)))
	b.pressed.connect(func():
		Sound.ui("ui_click")
		act.call())
	return b


## A bare icon for the tray.
static func tray_button(icon_name: String, act: Callable, side := 42.0) -> Button:
	var b := Button.new()
	b.icon = icon(icon_name)
	b.expand_icon = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(side, side)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for s in ["normal", "hover", "pressed", "focus"]:
		var e := StyleBoxEmpty.new()
		e.set_content_margin_all(4)
		b.add_theme_stylebox_override(s, e)
	b.pressed.connect(func():
		Sound.ui("ui_click")
		act.call())
	return b


## Icon plus number, as in "[star] 1,250".
static func count(icon_name: String, value: String, size := 22, side := 30.0) -> HBoxContainer:
	var h := hbox(3)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := pic(icon_name, side)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(p)
	var l := label(value, size, INK, true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h


## Draws one line of text whose vertical middle sits at `at.y`. Returns its width.
static func write(ci: CanvasItem, text: String, at: Vector2, size: int, color: Color, strong := false, align := 0, shadow := Color(0, 0, 0, 0), width := -1.0) -> float:
	_fonts()
	var f := bold if strong else regular
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if width > 0.0 and w > width:
		while text.length() > 1 and f.get_string_size(text + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width: text = text.left(-1)
		text += "..."
		w = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := Vector2(at.x - w * [0.0, 0.5, 1.0][align], at.y + (f.get_ascent(size) - f.get_descent(size)) * 0.5).round()
	if shadow.a > 0.0:
		ci.draw_string(f, p + Vector2(2, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, shadow)
	ci.draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return w
