class_name BinBox
extends Node
## The Recycle Bin: choose any ship and see how many waves it survives.

var ships: Array = []
var at := 0
var diff := "standard"
var _stand: ShipStand
var _bars: ShipStand.Ratings
var _name: Label
var _desc: Label


## `go(ship, difficulty)` starts a run.
static func make(go: Callable, close: Callable, ship_id := "") -> Win:
	var b := BinBox.new()
	for s in Vault.hangar(): b.ships.append(s)
	for id in Book.hulls()["order"]: b.ships.append(Campaign.ship_spec(id))
	b.diff = str(Options.get_v("difficulty"))
	for i in b.ships.size():
		if b.ships[i]["id"] == ship_id: b.at = i
	var w := Win.make("Recycle Bin", "bin", true, 14)
	w.on_close = close
	w.add_child(b)
	var row := Look.hbox(16)
	w.body.add_child(row)
	# the ship
	var left := Look.vbox(8)
	row.add_child(left)
	b._stand = ShipStand.make(Vector2(430, 250))
	left.add_child(Look.field(b._stand, Look.INK, Vector4(4, 4, 4, 4)))
	var pick := Look.hbox(6)
	pick.add_child(Look.button("", b._turn.bind(-1), "left", Vector2(70, 58)))
	b._name = Look.label("", 24, Look.NAVY, true)
	b._name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b._name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b._name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b._name.clip_text = true
	pick.add_child(b._name)
	pick.add_child(Look.button("", b._turn.bind(1), "right", Vector2(70, 58)))
	left.add_child(pick)
	b._bars = ShipStand.Ratings.new(240.0)
	left.add_child(b._bars)
	# rules, records, launch
	var right := Look.vbox(10)
	right.custom_minimum_size.x = 540
	row.add_child(right)
	var talk := Look.hbox(14)
	talk.add_child(Look.portrait("Nib", 96))
	var p := Look.para("Everything deleted ends up here, and it is not happy. Survive a wave, install an update, repeat. Every fifth wave the Shredder comes down.", 21)
	p.custom_minimum_size.x = 410
	talk.add_child(p)
	right.add_child(talk)
	var diffs := []
	for d in Book.campaign()["difficulties"]: diffs.append([d["name"], d["id"]])
	right.add_child(OptionsBox.pick(diffs, b.diff, func(v):
		b.diff = v
		Options.set_v("difficulty", v)))
	var rec := Vault.records()
	var table := GridContainer.new()
	table.columns = 4
	table.add_theme_constant_override("h_separation", 18)
	table.add_theme_constant_override("v_separation", 3)
	var top: Array = rec["top"]
	for i in 5:
		var r: Dictionary = top[i] if i < top.size() else {}
		var ink := Look.INK if not r.is_empty() else Color("#a39d91")
		var cells := ["%d." % (i + 1), Look.money(int(r["score"])) if not r.is_empty() else "...", "Wave %d" % int(r["wave"]) if not r.is_empty() else "", str(r["ship"]) if not r.is_empty() else ""]
		for k in 4:
			var l := Look.label(cells[k], 21, ink, i == 0 and k < 2)
			if k == 1: l.custom_minimum_size.x = 100
			if k == 3: l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.clip_text = k == 3
			table.add_child(l)
	right.add_child(Look.group("Records", table))
	var go_ := Look.button("Launch", func(): go.call(b.ships[b.at], b.diff), "ship", Vector2(540, 86))
	w.set_meta("first", go_)
	go_.add_theme_font_size_override("font_size", 30)
	go_.add_theme_constant_override("icon_max_width", 56)
	right.add_child(go_)
	w.add_status(["%d run%s, %d ships recycled" % [int(rec["runs"]), "" if int(rec["runs"]) == 1 else "s", int(rec["kills"])], "Your campaigns are safe"])
	b._show()
	w.add_child(Shoulder.new(b))
	return w


func _turn(d: int) -> void:
	at = posmod(at + d, ships.size())
	_show()


func _show() -> void:
	var s: Dictionary = ships[at]
	_name.text = str(s["name"])
	_stand.show_ship(s, s["livery"])
	_bars.show_perf(Blueprint.compute(s))


class Shoulder extends Node:
	var box: BinBox

	func _init(b: BinBox) -> void:
		box = b

	func _ready() -> void:
		var up := get_parent()
		while up and not up is Win: up = up.get_parent()
		if up: (up as Win).whisper("LB and RB choose a ship", "Page Up and Page Down choose a ship")

	func _unhandled_input(e: InputEvent) -> void:
		var d := 1 if e.is_action_pressed("tab_next") else (-1 if e.is_action_pressed("tab_prev") else 0)
		if d != 0:
			get_viewport().set_input_as_handled()
			Sound.ui("ui_move")
			box._turn(d)
