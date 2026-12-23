class_name HelpBox
extends RefCounted
## The Help window: flying, fighting, files and law, and the keys for every device.

static func make(close: Callable, first := 0) -> Win:
	var w := Win.make("Help", "help", true)
	w.on_close = close
	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(900, 480)
	tabs.theme = Look.theme()
	w.body.add_child(tabs)
	tabs.add_child(_text("Flying", [
		["compass", "Space does not slow you down", "There are no brakes. The nose can point anywhere while you drift on. To stop or turn, swing round and thrust the other way."],
		["burst", "Knocks and spins", "Hit a rock or a ship and you bounce off, spinning. Steer against the spin to catch it. A better stabiliser catches it faster."],
		["ship", "Rather easy?", "Options, Controls, Flying: Easy. Point where you want to go, and the ship trims the drift and catches spins for you."],
		["fuel", "Fuel is thrust", "Every second of engine burns fuel. Collect blue canisters. With an empty tank you still limp along."],
		["fold", "Fold to dash", "Space is a sheet of paper, and your ship can fold it. A fold jumps you forward and passes through shots."],
		["gate", "The way out", "When the orders are done the fold gate opens. Follow the gold arrow and fly into it."],
		["map", "The sheet has no edge", "Fly off one side and you arrive on the other. Tap the radar to open the large chart."]]))
	tabs.add_child(_text("Fighting", [
		["heat", "Heat", "Every shot heats the guns. At full heat they lock until they have cooled. Short bursts win fights."],
		["shield", "Shield", "Soaks most of a hit, then recharges. It fills much faster after four quiet seconds."],
		["dart", "Darts", "Homing and limited. Save them for skirmishers, burning glasses and champions."],
		["burst", "Burning glasses", "They charge for a second, then sweep a long beam. Fold sideways, or hit them while they charge."],
		["tinker", "The Tinker", "Call him from the Launch menu at any time. He refuels, repairs, sells darts and settles warrants."]]))
	tabs.add_child(_text("Files and law", [
		["file", "Loose files", "Touch them to save them. Others want them too: a carrier drops its file when its ship is lost."],
		["blot", "Infected files", "Pink and dripping. Touching one hurts. Shoot the ink off and the file is clean again."],
		["law", "Warrants", "Shooting clean files or Registry ships is a crime. With a warrant, officers come. Stop and hold fire to pay a fine, or run."],
		["network", "Relations", "Every crew remembers. Friends hand over files and send help. Enemies ambush you."],
		["disk", "Master Disks", "Four of them open the Inkwell, where the Blot lives. Races, duels and black holes hold them."]]))
	tabs.add_child(_keys())
	for i in 4:
		tabs.set_tab_icon(i, Look.icon(["ship", "swords", "file", "keys"][i]))
	tabs.current_tab = first
	tabs.tab_changed.connect(func(_i): Sound.ui("ui_move"))
	w.add_child(OptionsBox.TabKeys.new(tabs))
	var foot := Look.hbox(12)
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_child(Look.button("Close", close, "check", Vector2(180, 68)))
	w.body.add_child(foot)
	return w


static func _text(name_: String, rows: Array) -> Control:
	var p := OptionsBox.page(name_)
	for r in rows:
		var h := Look.hbox(16)
		var pic := Look.pic(r[0], 58)
		pic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(pic)
		var v := Look.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(Look.label(r[1], Look.BODY, Look.NAVY, true))
		v.add_child(Look.para(r[2], 22))
		h.add_child(v)
		(p[1] as Control).add_child(h)
	return p[0]


static func _keys() -> Control:
	var p := OptionsBox.page("Controls")
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 10)
	(p[1] as Control).add_child(g)
	for r in [["", "Touch", "Gamepad", "Keyboard"], ["Turn", "Left thumb", "Left stick", "A D, or arrows"], ["Thrust", "THRUST", "A or LT", "W, or up"], ["Fly to pointer", "", "", "Hold right mouse"], ["Fire", "FIRE", "RT or RB", "Space, left mouse"], ["Dart", "DART", "X or LB", "X or Shift"], ["Fold dash", "FOLD", "B", "C or F"],
			["Navigator (autopilot)", "Compass icon", "Y", "Q"], ["Call the Tinker", "Launch menu", "Right stick click", "T"], ["Orders and sector chart", "Tap the windows", "Back", "Tab"], ["Launch menu (pause)", "Launch", "Start", "Esc or P"], ["Menus", "Tap", "A, B, LB and RB", "Enter, Esc, Page keys"], ["Camera distance", "Options", "Options", "Mouse wheel, + and -"], ["Mute, full screen", "Speaker icon", "", "M, F11"]]:
		for i in 4:
			var l := Look.label(r[i], 22, Look.INK if i > 0 else Look.NAVY, i == 0 or r[0] == "")
			g.add_child(l)
	return p[0]
