class_name SlotsBox
extends RefCounted
## "My Campaigns": three drives in a tray, each a save slot.

## acts: open(slot), create(slot), erase(slot), close()
static func make(open: Callable, create: Callable, erase: Callable, close: Callable) -> Win:
	var w := Win.make("My Campaigns", "drive", true, 14)
	w.on_close = close
	var row := Look.hbox(12)
	w.body.add_child(row)
	var note := ""
	for i in Vault.SLOTS:
		var c := Vault.load_slot(i) if Vault.slot_exists(i) else {}
		if Vault.note != "" and Vault.slot_exists(i): note = "Slot %d: %s" % [i + 1, Vault.note]
		row.add_child(_card(i, c, open, create, erase))
	w.add_status([note if note != "" else "Campaigns save themselves after every sector and every purchase."])
	return w


static func _card(i: int, c: Dictionary, open: Callable, create: Callable, erase: Callable) -> Control:
	var col := Look.vbox(8)
	col.custom_minimum_size = Vector2(322, 384)
	if c.is_empty():
		var damaged := Vault.slot_exists(i)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		var p := Look.pic("warn" if damaged else "folder_open", 110)
		p.modulate = Color(1, 1, 1, 0.8)
		col.add_child(p)
		var l := Look.label("Cannot be read" if damaged else "Empty slot", 24, Look.DIM, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
		col.add_child(Look.gap(0, 10))
		var b := Look.button("New campaign", create.bind(i), "network", Vector2(290, 76))
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(b)
	else:
		var top := Look.hbox(12)
		top.add_child(Look.portrait(str(c["team"]), 112))
		var who := Look.vbox(2)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var n := Look.label(str(c["pilot"]), 26, Look.NAVY, true)
		n.clip_text = true
		who.add_child(n)
		who.add_child(Look.label(str(c["team"]), 20, Look.DIM))
		var ship := Look.label(str(c["ship"]["name"]), 20, Look.DIM)
		ship.clip_text = true
		who.add_child(ship)
		who.add_child(Look.label(str(Campaign.difficulty(c["difficulty"])["name"]), 20, Look.DIM))
		top.add_child(who)
		col.add_child(top)
		var info := Campaign.drive_info(c)
		col.add_child(Look.label("%s %s" % [info["letter"], info["star"]], 24, Look.INK, true))
		var g := Gauge.make(300, 32, Look.GREEN)
		g.value = float(Campaign.cleared(c)) / Campaign.SECTORS
		col.add_child(g)
		col.add_child(Look.label("%d of %d sectors clean%s" % [Campaign.cleared(c), Campaign.SECTORS, ". The Blot is gone" if c["finished"] else ""], 20, Look.DIM))
		var purse := Look.hbox(16)
		purse.add_child(Look.count("star", Look.money(int(c["wallet"]["credits"]))))
		purse.add_child(Look.count("disk", "%d/%d" % [Campaign.disks(c), Campaign.DISKS_NEEDED]))
		var mins := int(float(c["stats"]["time"]) / 60.0)
		purse.add_child(Look.count("clock", "%d min" % mins))
		col.add_child(purse)
		col.add_child(Look.gap(0, 0))
		var foot := Look.hbox(8)
		var go := Look.button("Continue", open.bind(i), "play", Vector2(214, 76))
		foot.add_child(go)
		var x := Look.button("", erase.bind(i), "trash_full", Vector2(80, 76))
		x.tooltip_text = "Delete this campaign"
		x.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		foot.add_child(x)
		col.add_child(foot)
	return Look.field(col, Color("#e4dfd3"), Vector4(14, 12, 14, 12))
