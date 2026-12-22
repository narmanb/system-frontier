class_name WorkshopBox
extends Node
## Design a ship: frame, fifty engineering points, five module slots and three paints.
## Designs live in the hangar and can fly in campaigns, test flights and the Recycle Bin.

const PAINTS := Sketch.PAINTS

var ships: Array = []
var at := 0
var win: Win
var fly := Callable()
var draw := Callable()
var _stand: ShipStand
var _bars: ShipStand.Ratings
var _load: Label
var _which: Label
var _name: LineEdit
var _tabs: TabContainer
var _pages := {}
var _points: Label
var _saved := true
var _save: Button


## `test` runs a practice flight with the design; `board` opens the drawing board with a drawing
## and hands back the new one; `close` shuts the window.
static func make(test: Callable, board: Callable, close: Callable, first := 0) -> Win:
	var b := WorkshopBox.new()
	b.ships = Vault.hangar()
	if b.ships.is_empty(): b.ships.append(_fresh(0))
	b.at = clampi(first, 0, b.ships.size() - 1)
	b.fly = test
	b.draw = board
	var w := Win.make("Workshop", "ship", true, 12)
	b.win = w
	w.on_close = func():
		b._store()
		close.call()
	w.add_child(b)
	var row := Look.hbox(14)
	w.body.add_child(row)
	var left := Look.vbox(7)
	row.add_child(left)
	var pick := Look.hbox(6)
	pick.add_child(Look.button("", b._turn.bind(-1), "left", Vector2(64, 54)))
	b._which = Look.label("", 21, Look.INK, true)
	b._which.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b._which.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b._which.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pick.add_child(b._which)
	pick.add_child(Look.button("", b._turn.bind(1), "right", Vector2(64, 54)))
	left.add_child(pick)
	b._stand = ShipStand.make(Vector2(350, 226))
	left.add_child(Look.field(b._stand, Look.INK, Vector4(4, 4, 4, 4)))
	b._bars = ShipStand.Ratings.new()
	left.add_child(b._bars)
	b._load = Look.label("", 18, Look.DIM)
	b._load.clip_text = true
	b._load.custom_minimum_size.x = 340
	left.add_child(b._load)
	var right := Look.vbox(8)
	row.add_child(right)
	b._tabs = TabContainer.new()
	b._tabs.custom_minimum_size = Vector2(770, 424)
	b._tabs.theme = Look.theme()
	right.add_child(b._tabs)
	for q in [["Frame", "ship", b._frame], ["Engineering", "gear", b._engineering], ["Modules", "chip", b._modules], ["Paint", "paint", b._paint]]:
		var p := OptionsBox.page(q[0])
		b._tabs.add_child(p[0])
		b._tabs.set_tab_icon(b._tabs.get_tab_count() - 1, Look.icon(q[1]))
		b._pages[q[0]] = [p[1], q[2]]
	b._tabs.tab_changed.connect(func(_i): Sound.ui("ui_move"))
	w.add_child(OptionsBox.TabKeys.new(b._tabs))
	var foot := Look.hbox(8)
	right.add_child(foot)
	foot.add_child(Look.button("New", b._new, "file", Vector2(130, 68)))
	foot.add_child(Look.button("Scrap", b._scrap, "trash_full", Vector2(140, 68)))
	foot.add_child(Look.gap(0, 0, true))
	foot.add_child(Look.button("Test flight", func():
		b._store()
		b.fly.call(b.ships[b.at], b.at), "play", Vector2(200, 68)))
	b._save = Look.button("Save", func():
		b._store()
		Sound.ui("ui_buy"), "save", Vector2(150, 68))
	foot.add_child(b._save)
	Look.chain(foot)
	b.refresh(true)
	return w


static func _fresh(n: int) -> Dictionary:
	var eng := Book.engineering()
	var s := Campaign.ship_spec("red_falcon")
	var preset: Dictionary = eng["presets"]["balanced"]
	var ids := Book.stat_ids()
	for i in ids.size(): s["stats"][ids[i]] = int(preset["stats"][i])
	s["base"] = "red_falcon"
	s["id"] = "design_%d_%d" % [Time.get_unix_time_from_system(), n]
	s["name"] = "Fold %d" % (n + 1)
	return Campaign.clean_ship(s)


func _store() -> void:
	if not Vault.save_hangar(ships):
		Sound.ui("ui_deny")
		return
	_saved = true
	_save.disabled = true


func _turn(d: int) -> void:
	at = posmod(at + d, ships.size())
	refresh(true)


func _new() -> void:
	if ships.size() >= Vault.HANGAR:
		Sound.ui("ui_deny")
		return
	ships.append(_fresh(ships.size()))
	at = ships.size() - 1
	_touch(true)


func _scrap() -> void:
	ships.remove_at(at)
	if ships.is_empty(): ships.append(_fresh(0))
	at = mini(at, ships.size() - 1)
	Sound.play("shred", 0.5)
	_touch(true)


func _touch(all := false) -> void:
	_saved = false
	_save.disabled = false
	refresh.call_deferred(all)


func refresh(all := false) -> void:
	var s: Dictionary = ships[at]
	var p := Blueprint.compute(s)
	_which.text = "Design %d of %d" % [at + 1, ships.size()]
	_bars.show_perf(p)
	_load.text = "Reactor load %d of %d%s" % [roundi(p["demand"]), roundi(p["capacity"]), "" if p["power_factor"] >= 0.999 else ". Modules run at %d%%" % roundi(p["power_factor"] * 100.0)]
	_load.add_theme_color_override("font_color", Look.RED if p["power_factor"] < 0.8 else Look.DIM)
	_stand.show_ship(s, s["livery"])
	for k in _pages:
		if all or _tabs.get_current_tab_control().name == k: _fill(k)


func _fill(k: String) -> void:
	var col: VBoxContainer = _pages[k][0]
	var focus := -1
	var f := col.get_viewport().gui_get_focus_owner() if col.is_inside_tree() else null
	if f and col.is_ancestor_of(f): focus = _buttons(col).find(f)
	for c in col.get_children():
		col.remove_child(c)
		c.queue_free()
	(_pages[k][1] as Callable).call(col)
	if focus >= 0:
		var list := _buttons(col)
		if not list.is_empty(): Win.take_focus(list[mini(focus, list.size() - 1)])


func _buttons(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is BaseButton and c.focus_mode == Control.FOCUS_ALL: out.append(c)
		else: out.append_array(_buttons(c))
	return out


# ------------------------------------------------------------------ pages

func _frame(col: VBoxContainer) -> void:
	var s: Dictionary = ships[at]
	var line := Look.hbox(10)
	var l := Look.label("Name")
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(l)
	_name = LineEdit.new()
	_name.text = s["name"]
	_name.max_length = 18
	_name.custom_minimum_size = Vector2(340, 58)
	_name.text_changed.connect(func(t: String):
		s["name"] = Campaign.clean_ship_name(t)
		_saved = false
		_save.disabled = false)
	_name.text_submitted.connect(func(_t): _name.release_focus())
	line.add_child(_name)
	col.add_child(line)
	var own: bool = s.get("drawn", false)
	var d := Look.offer("paint", "Change your drawing" if own else ("Back to your drawing" if s.has("drawing") else "Draw your own ship"), "Paint it on squared paper. The Workshop folds it into a real ship.", 0, _draw_own, Vector2(700, 76))
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if own: d.add_theme_stylebox_override("normal", Look.box(BevelBox.PRESSED, Color("#fff6d8")))
	col.add_child(d)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for id in Book.hulls()["order"]:
		var h := Book.hull(id)
		var b := Look.offer("", str(h["name"]), str(h["role"]), 0, func():
			var spec := Campaign.ship_spec(id)
			for k in ["kit", "radius"]: s[k] = spec[k]
			s["base"] = id
			s["drawn"] = false
			if not h.has("team"): s["livery"] = (spec["livery"] as Array).duplicate()
			_touch(true), Vector2(230, 68))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if s["base"] == id and not own: b.add_theme_stylebox_override("normal", Look.box(BevelBox.PRESSED, Color("#fff6d8")))
		grid.add_child(b)
	col.add_child(grid)
	col.add_child(OptionsBox.row("Side thrusters", OptionsBox.pick([["None", 0], ["One pair", 1], ["Two pairs", 2]], int(s["side"]), func(v):
		if int(s["side"]) != v:
			s["side"] = v
			_touch()), "More push, more mass, more fuel"))


func _draw_own() -> void:
	var s: Dictionary = ships[at]
	draw.call(str(s.get("drawing", "")), func(code: String):
		if code == "": return
		s["drawing"] = code
		s["drawn"] = true
		ships[at] = Campaign.clean_ship(s)
		_store()
		refresh(true))


func _engineering(col: VBoxContainer) -> void:
	var s: Dictionary = ships[at]
	var eng := Book.engineering()
	var used := 0
	for id in Book.stat_ids(): used += int(s["stats"][id])
	var left := int(eng["budget"]) - used
	var recipes := GridContainer.new()
	recipes.columns = 3
	recipes.add_theme_constant_override("h_separation", 6)
	recipes.add_theme_constant_override("v_separation", 6)
	for id in eng["presets"]:
		var pr: Dictionary = eng["presets"][id]
		var b := Look.button(str(pr["name"]), func():
			var ids := Book.stat_ids()
			for i in ids.size(): s["stats"][ids[i]] = int(pr["stats"][i])
			var slots: Array = eng["modules"].keys()
			for i in slots.size(): s["modules"][slots[i]] = pr["modules"][i]
			_touch(true), "", Vector2(225, 52))
		b.add_theme_font_size_override("font_size", 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		recipes.add_child(b)
	col.add_child(Look.group("Start from a recipe", recipes))
	col.add_child(Look.label("%d point%s left to spend" % [left, "" if left == 1 else "s"], 24, Look.GREEN if left > 0 else Look.DIM, true))
	for q in eng["stats"]:
		var id := str(q[0])
		var n := int(s["stats"][id])
		var h := Look.hbox(8)
		h.custom_minimum_size.y = 62
		var v := Look.vbox(-3)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(Look.label(str(q[1]), 23, Look.INK, true))
		var d := Look.label(str(q[2]), 18, Look.DIM)
		d.clip_text = true
		v.add_child(d)
		h.add_child(v)
		var less := Look.button("-", func():
			s["stats"][id] = n - 1
			_touch(), "", Vector2(62, 56))
		less.disabled = n <= 1
		h.add_child(less)
		h.add_child(ShipBox.Blocks.new(n, int(eng["cap"])))
		var more := Look.button("+", func():
			s["stats"][id] = n + 1
			_touch(), "", Vector2(62, 56))
		more.disabled = n >= int(eng["cap"]) or left <= 0
		h.add_child(more)
		col.add_child(h)


func _modules(col: VBoxContainer) -> void:
	var s: Dictionary = ships[at]
	var mods: Dictionary = Book.engineering()["modules"]
	var words := {"primary": "Main gun", "secondary": "Second bay", "defense": "Defence", "utility": "Utility", "scanner": "Scanner"}
	for slot in mods:
		var opts := []
		for id in mods[slot]: opts.append([mods[slot][id]["name"], id])
		var v := Look.vbox(2)
		var pick := OptionsBox.pick(opts, s["modules"][slot], func(x):
			if s["modules"][slot] != x:
				s["modules"][slot] = x
				_touch())
		for b in pick.get_children(): (b as Button).add_theme_font_size_override("font_size", 19)
		v.add_child(pick)
		var m: Dictionary = mods[slot][s["modules"][slot]]
		v.add_child(Look.label("%s  Mass %d, load %d." % [m["desc"], int(m["mass"]), int(m["power"])], 19, Look.DIM))
		col.add_child(Look.group(words[slot], v))


func _paint(col: VBoxContainer) -> void:
	var s: Dictionary = ships[at]
	if s.get("drawn", false):
		col.add_child(Look.para("Your drawing brings its own colours.", 22, Look.DIM))
		col.add_child(Look.button("Open the drawing board", _draw_own, "paint", Vector2(360, 68)))
		return
	if str(s["kit"]).begins_with("fleet:"):
		col.add_child(Look.para("Crew frames keep their crew colours. Pick one of the five open frames to paint it.", 22, Look.DIM))
		return
	for i in 3:
		var grid := GridContainer.new()
		grid.columns = 9
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		for c in PAINTS:
			var b := Button.new()
			b.custom_minimum_size = Vector2(70, 52)
			b.theme = Look.theme()
			var on: bool = Color(str(s["livery"][i])).is_equal_approx(Color(c))
			var face := Look.box(BevelBox.PRESSED if on else BevelBox.RAISED, Color(c))
			for q in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(q, face)
			if on: b.icon = Look.icon("check")
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.pressed.connect(func():
				Sound.ui("ui_click")
				s["livery"][i] = c
				_touch())
			grid.add_child(b)
		col.add_child(Look.group(["Main colour", "Trim", "Accent"][i], grid))
