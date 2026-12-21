class_name WizardBox
extends Node
## The New Campaign Wizard: pilot and crew, ship, star system, difficulty.

const NAMES := ["Ada", "Juno", "Rook", "Pixel", "Marlow", "Vega", "Tansy", "Orbit", "Quill", "Echo", "Bram", "Ziggy", "Wren", "Cosmo", "Indigo", "Fable"]
const STEPS := ["Pilot", "Ship", "Drive", "Ready"]

var o := {"pilot": "", "team": "Menders", "ship": {}, "drive": "SYSTEM", "difficulty": "standard", "names": []}
var win: Win
var done := Callable()
var _step := 0
var _page: MarginContainer
var _back: Button
var _next: Button
var _marks: Label
var _side: Art
var _stand: ShipStand


static func make(finish: Callable, close: Callable) -> Win:
	var b := WizardBox.new()
	b.done = finish
	b.o["pilot"] = NAMES[randi() % NAMES.size()]
	b.o["difficulty"] = str(Options.get_v("difficulty"))
	b.o["ship"] = Campaign.hulls_for(b.o["team"])[1]
	var w := Win.make("New Campaign Wizard", "network", true, 12)
	b.win = w
	w.on_close = close
	w.add_child(b)
	var row := Look.hbox(14)
	w.body.add_child(row)
	b._side = Art.new()
	b._side.custom_minimum_size = Vector2(196, 0)
	row.add_child(b._side)
	b._page = MarginContainer.new()
	b._page.custom_minimum_size = Vector2(900, 462)
	row.add_child(b._page)
	w.body.add_child(HSeparator.new())
	var foot := Look.hbox(10)
	w.body.add_child(foot)
	b._marks = Look.label("", 20, Look.DIM)
	b._marks.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(b._marks)
	foot.add_child(Look.gap(0, 0, true))
	b._back = Look.button("Back", func(): b._go(b._step - 1), "left", Vector2(170, 68))
	foot.add_child(b._back)
	b._next = Look.button("Next", func(): b._go(b._step + 1), "right", Vector2(210, 68))
	foot.add_child(b._next)
	w.set_meta("first", b._next)
	b._show()
	return w


func _go(n: int) -> void:
	if n < 0: return
	if n >= STEPS.size():
		done.call(o)
		return
	_step = n
	Sound.ui("ui_move")
	_show()
	if Controls.device != Controls.TOUCH: Win.take_focus(_next)


func _show() -> void:
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	_stand = null
	_marks.text = "Step %d of %d: %s" % [_step + 1, STEPS.size(), STEPS[_step]]
	_back.disabled = _step == 0
	_next.text = "Finish" if _step == STEPS.size() - 1 else "Next"
	_next.icon = Look.icon("check" if _step == STEPS.size() - 1 else "right")
	_side.team = o["team"]
	_side.step = _step
	_side.queue_redraw()
	[_crew, _ship, _drive, _ready_page][_step].call()


func _head(title: String, text: String) -> VBoxContainer:
	var v := Look.vbox(10)
	v.add_child(Look.label(title, 30, Look.NAVY, true))
	if text != "": v.add_child(Look.para(text, 22))
	_page.add_child(v)
	return v


# ------------------------------------------------------------------ steps

func _crew() -> void:
	var v := _head("Who is flying?", "")
	var line := Look.hbox(10)
	v.add_child(line)
	var l := Look.label("Name")
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(l)
	var e := LineEdit.new()
	e.text = o["pilot"]
	e.max_length = 14
	e.custom_minimum_size = Vector2(330, 60)
	e.select_all_on_focus = true
	e.text_changed.connect(func(t: String): o["pilot"] = t)
	e.text_submitted.connect(func(_t): e.release_focus())
	line.add_child(e)
	line.add_child(Look.button("Shuffle", func():
		e.text = NAMES[randi() % NAMES.size()]
		o["pilot"] = e.text, "dart", Vector2(170, 60)))
	v.add_child(Look.label("Choose a crew. They lend you a ship, and their friends and enemies become yours.", 21, Look.DIM))
	var row := Look.hbox(8)
	v.add_child(row)
	var about := Look.vbox(4)
	for t in Book.factions():
		if not Book.factions()[t].get("playable", true): continue
		var b := Look.button("", func():
			var was: Dictionary = o["ship"]
			o["team"] = t
			if Book.hull(was["id"]).has("team"): o["ship"] = Campaign.hulls_for(t)[0]
			_show()
			_focus_team.call_deferred(t), "", Vector2(121, 158))
		b.set_meta("team", t)
		if t == o["team"]:
			b.add_theme_stylebox_override("normal", Look.box(BevelBox.PRESSED, Color("#fff6d8")))
			b.add_theme_stylebox_override("hover", Look.box(BevelBox.PRESSED, Color("#fff6d8")))
		var col := Look.vbox(2)
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var face := Look.portrait(t, 98)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(face)
		var n := Look.label(t, 18, Look.INK, true)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.clip_text = true
		col.add_child(n)
		b.add_child(col)
		row.add_child(b)
	var f: Dictionary = Book.factions()[o["team"]]
	about.add_child(Look.label(str(o["team"]), 24, Look.INK, true))
	about.add_child(Look.para(str(f["desc"]), 21))
	var likes := []
	var hates := []
	for t in f["bias"]:
		if float(f["bias"][t]) > 0.0: likes.append(t)
		else: hates.append(t)
	about.add_child(Look.label("%s%s" % ["Friendly with %s. " % ", ".join(likes) if not likes.is_empty() else "", "On bad terms with %s." % ", ".join(hates) if not hates.is_empty() else ""], 20, Look.DIM))
	v.add_child(Look.field(about, Look.FIELD, Vector4(14, 8, 14, 8)))


func _focus_team(t: String) -> void:
	if Controls.device == Controls.TOUCH: return
	for b in _page.find_children("*", "Button", true, false):
		if b.get_meta("team", "") == t: (b as Button).grab_focus()


func _ship() -> void:
	var v := _head("Pick a ship", "")
	var row := Look.hbox(14)
	v.add_child(row)
	var list := Look.vbox(6)
	list.custom_minimum_size.x = 292
	row.add_child(list)
	var ships := Campaign.hulls_for(o["team"])
	for s in Vault.hangar():
		if ships.size() < 7: ships.append(s)
	var right := Look.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stand = ShipStand.make(Vector2(320, 300))
	var name_ := Look.label("", 26, Look.NAVY, true)
	var text := Look.para("", 20)
	text.custom_minimum_size = Vector2(500, 56)
	var bars := ShipStand.Ratings.new(140.0)
	var gear := Look.vbox(1)
	var g := ButtonGroup.new()
	var tell := func(s: Dictionary):
		o["ship"] = s
		_stand.show_ship(s, s.get("livery", ["#dc3b2c", "#fbf0d8", "#eaa93a"]))
		name_.text = "%s, %s" % [s["name"], str(s["role"]).to_lower()]
		text.text = str(s["desc"])
		bars.show_perf(Blueprint.compute(s))
		for c in gear.get_children(): c.queue_free()
		for slot in s["modules"]:
			var h := Look.hbox(6)
			h.add_child(Look.pic({"primary": "gun", "secondary": "dart", "defense": "shield", "utility": "wrench", "scanner": "compass"}[slot], 24))
			h.add_child(Look.label(str(Book.engineering()["modules"][slot][s["modules"][slot]]["name"]), 19, Look.DIM))
			gear.add_child(h)
	for s in ships:
		var b := Look.button(str(s["name"]), Callable(), "", Vector2(292, 54))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_group = g
		b.add_theme_stylebox_override("pressed", Look.box(BevelBox.PRESSED, Color("#fff6d8"), Vector4(18, 12, 14, 8)))
		b.add_theme_stylebox_override("hover_pressed", Look.box(BevelBox.PRESSED, Color("#fff6d8"), Vector4(18, 12, 14, 8)))
		b.button_pressed = s["id"] == o["ship"]["id"]
		b.toggled.connect(func(on: bool): if on: tell.call(s))
		list.add_child(b)
	row.add_child(right)
	var top := Look.hbox(14)
	top.add_child(Look.field(_stand, Look.INK, Vector4(4, 4, 4, 4)))
	var col := Look.vbox(8)
	col.add_child(bars)
	col.add_child(gear)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(col)
	right.add_child(top)
	right.add_child(name_)
	right.add_child(text)
	tell.call(o["ship"])


func _drive() -> void:
	var v := _head("Which star system?", "")
	var row := Look.hbox(8)
	v.add_child(row)
	var drives: Dictionary = Book.campaign()["drives"]
	for id in drives:
		var d: Dictionary = drives[id]
		var b := Look.button("", func():
			o["drive"] = id
			_show()
			_focus_drive.call_deferred(id), "", Vector2(217, 232))
		b.set_meta("drive", id)
		if id == o["drive"]:
			b.add_theme_stylebox_override("normal", Look.box(BevelBox.PRESSED, Color("#fff6d8")))
			b.add_theme_stylebox_override("hover", Look.box(BevelBox.PRESSED, Color("#fff6d8")))
		var col := Look.vbox(4)
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sky := Vista.new()
		sky.id = id
		sky.custom_minimum_size = Vector2(190, 92)
		col.add_child(sky)
		col.add_child(Look.label("%s %s" % [d["letter"], d["star"]], 23, Look.INK, true))
		var t := Look.para(str(d["blurb"]), 18, Look.DIM)
		t.add_theme_constant_override("line_spacing", -3)
		col.add_child(t)
		b.add_child(col)
		row.add_child(b)
	if o["drive"] == "CUSTOM":
		v.add_child(Look.label("Name its eleven sectors, one per line or with commas. Folder names from your own computer work well.", 20, Look.DIM))
		var e := TextEdit.new()
		e.theme = Look.theme()
		e.add_theme_stylebox_override("normal", Look.box(BevelBox.SUNKEN, Look.FIELD, Vector4(12, 8, 12, 8)))
		e.add_theme_stylebox_override("focus", Look.box(BevelBox.FOCUS))
		e.add_theme_color_override("font_color", Look.INK)
		e.add_theme_color_override("font_placeholder_color", Color("#9a9488"))
		e.add_theme_color_override("caret_color", Look.INK)
		e.add_theme_font_size_override("font_size", 22)
		e.placeholder_text = ", ".join((drives["CUSTOM"]["names"] as Array).slice(0, 11))
		e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		e.custom_minimum_size = Vector2(880, 116)
		e.text = ", ".join(o["names"])
		e.text_changed.connect(func(): o["names"] = parse_names(e.text))
		v.add_child(e)
	else:
		var t := PackedStringArray()
		for n in drives[o["drive"]]["names"]: t.append(str(n))
		v.add_child(Look.label("Twelve sectors", 20, Look.INK, true))
		v.add_child(Look.field(Look.para(", ".join(t), 20, Look.DIM), Look.FIELD, Vector4(14, 8, 14, 8)))


static func parse_names(text: String) -> Array:
	var out := []
	for part in text.replace("\r", "\n").replace(",", "\n").replace(";", "\n").replace("\t", "\n").split("\n", false):
		var p := part.strip_edges().trim_suffix("\\").trim_suffix("/")
		p = p.get_slice("\\", p.get_slice_count("\\") - 1)
		p = p.get_slice("/", p.get_slice_count("/") - 1)
		if p != "" and out.size() < 11: out.append(p)
	return out


func _focus_drive(id: String) -> void:
	if Controls.device == Controls.TOUCH: return
	for b in _page.find_children("*", "Button", true, false):
		if b.get_meta("drive", "") == id: (b as Button).grab_focus()


func _ready_page() -> void:
	var v := _head("Ready to unfold", "")
	var diff := Look.vbox(8)
	var tell := {"relaxed": "Fewer hostiles, softer hits, and nobody runs off with your files.", "standard": "The way it was meant to be flown.", "veteran": "More of everything that wants you folded flat."}
	var pick := []
	for d in Book.campaign()["difficulties"]: pick.append([d["name"], d["id"]])
	var about := Look.label(tell[o["difficulty"]], 21, Look.DIM)
	diff.add_child(OptionsBox.pick(pick, o["difficulty"], func(x):
		o["difficulty"] = x
		Options.set_v("difficulty", x)
		about.text = tell[x]))
	diff.add_child(about)
	v.add_child(Look.group("Difficulty (change it later in the Ship window)", diff))
	var row := Look.hbox(16)
	row.add_child(Look.portrait(str(o["team"]), 148))
	var col := Look.vbox(4)
	var info: Dictionary = Book.campaign()["drives"][o["drive"]]
	for q in [["person", "%s of the %s" % [Campaign.clean_pilot(o["pilot"]), o["team"]]], ["ship", "%s" % o["ship"]["name"]], ["drive", "%s %s, twelve sectors" % [info["letter"], info["star"]]], ["blot", "One Blot, hiding in the Inkwell"]]:
		var h := Look.hbox(10)
		h.add_child(Look.pic(q[0], 34))
		var l := Look.label(q[1], 23)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		col.add_child(h)
	row.add_child(col)
	v.add_child(Look.field(row, Look.FIELD, Vector4(14, 12, 14, 12)))


## The illustrated strip beside every page.
class Art extends Control:
	var team := "Menders"
	var step := 0

	func _draw() -> void:
		BevelBox.make(BevelBox.WELL, Look.NAVY).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
		var r := Rect2(Vector2(4, 4), size - Vector2(8, 8))
		draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([Color("#12245e"), Color("#12245e"), Color("#3b86cf"), Color("#3b86cf")]))
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		for i in 26:
			var p := r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y * 0.72)
			var s := rng.randf_range(2.0, 6.0)
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.24, -s * 0.24), p + Vector2(s, 0), p + Vector2(s * 0.24, s * 0.24), p + Vector2(0, s), p + Vector2(-s * 0.24, s * 0.24), p + Vector2(-s, 0), p + Vector2(-s * 0.24, -s * 0.24)]), Color("#ffe9b8"))
		# three sheets of cut card for the ground
		for k in 3:
			var pts := PackedVector2Array([Vector2(r.position.x, r.end.y)])
			for i in 9:
				var x := r.position.x + r.size.x * i / 8.0
				pts.append(Vector2(x, r.end.y - 150.0 + k * 46.0 - sin(i * 1.1 + k * 2.0) * 16.0))
			pts.append(r.end)
			var sh := pts.duplicate()
			for i in sh.size(): sh[i] = Vector2(sh[i].x, minf(sh[i].y + (-7.0 if i > 0 and i < sh.size() - 1 else 0.0), r.end.y))
			draw_colored_polygon(sh, Color(0, 0, 0.1, 0.28))
			draw_colored_polygon(pts, [Color("#f0a03c"), Color("#e2653c"), Color("#a83a52")][k])
		var big := ["person", "ship", "planet", "burst"][step] as String
		var y := r.position.y + r.size.y * 0.34 - 66.0
		if step == 0:
			draw_rect(Rect2(r.get_center().x - 70, y - 4, 140, 140), Look.LIGHT_CARD)
			draw_texture_rect(Look.face(team), Rect2(r.get_center().x - 66, y, 132, 132), false)
		else:
			draw_texture_rect(Look.icon(big), Rect2(r.get_center().x - 66, y, 132, 132), false)


## A small painted window onto a star system, drawn from its own palette.
class Vista extends Control:
	var id := "SYSTEM"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		BevelBox.make(BevelBox.WELL, Look.INK).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
		var r := Rect2(Vector2(4, 4), size - Vector2(8, 8))
		var bio: Dictionary = SectorStage.biomes()[Book.campaign()["drives"][id]["sky"]]
		var lv: Array = bio["levels"]
		draw_rect(r, Color(str(lv[7])))
		var rng := RandomNumberGenerator.new()
		rng.seed = id.hash()
		var c := r.position + r.size * Vector2(0.62, 0.46)
		for k in 6:                                      # stacked cut-outs down to the bright core
			var pts := PackedVector2Array()
			var rad := lerpf(1.15, 0.16, k / 5.0)
			var ph := rng.randf() * TAU
			for i in 30:
				var a := TAU * i / 30.0
				var q := rad * (1.0 + 0.22 * sin(a * 3.0 + ph) + 0.12 * sin(a * 5.0 - ph))
				var p := c + Vector2(cos(a) * q * r.size.x * 0.52, sin(a) * q * r.size.y * 0.62)
				pts.append(p.clamp(r.position, r.end))
			draw_colored_polygon(pts, Color(str(lv[6 - k])))
		for i in 14:
			var p := r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)
			draw_rect(Rect2(p, Vector2(2, 2)), Color("#fff1c9"))
