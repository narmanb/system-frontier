class_name ReportBox
extends Node
## What a sortie earned: a stamped grade, an itemised pay slip, salvage and gossip.

const INKS := [Color("#6f6a61"), Color("#2f6fb8"), Color("#23884a"), Color("#c98208")]
const WORDS := ["Messy, but clean.", "Tidy work.", "Very sharp folds.", "Flawless. Frame this one."]

var _steps: Array = []                  ## [Control, sound] revealed one after another
var _t := -0.35
var _total: Label
var _sum := 0.0
var _goal := 0
var _stamp: Stamp


static func make(c: Dictionary, rep: Dictionary, res: Dictionary, next: Callable) -> Win:
	var b := ReportBox.new()
	var i := int(rep["index"])
	var d: Dictionary = c["dirs"][i]
	var w := Win.make("Sector Report", "trophy", false, 14)
	w.add_child(b)
	var top := Look.hbox(18)
	w.body.add_child(top)
	b._stamp = Stamp.new()
	b._stamp.letter = Campaign.GRADES[rep["grade"]]
	b._stamp.word = "CLEAN" if rep["first"] else "PATROL"
	b._stamp.ink = INKS[rep["grade"]]
	b._stamp.custom_minimum_size = Vector2(226, 206)
	top.add_child(b._stamp)
	var col := Look.vbox(4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.custom_minimum_size.x = 740
	top.add_child(col)
	col.add_child(Look.label("%s is clean" % d["name"], 38, Look.NAVY, true))
	var secs := int(res["time"])
	var best := "" if rep["first"] or float(d["best"]) < float(res["time"]) else ", your best time"
	col.add_child(Look.label("%s in %d:%02d%s" % [Book.mission(d["kind"])["name"], secs / 60, secs % 60, best], 23, Look.DIM))
	col.add_child(Look.label(WORDS[rep["grade"]], 25, Look.INK, true))
	var cuts := PackedStringArray()
	for q in rep["cuts"]: cuts.append("%s -%d" % [q[0], roundi(q[1])])
	col.add_child(Look.para("%d points of 100.%s" % [roundi(rep["points"]), " " + ", ".join(cuts) + "." if not cuts.is_empty() else ""], 21, Look.DIM))
	if rep["disk"]: col.add_child(b._news("disk", "Master Disk secured. %d of %d." % [Campaign.disks(c), Campaign.DISKS_NEEDED]))
	elif d["disk"] == "waiting": col.add_child(b._news("warn", "The Master Disk is still out there. Fly this sector again to win it."))
	if rep["unlocked"]: col.add_child(b._news("lock", "The way into the Inkwell is open."))
	var low := Look.hbox(14)
	w.body.add_child(low)
	# pay slip
	var slip := Look.vbox(3)
	slip.custom_minimum_size.x = 460
	for l in rep["lines"]:
		var h := Look.hbox(8)
		h.add_child(Look.pic(l[0], 30))
		h.add_child(Look.label(str(l[1]), 22))
		if str(l[2]) != "": h.add_child(Look.label(str(l[2]), 20, Look.DIM))
		h.add_child(Look.gap(0, 0, true))
		h.add_child(Look.label("%s%s" % ["+" if int(l[3]) >= 0 else "", Look.money(int(l[3]))], 22, Look.INK if int(l[3]) >= 0 else Look.RED, true))
		h.modulate.a = 0.0
		slip.add_child(h)
		b._steps.append([h, "count"])
		b._goal += int(l[3])
	slip.add_child(HSeparator.new())
	var sum := Look.hbox(8)
	sum.add_child(Look.label("Total", 25, Look.INK, true))
	sum.add_child(Look.gap(0, 0, true))
	sum.add_child(Look.pic("star", 32))
	b._total = Look.label("0", 27, Look.INK, true)
	sum.add_child(b._total)
	slip.add_child(sum)
	low.add_child(Look.group("Pay slip", slip))
	# salvage and relations
	var side := Look.vbox(10)
	side.custom_minimum_size.x = 460
	low.add_child(side)
	var bits := Look.hbox(22)
	var any := false
	for k in ["alloy", "circuits", "data"]:
		if int(rep["salvage"][k]) > 0:
			any = true
			bits.add_child(Look.count(k, "+%d" % int(rep["salvage"][k]), 24, 40))
	if not any: bits.add_child(Look.label("Nothing this time", 21, Look.DIM))
	bits.modulate.a = 0.0
	b._steps.append([bits, "salvage" if any else ""])
	side.add_child(Look.group("Salvage", bits))
	var rel := Look.vbox(4)
	for q in (rep["relations"] as Array).slice(0, 4):
		var h := Look.hbox(10)
		h.custom_minimum_size.y = 34
		h.add_child(Look.label(str(q[0]), 21))
		h.add_child(Look.gap(0, 0, true))
		var bar := CrewsBox.RelationBar.new()
		bar.value = q[2]
		bar.was = q[1]
		bar.custom_minimum_size = Vector2(180, 30)
		h.add_child(bar)
		var dv := roundi(float(q[2]) - float(q[1]))
		var l := Look.label("%s%d" % ["+" if dv > 0 else "", dv], 21, Look.GREEN if dv > 0 else Look.RED, true)
		l.custom_minimum_size.x = 46
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(l)
		h.modulate.a = 0.0
		b._steps.append([h, "ui_move"])
		rel.add_child(h)
	if rel.get_child_count() == 0: rel.add_child(Look.label("Nobody changed their mind about you.", 21, Look.DIM))
	side.add_child(Look.group("Relations", rel))
	var foot := Look.hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_END
	w.body.add_child(foot)
	foot.add_child(Look.button("Continue", next, "check", Vector2(230, 74)))
	return w


func _news(icon: String, text: String) -> Control:
	var h := Look.hbox(10)
	h.add_child(Look.pic(icon, 36))
	var l := Look.label(text, 22, Look.INK, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	return h


func _process(dt: float) -> void:
	_t += dt
	if _stamp and _t > 0.0 and _stamp.age < 0.0: _stamp.slam()
	if _t > 0.55 and not _steps.is_empty():
		_t = 0.40
		var s: Array = _steps.pop_front()
		create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(s[0], "modulate:a", 1.0, 0.12)
		if s[1] != "": Sound.play(s[1], 0.5)
	if _total:
		var shown := _goal if _steps.is_empty() else int(_goal * 0.6)
		_sum = move_toward(_sum, shown, dt * maxf(40.0, absf(_goal) * 1.6))
		_total.text = Look.money(roundi(_sum))


## The end of a Recycle Bin run.
static func endless(res: Dictionary, place: int, ship: String, again: Callable, leave: Callable) -> Win:
	var b := ReportBox.new()
	var w := Win.make("Recycle Bin", "bin", false, 14)
	w.add_child(b)
	var top := Look.hbox(18)
	w.body.add_child(top)
	b._stamp = Stamp.new()
	b._stamp.letter = str(place) if place > 0 else "-"
	b._stamp.word = "RECORD" if place == 1 else ("PLACE" if place > 0 else "RECYCLED")
	b._stamp.ink = INKS[3] if place == 1 else (INKS[1] if place > 0 else INKS[0])
	b._stamp.custom_minimum_size = Vector2(226, 206)
	top.add_child(b._stamp)
	var col := Look.vbox(4)
	col.custom_minimum_size.x = 520
	top.add_child(col)
	col.add_child(Look.label("The bin has been emptied", 32, Look.NAVY, true))
	col.add_child(Look.label("%s lasted %d wave%s." % [ship, int(res["wave"]), "" if int(res["wave"]) == 1 else "s"], 23, Look.DIM))
	b._goal = int(res["score"])
	var sum := Look.hbox(10)
	sum.add_child(Look.label("Score", 26, Look.INK, true))
	b._total = Look.label("0", 40, Look.INK, true)
	sum.add_child(b._total)
	col.add_child(sum)
	var secs := int(res["time"])
	var line := Look.hbox(20)
	line.add_child(Look.count("swords", "%d down" % int(res["stats"]["kills"]), 22, 32))
	line.add_child(Look.count("file", "%d saved" % int(res["stats"]["files"]), 22, 32))
	line.add_child(Look.count("clock", "%d:%02d" % [secs / 60, secs % 60], 22, 32))
	col.add_child(line)
	var foot := Look.hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_END
	w.body.add_child(foot)
	foot.add_child(Look.button("Again", again, "play", Vector2(200, 74)))
	foot.add_child(Look.button("Desktop", leave, "home", Vector2(200, 74)))
	return w


## The drive is clean: everybody signs the card.
static func ending(c: Dictionary, close: Callable) -> Win:
	var w := Win.make("The Drive Is Clean", "burst", false, 16)
	var text := Look.para("The Blot is gone, down to the last drip. On %s %s the lights are coming back on, one sector at a time." % [Campaign.drive_info(c)["letter"], Campaign.drive_info(c)["star"]], 24)
	text.custom_minimum_size.x = 960
	w.body.add_child(text)
	var row := Look.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for t in Book.factions(): row.add_child(Look.portrait(t, 106))
	w.body.add_child(Look.field(row, Color("#fff6d8"), Vector4(12, 12, 12, 12)))
	var best := ""
	var top := -101.0
	for t in c["wallet"]["relations"]:
		if t != c["team"] and float(c["wallet"]["relations"][t]) > top:
			top = float(c["wallet"]["relations"][t])
			best = t
	var line := str((Book.factions()[best]["lines"]["thanks"] as Array)[0])
	var quote := Look.hbox(14)
	quote.add_child(Look.portrait("Nib", 86))
	var p := Look.para("Well flown, %s. The %s sent a card. It says: \"%s\" I am keeping it in the glove box." % [c["pilot"], best, line], 23)
	p.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	quote.add_child(p)
	w.body.add_child(quote)
	var st: Dictionary = c["stats"]
	var grades := [0, 0, 0, 0]
	for d in c["dirs"]: grades[clampi(int(d["grade"]), 0, 3)] += 1
	var nums := Look.hbox(26)
	nums.alignment = BoxContainer.ALIGNMENT_CENTER
	for q in [["clock", "%d min flown" % int(float(st["time"]) / 60.0)], ["file", "%d files home" % int(st["files"])], ["swords", "%d ships unfolded" % int(st["kills"])], ["person", "%d helped" % int(st["helped"])], ["trophy", "%d S grades" % grades[3]]]:
		nums.add_child(Look.count(q[0], q[1], 22, 34))
	w.body.add_child(nums)
	var foot := Look.hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_child(Look.button("Keep flying", close, "ship", Vector2(260, 76)))
	w.body.add_child(foot)
	return w


## A rubber stamp that lands with a thump.
class Stamp extends Control:
	var letter := "S"
	var word := "CLEAN"
	var ink := Color("#c98208")
	var age := -1.0

	func slam() -> void:
		age = 0.0
		Sound.play("staple", 0.9)
		Sound.play("boom_s", 0.25)

	func _process(dt: float) -> void:
		if age >= 0.0 and age < 1.0:
			age += dt
			queue_redraw()

	func _draw() -> void:
		BevelBox.make(BevelBox.WELL, Look.LIGHT_CARD).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
		if age < 0.0: return
		var k := clampf(age / 0.13, 0.0, 1.0)
		var s := lerpf(2.1, 1.0, k * k)
		var c := Color(ink, 0.25 + 0.70 * k)
		draw_set_transform(size * 0.5, -0.20, Vector2(s, s))
		Look._fonts()
		draw_arc(Vector2.ZERO, 90, 0, TAU, 64, c, 7.0, true)
		draw_arc(Vector2.ZERO, 79, 0, TAU, 64, c, 2.5, true)
		var f := Look.display
		var w := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 118).x
		draw_string(f, Vector2(-w * 0.5, 34), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 118, c)
		var b := Look.bold
		var w2 := b.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		draw_rect(Rect2(-w2 * 0.5 - 9, 42, w2 + 18, 29), c)
		draw_string(b, Vector2(-w2 * 0.5, 65), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Look.LIGHT_CARD)
		for i in 8:                                       # dry patches where the ink did not take
			var a := i * 2.4 + 0.7
			draw_circle(Vector2(cos(a), sin(a)) * (84.0 - (i % 3) * 22.0), 1.6 + (i % 3), Color(Look.LIGHT_CARD, 0.85))
		draw_set_transform(Vector2.ZERO, 0.0)
