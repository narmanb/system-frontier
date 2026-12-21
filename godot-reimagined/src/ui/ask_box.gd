class_name AskBox
extends RefCounted
## Windows for questions the simulation asks (`sim.choice`) and the Tinker's field shop.

const ICONS := {"repair": "wrench", "trade": "circuits", "darts": "dart", "leave": "exit", "purge": "blot", "fight": "swords", "tribute": "star", "again": "flag",
	"power": "gun", "rate": "bolt", "cool": "heat", "hull": "hull", "shield": "shield", "fold": "fold", "magnet": "target", "speed": "fuel", "fan": "burst", "ram": "ship", "tape": "wrench"}


## Builds the window for the pending choice and calls `done(id)` with the answer.
static func make(sim: SectorSim, done: Callable) -> Win:
	var c := sim.choice
	match str(c["kind"]):
		"perk": return _cards("System Update", "Wave %d is done. Install one update before the next wave." % c["wave"], c["options"], done)
		"vendor": return _talk(sim, "Tinker's Cart", "tinker", "Tinker", "The Tinker", "Rivets, tape, darts! Prices as fair as they come out here.", c["options"], done)
		"quarantine": return _talk(sim, "Quarantine", "alarm", "Nib", "Nib", "Sealed container. Something inside is humming the same note over and over. I can purge it, but it will take fuel.", c["options"], done)
		"crane":
			return _talk(sim, "Black Hole", "hole", "Crane", "The Thousandth Crane", "Nine hundred and ninety-nine were folded before me. " + ("The Master Disk is mine to keep, unless you can show me why it should be yours." if c["disk"] else "Why do you disturb the dark?"), c["options"], done)
		"rematch":
			return _talk(sim, "Race Result", "flag", "Comet Post", "Race Steward", "%s place in %.1f seconds. %s" % [["", "First", "Second", "Third", "Fourth", "Fifth"][clampi(int(c["place"]), 0, 5)], float(c["time"]), "The Master Disk goes to first place only. Another go?" if c["disk"] else "Fancy another go?"], c["options"], done)
	return _talk(sim, "Question", "help", "Nib", "Nib", "", c["options"], done)


static func _talk(sim: SectorSim, title: String, icon: String, face: String, who: String, text: String, options: Array, done: Callable) -> Win:
	var w := Win.make(title, icon, false)
	var row := Look.hbox(18)
	w.body.add_child(row)
	row.add_child(Look.portrait(face, 190))
	var col := Look.vbox(8)
	col.custom_minimum_size.x = 560
	row.add_child(col)
	col.add_child(Look.label(who, Look.BODY, Look.NAVY, true))
	var p := Look.para(text)
	p.custom_minimum_size.x = 560
	col.add_child(p)
	for o in options:
		var cost := int(o["cost"])
		var able: bool = cost <= int(sim.wallet["credits"]) and not (o["id"] == "trade" and int(sim.wallet["salvage"]["data"]) < 1)
		col.add_child(Look.offer(ICONS.get(o["id"], "right"), str(o["label"]), str(o["detail"]), cost, done.bind(str(o["id"])), Vector2(560, 78 if str(o["detail"]) != "" else 66), able))
	w.add_status(["%s credits" % Look.money(int(sim.wallet["credits"])), "%d data, %d circuits" % [int(sim.wallet["salvage"]["data"]), int(sim.wallet["salvage"]["circuits"])]])
	return w


## Three tall cards side by side.
static func _cards(title: String, text: String, options: Array, done: Callable) -> Win:
	var w := Win.make(title, "save", false)
	w.body.add_child(Look.label(text))
	var row := Look.hbox(14)
	w.body.add_child(row)
	for o in options:
		var b := Look.button("", done.bind(str(o["id"])), "", Vector2(290, 300))
		var col := Look.vbox(8)
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pic := Look.pic(ICONS.get(o["id"], "save"), 116)
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var holder := Look.field(pic, Color("#e6dfcd"), Vector4(10, 10, 10, 10))
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(holder)
		var a := Look.para(str(o["label"]))
		a.add_theme_font_override("font", Look.bold)
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(a)
		var d := Look.para(str(o["detail"]), Look.SMALL, Look.DIM)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(d)
		b.add_child(col)
		row.add_child(b)
	return w


## The Tinker's shop. Rebuilds its shelves after every purchase.
static func shop(sim: SectorSim, close: Callable) -> Win:
	var w := Win.make("Tinker's Field Service", "tinker", true)
	w.on_close = close
	var row := Look.hbox(18)
	w.body.add_child(row)
	var left := Look.vbox(10)
	row.add_child(left)
	left.add_child(Look.portrait("Tinker", 210))
	var words := Look.para("Docked and clamped. What's rattling?", 22)
	words.custom_minimum_size = Vector2(218, 96)
	left.add_child(Look.field(words, Look.TIP, Vector4(10, 8, 10, 8)))
	var undock := Look.button("Undock", close, "exit", Vector2(218, 74))
	left.add_child(undock)
	var shelf := GridContainer.new()
	shelf.columns = 2
	shelf.add_theme_constant_override("h_separation", 12)
	shelf.add_theme_constant_override("v_separation", 12)
	row.add_child(shelf)
	var cells := w.add_status(["", ""])
	var stock := []
	var fill := func(self_: Callable, focus: int):
		for c in shelf.get_children():
			shelf.remove_child(c)
			c.queue_free()
		stock.clear()
		var i := 0
		for o in sim.shop():
			var cost := int(o["cost"])
			var able := cost > 0 and cost <= int(sim.wallet["credits"])
			var id := str(o["id"])
			var k := i
			var b := Look.offer(o["icon"], o["label"], o["detail"], cost, func():
				if sim.buy(id):
					Sound.play("ui_buy", 0.8)
					words.text = {"fuel": "Topped up. Smell that? Lovely.", "hull": "Taped, glued and pressed.", "darts": "Mind the pointy end.", "laser": "New spring, new staples. Bites harder.", "armor": "Another ply. She'll creak a bit.", "warrant": "Stamped, filed, forgotten."}.get(id, "Done!")
				else:
					Sound.ui("ui_deny")
				self_.call(self_, k), Vector2(400, 104), able)
			shelf.add_child(b)
			stock.append(b)
			i += 1
		(cells[0] as Label).text = "%s credits" % Look.money(int(sim.wallet["credits"]))
		(cells[1] as Label).text = "Warrant level %d" % int(sim.wallet["warrant"]) if int(sim.wallet["warrant"]) > 0 else "No warrant"
		if focus >= 0 and Controls.device != Controls.TOUCH:
			var b: Button = stock[focus]
			(undock if b.disabled else b).grab_focus.call_deferred()
	fill.call(fill, -1)
	return w
