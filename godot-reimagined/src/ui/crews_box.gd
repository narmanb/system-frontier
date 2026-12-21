class_name CrewsBox
extends Node
## Who likes you. A neighbourhood of eight crews, each with its opinion and a gift button.

var camp := {}
var changed := Callable()
var _grid: GridContainer


static func make(c: Dictionary, on_change: Callable, close: Callable) -> Win:
	var b := CrewsBox.new()
	b.camp = c
	b.changed = on_change
	var w := Win.make("Crew Neighbourhood", "network", true, 12)
	w.on_close = close
	w.add_child(b)
	b._grid = GridContainer.new()
	b._grid.columns = 2
	b._grid.add_theme_constant_override("h_separation", 10)
	b._grid.add_theme_constant_override("v_separation", 6)
	w.body.add_child(b._grid)
	b._fill()
	w.add_status(["Friends (25 and up) help you and hand over files. Hostile crews (-25 and down) ambush you."])
	return w


func _fill() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	for t in Book.factions():
		_grid.add_child(_card(t))


func _card(t: String) -> Control:
	var f: Dictionary = Book.factions()[t]
	var mine: bool = t == camp["team"]
	var v := float(camp["wallet"]["relations"].get(t, 0.0))
	var row := Look.hbox(10)
	row.add_child(Look.portrait(t, 96))
	var col := Look.vbox(2)
	col.custom_minimum_size.x = 336
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var head := Look.hbox(10)
	head.add_child(Look.label(t, 23, Look.NAVY, true))
	head.add_child(Look.gap(0, 0, true))
	var word := "Your crew" if mine else ("The law" if t == "Registry" and v > -25.0 else Campaign.standing(v))
	head.add_child(Look.label(word, 19, Look.GREEN if v >= 25.0 else (Look.RED if v <= -25.0 else Look.DIM), true))
	col.add_child(head)
	var d := Look.para(str(f["desc"]), 17, Look.DIM)
	d.custom_minimum_size = Vector2(336, 40)
	d.add_theme_constant_override("line_spacing", -3)
	col.add_child(d)
	var bar := RelationBar.new()
	bar.value = v
	bar.custom_minimum_size = Vector2(220, 28)
	col.add_child(bar)
	if mine:
		row.add_child(Look.gap(112, 0))
	else:
		var cost := Campaign.gift_cost(camp, t)
		var b := Look.button("", func():
			if Campaign.send_gift(camp, t):
				Sound.ui("ui_buy")
				_fill.call_deferred()
				changed.call()
			else: Sound.ui("ui_deny"), "", Vector2(112, 100))
		b.disabled = cost > int(camp["wallet"]["credits"]) or v >= 100.0
		var pile := Look.vbox(0)
		pile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pile.alignment = BoxContainer.ALIGNMENT_CENTER
		pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Look.label("Gift", 22, Look.INK, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pile.add_child(l)
		var p := Look.price(cost, 20)
		p.alignment = BoxContainer.ALIGNMENT_CENTER
		pile.add_child(p)
		if b.disabled: pile.modulate = Color(1, 1, 1, 0.45)
		b.add_child(pile)
		row.add_child(b)
	return Look.field(row, Color("#d9d4c8"), Vector4(8, 7, 8, 7))


## Opinion from -100 to 100: red blocks to the left of the middle, green to the right.
class RelationBar extends Control:
	var value := 0.0
	var was := NAN

	func _draw() -> void:
		BevelBox.make(BevelBox.WELL, Look.FIELD).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
		var r := Rect2(Vector2(6, 6), size - Vector2(12, 12))
		var mid := r.get_center().x
		var half := r.size.x * 0.5
		var n := 10
		var w := half / n
		for i in n:
			var lit := clampf(absf(value) / 10.0 - i, 0.0, 1.0)
			if lit > 0.02:
				var x := mid + i * w + 1.0 if value > 0.0 else mid - (i + lit) * w + 1.0
				var c := Look.GREEN if value > 0.0 else Look.RED
				draw_rect(Rect2(x, r.position.y, w * lit - 2.0, r.size.y), c)
				draw_rect(Rect2(x, r.position.y, w * lit - 2.0, r.size.y * 0.32), Color(1, 1, 1, 0.24))
		if not is_nan(was):
			var x := mid + was / 100.0 * half
			draw_rect(Rect2(x - 2, r.position.y - 3, 4, r.size.y + 6), Look.GOLD)
		draw_rect(Rect2(mid - 1, r.position.y - 2, 2, r.size.y + 4), Look.INK)
