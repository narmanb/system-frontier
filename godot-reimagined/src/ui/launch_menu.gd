class_name LaunchMenu
extends PanelContainer
## The big menu that drops out of the taskbar: a printed spine on the left, fat rows on the
## right. Used in flight (as pause) and on the desktop.

## items: [[text, icon, Callable, enabled, detail]] or [] for a rule.
static func make(items: Array, spine := "System Frontier", row_h := 66.0, width := 400.0) -> LaunchMenu:
	var m := LaunchMenu.new()
	m.theme = Look.theme()
	var f := Look.box(BevelBox.WINDOW, Look.FACE, Vector4(6, 6, 6, 6))
	f.shadow = 1.0
	m.add_theme_stylebox_override("panel", f)
	var row := Look.hbox(5)
	m.add_child(row)
	var side := Spine.new()
	side.text = spine
	side.custom_minimum_size.x = 58
	row.add_child(side)
	var col := Look.vbox(0)
	col.custom_minimum_size.x = width
	row.add_child(col)
	for it in items:
		if it.is_empty():
			var line := HSeparator.new()
			line.add_theme_constant_override("separation", 10)
			col.add_child(line)
			continue
		col.add_child(line_button(it[0], it[1], it[2], row_h, it[3] if it.size() > 3 else true, it[4] if it.size() > 4 else ""))
	return m


## One row: plain until pointed at, then a solid bar of navy.
static func line_button(text: String, icon: String, act: Callable, h := 66.0, able := true, detail := "") -> Button:
	var b := Button.new()
	b.disabled = not able
	b.custom_minimum_size.y = h
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var flat := StyleBoxEmpty.new()
	flat.set_content_margin_all(6)
	b.add_theme_stylebox_override("normal", flat)
	b.add_theme_stylebox_override("disabled", flat)
	var pick := Look.box(BevelBox.TITLE, Look.PICK, Vector4(6, 6, 6, 6))
	pick.face2 = Look.PICK.lightened(0.12)
	for s in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(s, pick)
	var foc := Look.box(BevelBox.TITLE, Look.PICK, Vector4(6, 6, 6, 6))
	foc.face2 = Look.PICK.lightened(0.12)
	b.add_theme_stylebox_override("focus", foc)
	var row := Look.hbox(14)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := Look.pic(icon, h - 18.0)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(p)
	var a := Look.label(text, 26)
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(a)
	var d: Label = null
	if detail != "":
		d = Look.label(detail, 20, Look.DIM)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(d)
		row.add_child(Look.gap(2))
	if not able: row.modulate = Color(1, 1, 1, 0.42)
	b.add_child(row)
	var paint := func(on: bool):
		a.add_theme_color_override("font_color", Color.WHITE if on else Look.INK)
		if d: d.add_theme_color_override("font_color", Color("#cfe0ff") if on else Look.DIM)
	b.mouse_entered.connect(func(): if not b.disabled: paint.call(true))
	b.mouse_exited.connect(func(): if not b.has_focus(): paint.call(false))
	b.focus_entered.connect(func():
		paint.call(true)
		Sound.play("ui_move", 0.35))
	b.focus_exited.connect(func(): paint.call(false))
	b.button_down.connect(func(): paint.call(true))
	b.pressed.connect(func():
		Sound.ui("ui_click")
		if act.is_valid(): act.call())
	return b


## The spine: a vertical gradient with the name running up it.
class Spine extends Control:
	var text := ""

	func _draw() -> void:
		var a := Look.NAVY.darkened(0.1)
		var b := Look.SKY
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([b, b, a, a]))
		draw_texture_rect(load("res://art/ui/grain.png"), Rect2(Vector2.ZERO, size), true)
		Look._fonts()
		draw_set_transform(Vector2(size.x - 14, size.y - 12), -PI * 0.5)
		draw_string(Look.display, Vector2(2, 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(0, 0, 0.1, 0.45))
		draw_string(Look.display, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color("#fff8e6"))
		draw_set_transform(Vector2.ZERO, 0.0)
