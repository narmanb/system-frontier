class_name MapDesk
extends Control
## The star map's furniture: an Explorer window listing the drive's twelve sectors, a
## Properties window for the chosen one, and captions under the planets themselves.

signal launch(index: int)
signal chosen(index: int)

const WIDE := 340.0

var camp := {}
var map: StarMap
var sel := 0
var explorer: Win
var sheet: Win
var go: Button
var rows: Array = []
var _list: Scroller
var _marks: Marks
var _whole: Button
var _hint: Label


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func begin(c: Dictionary, m: StarMap) -> void:
	camp = c
	map = m
	theme = Look.theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_marks = Marks.new()
	_marks.home = self
	add_child(_marks)
	_build_explorer()
	map.picked.connect(_tapped)


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	Controls.device_changed.connect(_device)
	_layout()


func _exit_tree() -> void:
	if get_viewport().size_changed.is_connected(_layout): get_viewport().size_changed.disconnect(_layout)
	if Controls.device_changed.is_connected(_device): Controls.device_changed.disconnect(_device)
	if map and map.picked.is_connected(_tapped): map.picked.disconnect(_tapped)


# ------------------------------------------------------------------ Explorer

func _build_explorer() -> void:
	var info := Campaign.drive_info(camp)
	explorer = Win.make("%s\\ %s" % [info["letter"], info["star"]], "drive", false, 6)
	explorer.can_drag = false
	var tools := Look.hbox(4)
	explorer.body.add_theme_constant_override("separation", 6)
	explorer.body.add_child(tools)
	_whole = Look.tool("Overview", "map", func(): overview(not map.overview))
	_whole.custom_minimum_size = Vector2(0, 52)
	_whole.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(_whole)
	var next := Look.tool("Next", "target", func():
		var i := Campaign.suggested(camp)
		if i >= 0: choose(i))
	next.custom_minimum_size = Vector2(0, 52)
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(next)
	_list = Scroller.new()
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col := Look.vbox(0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(col)
	var f := Look.field(_list, Look.FIELD, Vector4(4, 4, 4, 4))
	f.size_flags_vertical = Control.SIZE_EXPAND_FILL
	explorer.body.add_child(f)
	for i in Campaign.SECTORS:
		var r := SectorRow.new()
		r.home = self
		r.index = i
		r.pressed.connect(func():
			Sound.ui("ui_click")
			choose(i))
		r.focus_entered.connect(func(): if Controls.device != Controls.TOUCH and sel != i: choose(i))
		r.gui_input.connect(func(e: InputEvent):
			if e.is_action_pressed("ui_accept") and not e.is_echo():
				r.accept_event()
				if sel == i: launch.emit(i)
				else: choose(i))
		col.add_child(r)
		rows.append(r)
	explorer.add_status(["%d of %d sectors clean" % [Campaign.cleared(camp), Campaign.SECTORS]])
	add_child(explorer)


func refresh() -> void:
	explorer.status.text = "%d of %d sectors clean" % [Campaign.cleared(camp), Campaign.SECTORS]
	for r in rows: r.queue_redraw()
	_fill_sheet()


func overview(on: bool) -> void:
	map.overview = on
	if sheet: sheet.visible = not on
	_layout()
	_whole.text = "Zoom in" if on else "Overview"


func _tapped(i: int) -> void:
	Sound.ui("ui_click")
	choose(i)


func choose(i: int, quiet := false) -> void:
	sel = i
	map.select(i, quiet)
	overview(false)
	for r in rows: r.queue_redraw()
	_fill_sheet()
	var r: Control = rows[i]
	if is_inside_tree():
		_list.ensure_control_visible.call_deferred(r)
		if Controls.device != Controls.TOUCH and not r.has_focus():
			Win.take_focus(r)
	if not quiet: Sound.play("ui_move", 0.5)
	chosen.emit(i)


func step(d: int) -> void:
	choose(posmod(sel + d, Campaign.SECTORS))


# ------------------------------------------------------------------ Properties

func _fill_sheet() -> void:
	if sheet:
		remove_child(sheet)
		sheet.queue_free()
	var d: Dictionary = camp["dirs"][sel]
	var m := Book.mission(d["kind"])
	var locked := Campaign.locked(camp, sel)
	sheet = Win.make("%s Properties" % d["name"], str(m["icon"]), false, 12)
	sheet.visible = not map.overview
	sheet.can_drag = false
	var row := Look.hbox(16)
	sheet.body.add_child(row)
	# picture and threat
	var pic := Look.pic("lock" if locked else str(m["icon"]), 104)
	var left := Look.vbox(6)
	left.add_child(Look.field(pic, Color("#e9e2d0"), Vector4(9, 9, 9, 9)))
	var pips := Pips.new()
	pips.n = int(d["threat"])
	pips.custom_minimum_size = Vector2(122, 26)
	left.add_child(pips)
	row.add_child(left)
	# words
	var mid := Look.vbox(3)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	var head := Look.hbox(12)
	head.add_child(Look.label(str(m["name"]), 30, Look.NAVY, true))
	var bio: Dictionary = SectorStage.biomes()[d["biome"]]
	var where := Look.label("%s, %s" % [bio["title"], "planet" if d["place"] == "planet" else "open space"], 20, Look.DIM)
	where.size_flags_vertical = Control.SIZE_SHRINK_END
	where.clip_text = true
	where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(where)
	mid.add_child(head)
	var span := _sheet_width() - 474.0                   # wrapped text needs its width up front
	for q in [[str(m["text"]), 22, Look.INK], [Campaign.note_of(camp, sel), 20, Look.DIM]]:
		var t := Look.para(q[0], q[1], q[2])
		t.custom_minimum_size.x = span
		mid.add_child(t)
	# pay and launch
	var right := Look.vbox(8)
	right.custom_minimum_size.x = 252
	row.add_child(right)
	var pay := Campaign.reward_of(camp, sel)
	var purse := Look.hbox(10)
	purse.alignment = BoxContainer.ALIGNMENT_CENTER
	purse.custom_minimum_size.y = 40
	for k in ["credits", "alloy", "circuits", "data"]:
		if int(pay[k]) > 0: purse.add_child(Look.count("star" if k == "credits" else k, "%d" % int(pay[k]), 22, 32))
	if d["disk"] == "waiting": purse.add_child(Look.pic("disk", 36))
	right.add_child(Look.field(purse, Color("#ece7da"), Vector4(8, 2, 8, 2)))
	if locked:
		go = Look.button("Locked", launch.emit.bind(sel), "lock", Vector2(252, 92))
	else:
		go = Look.button("Launch" if not d["cleared"] or d["disk"] == "waiting" else "Patrol", launch.emit.bind(sel), "ship", Vector2(252, 92))
	go.add_theme_font_size_override("font_size", 30)
	go.add_theme_constant_override("icon_max_width", 56)
	right.add_child(go)
	var state := "Not cleaned yet"
	if locked: state = "Needs %d more Master Disk%s" % [Campaign.DISKS_NEEDED - Campaign.disks(camp), "" if Campaign.DISKS_NEEDED - Campaign.disks(camp) == 1 else "s"]
	elif d["cleared"]: state = "Clean. Grade %s, best %d:%02d" % [Campaign.GRADES[maxi(0, int(d["grade"]))], int(d["best"]) / 60, int(d["best"]) % 60]
	var cells := sheet.add_status([state, "%s" % Book.campaign()["themes"][d["theme"]]["name"], ""])
	_hint = cells[2]
	cells[1].clip_text = false                           # the theme is short: give its room to the hint
	(cells[1].get_parent() as Control).size_flags_horizontal = Control.SIZE_FILL
	(cells[2].get_parent() as Control).size_flags_stretch_ratio = 1.5
	_device(Controls.device)
	add_child(sheet)
	_layout()


func _sheet_width() -> float:
	var safe := Look.safe_rect(get_viewport())
	return minf(1010.0, safe.size.x - WIDE - 24.0)


func _device(kind: String) -> void:
	if _hint == null or not is_instance_valid(_hint): return
	_hint.text = {Controls.PAD: "A launches, LB and RB browse", Controls.KEYS: "Enter launches, arrows browse"}.get(kind, "Tap a place to choose it")


func _layout() -> void:
	if explorer == null: return
	var full := get_viewport().get_visible_rect().size
	var safe := Look.safe_rect(get_viewport())
	var floor_y := safe.end.y - Taskbar.H
	explorer.position = safe.position + Vector2(8, 8)
	explorer.size = Vector2(WIDE, floor_y - safe.position.y - 16)
	if sheet:
		var x0 := safe.position.x + WIDE + 16
		var w := _sheet_width()
		sheet.custom_minimum_size.x = w
		sheet.reset_size()
		sheet.position = Vector2(x0 + (safe.end.x - 8 - x0 - w) * 0.5, floor_y - sheet.size.y - 8).round()
		map.free = Vector4((WIDE + 8 + safe.position.x) / full.x, 0.0, 0.0, (full.y - (floor_y if map.overview else sheet.position.y)) / full.y)


## Threat shown as one to four flames of card.
class Pips extends Control:
	var n := 1

	func _draw() -> void:
		for i in 4:
			draw_texture_rect(Look.icon("burst"), Rect2(i * 31, -2, 30, 30), false, Color.WHITE if i < n else Color(0.4, 0.4, 0.45, 0.28))


## One line of the Explorer tree.
class SectorRow extends Button:
	var home: MapDesk
	var index := 0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 62)
		for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		for sig in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			(sig as Signal).connect(queue_redraw)

	func _draw() -> void:
		var d: Dictionary = home.camp["dirs"][index]
		var on := home.sel == index
		var mid := size.y * 0.5
		var dots := Color("#8d877c")
		var y := 0.0
		while y < (mid if index == Campaign.SECTORS - 1 else size.y):
			draw_rect(Rect2(15, y, 2, 2), dots)
			y += 5.0
		for k in 4: draw_rect(Rect2(19 + k * 5, mid - 1, 2, 2), dots)
		var locked := Campaign.locked(home.camp, index)
		var tex := Look.icon("lock" if locked else str(Book.mission(d["kind"])["icon"]))
		if on or is_hovered():
			var r := Rect2(82, 6, size.x - 86, size.y - 12)
			draw_rect(r, Look.PICK if on else Color(0.12, 0.24, 0.58, 0.16))
			if on and has_focus():
				var x := r.position.x
				while x < r.end.x:
					draw_rect(Rect2(x, r.position.y + 2, 2, 2), Color("#ffd98a"))
					draw_rect(Rect2(x, r.end.y - 4, 2, 2), Color("#ffd98a"))
					x += 5.0
		draw_texture_rect(tex, Rect2(36, mid - 22, 44, 44), false, Color(1, 1, 1, 0.55) if locked else Color.WHITE)
		var ink := Color.WHITE if on else (Look.INK if not d["cleared"] else Look.DIM)
		var right := size.x - 12.0
		if d["cleared"]:
			var g := maxi(0, int(d["grade"]))
			var chip := Rect2(right - 28, mid - 15, 30, 30)
			draw_rect(chip, [Color("#8d877c"), Color("#3b86cf"), Color("#2f9a55"), Color("#e8a01c")][g])
			Look.write(self, Campaign.GRADES[g], chip.get_center(), 22, Color.WHITE, true, 1)
			right -= 36.0
		if d["disk"] != "":
			draw_texture_rect(Look.icon("disk"), Rect2(right - 28, mid - 16, 32, 32), false, Color.WHITE if d["disk"] == "taken" else Color(0.55, 0.6, 0.8, 0.42 if not on else 0.8))
			right -= 36.0
		Look.write(self, str(d["name"]), Vector2(90, mid), 23, ink, not d["cleared"], 0, Color(0, 0, 0, 0), right - 92.0)


## Captions under the planets, like files on a desktop.
class Marks extends Control:
	var home: MapDesk
	var _t := 0.0

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var map := home.map
		if map == null or not map.is_inside_tree() or map.on_title: return
		var room := get_viewport_rect().grow(40.0)
		var next := Campaign.suggested(home.camp)
		for i in map.bodies.size():
			var c := map.caption(i)
			var foot: Vector2 = c[0]
			if not room.has_point(foot): continue
			var d: Dictionary = home.camp["dirs"][i]
			var on := i == home.sel
			var size_ := 24 if on else 21
			Look._fonts()
			var w := (Look.bold if on else Look.regular).get_string_size(str(d["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
			var at := foot + Vector2(0, 16)
			if foot.x > home.explorer.get_global_rect().end.x and foot.x < size.x:      # a sector in view keeps its whole name in view
				at.x = minf(at.x, size.x - w * 0.5 - 12.0)
			if on:
				var r := Rect2(at - Vector2(w * 0.5 + 9, 17), Vector2(w + 18, 34))
				draw_rect(r, Look.PICK)
				var x := r.position.x
				while x < r.end.x:
					draw_rect(Rect2(x, r.position.y, 2, 2), Color("#ffd98a"))
					draw_rect(Rect2(x, r.end.y - 2, 2, 2), Color("#ffd98a"))
					x += 5.0
			Look.write(self, str(d["name"]), at, size_, Color.WHITE if not d["cleared"] or on else Color("#c9d6ea"), on, 1, Color(0, 0, 0.1, 0.0 if on else 0.9))
			if i == next and not on:
				var mid: Vector2 = c[1]
				var tip := mid - Vector2(0, float(c[2]) + 16.0 + 7.0 * absf(sin(_t * 3.0)))
				var p := PackedVector2Array([tip, tip + Vector2(-17, -24), tip + Vector2(17, -24)])
				draw_colored_polygon(PackedVector2Array([p[0] + Vector2(0, 5), p[1] + Vector2(-4, -3), p[2] + Vector2(4, -3)]), Color("#1e1d26"))
				draw_colored_polygon(p, Color("#ffc93d"))
				Look.write(self, "NEXT", tip - Vector2(0, 40), 20, Color("#ffe39a"), true, 1, Color(0, 0, 0.1, 0.9))
