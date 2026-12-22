class_name ShipBox
extends Node
## The campaign's Ship window: pick a hull, buy tuning, components, field gear and paint.

var camp := {}
var win: Win
var changed := Callable()
var _stand: ShipStand
var _bars: ShipStand.Ratings
var _name: Label
var _load: Label
var _tabs: TabContainer
var _pages := {}


static func make(c: Dictionary, on_change: Callable, close: Callable, first := 0) -> Win:
	var b := ShipBox.new()
	b.camp = c
	b.changed = on_change
	var w := Win.make("Ship Properties", "ship", true, 12)
	b.win = w
	w.on_close = close
	w.add_child(b)
	var row := Look.hbox(14)
	w.body.add_child(row)
	var left := Look.vbox(8)
	row.add_child(left)
	b._stand = ShipStand.make(Vector2(350, 262))
	left.add_child(Look.field(b._stand, Look.INK, Vector4(4, 4, 4, 4)))
	b._name = Look.label("", 26, Look.NAVY, true)
	left.add_child(b._name)
	b._bars = ShipStand.Ratings.new()
	left.add_child(b._bars)
	b._load = Look.label("", 18, Look.DIM)
	b._load.clip_text = true
	b._load.custom_minimum_size.x = 340
	left.add_child(b._load)
	b._tabs = TabContainer.new()
	b._tabs.custom_minimum_size = Vector2(770, 500)
	b._tabs.theme = Look.theme()
	b._tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b._tabs)
	for q in [["General", "ship", b._general], ["Tuning", "gear", b._tuning], ["Components", "chip", b._components], ["Armoury", "gun", b._armoury], ["Paint", "paint", b._paint]]:
		var p := OptionsBox.page(q[0])
		b._tabs.add_child(p[0])
		b._tabs.set_tab_icon(b._tabs.get_tab_count() - 1, Look.icon(q[1]))
		b._pages[q[0]] = [p[1], q[2]]
	b._tabs.current_tab = first
	b._tabs.tab_changed.connect(func(_i): Sound.ui("ui_move"))
	w.add_child(OptionsBox.TabKeys.new(b._tabs))
	b.refresh(true)
	return w


func refresh(all := false) -> void:
	var p := Campaign.perf(camp)
	_name.text = str(camp["ship"]["name"])
	_bars.show_perf(p)
	_load.text = "Reactor load %d of %d%s" % [roundi(p["demand"]), roundi(p["capacity"]), "" if p["power_factor"] >= 0.999 else ". Modules run at %d%%" % roundi(p["power_factor"] * 100.0)]
	_load.add_theme_color_override("font_color", Look.RED if p["power_factor"] < 0.8 else Look.DIM)
	_stand.show_ship(camp["ship"], Campaign.livery(camp))
	for k in _pages:
		if all or _tabs.get_current_tab_control().name == k:
			_fill(k)


func _fill(k: String) -> void:
	var col: VBoxContainer = _pages[k][0]
	var at := -1
	var owner_ := col.get_viewport().gui_get_focus_owner() if col.is_inside_tree() else null
	if owner_ and col.is_ancestor_of(owner_):            # remember which button had the focus
		at = _buttons(col).find(owner_)
	for c in col.get_children():
		col.remove_child(c)
		c.queue_free()
	(_pages[k][1] as Callable).call(col)
	if at >= 0:
		var list := _buttons(col)
		if not list.is_empty(): Win.take_focus(list[mini(at, list.size() - 1)])


func _buttons(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is BaseButton and c.focus_mode == Control.FOCUS_ALL: out.append(c)
		else: out.append_array(_buttons(c))
	return out


func _after(ok: bool) -> void:
	Sound.ui("ui_buy" if ok else "ui_deny")
	if ok:
		refresh.call_deferred(true)
		changed.call()


# ------------------------------------------------------------------ pages

func _general(col: VBoxContainer) -> void:
	col.add_child(Look.para(str(camp["ship"]["desc"]), 22))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var all := Campaign.hulls_for(camp["team"])
	for s in Vault.hangar(): all.append(s)
	for s in all:
		var on: bool = s["id"] == camp["ship"]["id"]
		var b := Look.offer("check" if on else "ship", str(s["name"]), str(s["role"]), 0, _change_ship.bind(s), Vector2(340, 74))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if on: b.add_theme_stylebox_override("normal", Look.box(BevelBox.PRESSED, Color("#e9e4d6")))
		grid.add_child(b)
	col.add_child(Look.group("Fly this ship (upgrades move with you)", grid))
	var diffs := []
	for d in Book.campaign()["difficulties"]: diffs.append([d["name"], d["id"]])
	col.add_child(OptionsBox.row("Difficulty", OptionsBox.pick(diffs, camp["difficulty"], func(v):
		camp["difficulty"] = v
		changed.call()), "Change it at any time"))


func _change_ship(s: Dictionary) -> void:
	if s["id"] == camp["ship"]["id"]: return
	camp["ship"] = s.duplicate(true)
	_after(true)


func _tuning(col: VBoxContainer) -> void:
	var top := int(Book.campaign()["upgrade_max"])
	for s in Book.engineering()["stats"]:
		var id := str(s[0])
		var n := int(camp["upgrades"][id])
		var h := Look.hbox(12)
		h.custom_minimum_size.y = 66
		var v := Look.vbox(-3)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(Look.label(str(s[1]), 24, Look.INK, true))
		var d := Look.label(str(s[2]), 18, Look.DIM)
		d.clip_text = true
		v.add_child(d)
		h.add_child(v)
		var g := Blocks.new(n, top)
		h.add_child(g)
		var cost := Campaign.upgrade_cost(id, n)
		if n >= top:
			var l := Look.label("Maxed", 24, Look.GREEN, true)
			l.custom_minimum_size.x = 150
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			h.add_child(l)
		else:
			h.add_child(_buy(cost, cost <= int(camp["wallet"]["credits"]), func(): _after(Campaign.buy_upgrade(camp, id))))
		col.add_child(h)


## A compact price button.
func _buy(cost: int, able: bool, act: Callable) -> Button:
	var b := Look.button(Look.money(cost), act, "star", Vector2(150, 60))
	b.disabled = not able
	b.add_theme_constant_override("icon_max_width", 32)
	return b


func _components(col: VBoxContainer) -> void:
	var eng := Book.engineering()
	var purse := int(camp["wallet"]["credits"])
	for id in eng["components"]:
		var d: Dictionary = eng["components"][id]
		var own: bool = camp["components"].get(id, false)
		col.add_child(_item("chip", str(d["name"]), str(d["desc"]), own, int(d["cost"]), int(d["cost"]) <= purse, func(): _after(Campaign.buy_component(camp, id))))
	for id in eng["rare"]:
		var d: Dictionary = eng["rare"][id]
		var own: bool = camp["rare"].get(id, false)
		var need := int(d["disks"]) - Campaign.disks(camp)
		var text := str(d["desc"]) if need <= 0 else "%s. Needs %d Master Disk%s" % [d["desc"], int(d["disks"]), "" if int(d["disks"]) == 1 else "s"]
		col.add_child(_item("disk", str(d["name"]), text, own, int(d["cost"]), need <= 0 and int(d["cost"]) <= purse, func(): _after(Campaign.buy_rare(camp, id))))


func _item(icon: String, name_: String, text: String, own: bool, cost: int, able: bool, act: Callable) -> Control:
	var h := Look.hbox(12)
	h.custom_minimum_size.y = 66
	var p := Look.pic(icon, 46)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(p)
	var v := Look.vbox(-3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(Look.label(name_, 24, Look.INK, true))
	var d := Look.label(text, 19, Look.DIM)
	d.clip_text = true
	v.add_child(d)
	h.add_child(v)
	if own:
		var l := Look.label("Fitted", 24, Look.GREEN, true)
		l.custom_minimum_size.x = 150
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
	else:
		h.add_child(_buy(cost, able, act))
	return h


func _armoury(col: VBoxContainer) -> void:
	var talk := Look.hbox(14)
	talk.add_child(Look.portrait("Tinker", 96))
	var p := Look.para("Back in port the tank and the hull are free. Everything below is not.", 22)
	p.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	talk.add_child(p)
	col.add_child(talk)
	for o in Campaign.refit(camp):
		if o["id"] == "warrant" and int(o["cost"]) <= 0: continue
		col.add_child(_item(str(o["icon"]), str(o["label"]), str(o["detail"]), false, int(o["cost"]), int(o["cost"]) <= int(camp["wallet"]["credits"]), func(): _after(Campaign.buy_refit(camp, str(o["id"])))))


func _paint(col: VBoxContainer) -> void:
	if str(camp["ship"]["kit"]).begins_with("fleet:"):
		col.add_child(Look.para("Crew ships fly in crew colours. Choose an open hull or a workshop design to paint it.", 22, Look.DIM))
	elif camp["ship"].get("drawn", false):
		col.add_child(Look.para("A drawn ship keeps the colours of its drawing. Change them in the Workshop.", 22, Look.DIM))
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var w: Dictionary = camp["wallet"]["salvage"]
	col.add_child(Look.label("Paint is mixed from salvage: %d alloy, %d circuits, %d data." % [int(w["alloy"]), int(w["circuits"]), int(w["data"])], 20, Look.DIM))
	col.add_child(grid)
	var all: Dictionary = Book.campaign()["liveries"]
	for id in all:
		var own: bool = id == "stock" or camp["liveries"].get(id, false)
		var on: bool = str(camp["ship"].get("livery_id", "stock")) == id
		var cols: Array = all[id]["colors"] if all[id].has("colors") else camp["ship"].get("livery", ["#dc3b2c", "#fbf0d8", "#eaa93a"])
		var b := Look.button("", func(): _after(Campaign.buy_livery(camp, id)), "", Vector2(350, 84))
		b.disabled = not own and not Campaign.can_paint(camp, id)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if on: b.add_theme_stylebox_override("normal", Look.box(BevelBox.PRESSED, Color("#e9e4d6")))
		var row := Look.hbox(12)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sw := Swatch.new(cols)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sw)
		var v := Look.vbox(-2)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(Look.label(str(all[id]["name"]), 22, Look.INK, true))
		if on: v.add_child(Look.label("In use", 18, Look.GREEN, true))
		elif own: v.add_child(Look.label("Yours", 18, Look.DIM))
		else:
			var cost := Look.hbox(8)
			cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for k in all[id]["cost"]: cost.add_child(Look.count(k, str(int(all[id]["cost"][k])), 18, 24))
			v.add_child(cost)
		row.add_child(v)
		if b.disabled: row.modulate = Color(1, 1, 1, 0.5)
		b.add_child(row)
		grid.add_child(b)


## Upgrade level as a row of chunky blocks.
class Blocks extends Control:
	var n := 0
	var top := 5
	var tint := Look.PICK

	func _init(n_: int, top_: int) -> void:
		n = n_
		top = top_
		custom_minimum_size = Vector2(top * 21.0 + 10.0, 30)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		BevelBox.make(BevelBox.WELL, Look.FIELD).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
		var w := (size.x - 10.0) / top
		for i in n:
			draw_rect(Rect2(6 + i * w, 6, w - 3, size.y - 12), tint)
			draw_rect(Rect2(6 + i * w, 6, w - 3, (size.y - 12) * 0.32), Color(1, 1, 1, 0.24))


## Three strips of coloured card.
class Swatch extends Control:
	var cols: Array

	func _init(c: Array) -> void:
		cols = c
		custom_minimum_size = Vector2(66, 54)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		BevelBox.make(BevelBox.WELL, Look.INK).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
		var r := Rect2(Vector2(4, 4), size - Vector2(8, 8))
		draw_rect(r, Color(str(cols[0])))
		draw_colored_polygon(PackedVector2Array([r.position + Vector2(r.size.x * 0.52, 0), Vector2(r.end.x, r.position.y), r.end, r.position + Vector2(r.size.x * 0.30, r.size.y)]), Color(str(cols[1])))
		draw_colored_polygon(PackedVector2Array([r.position + Vector2(r.size.x * 0.84, 0), Vector2(r.end.x, r.position.y), r.end, r.position + Vector2(r.size.x * 0.66, r.size.y)]), Color(str(cols[2])))
