class_name StopScreen
extends CanvasLayer
## The blue page an old desktop computer shows after a crash, except that this one can be
## useful: it says how far the last start got and what the system recorded about its end.

signal chosen

var _copied: Button


func _init() -> void:
	layer = 62


func _ready() -> void:
	print(Recorder.report())
	var back := ColorRect.new()
	back.color = Color("#142a78")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.theme = Look.theme()
	add_child(back)
	var safe := Look.safe_rect(get_viewport())
	var col := Look.vbox(10)
	col.position = safe.position + Vector2(44, 24)
	col.size = safe.size - Vector2(88, 44)
	back.add_child(col)
	var pale := Color("#dfe6ff")
	var tag := PanelContainer.new()
	var plate := StyleBoxFlat.new()
	plate.bg_color = pale
	plate.set_content_margin_all(4)
	plate.content_margin_left = 16
	plate.content_margin_right = 16
	tag.add_theme_stylebox_override("panel", plate)
	tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tag.add_child(Look.label("SYSTEM FRONTIER", 24, Color("#142a78"), true))
	col.add_child(tag)
	col.add_child(Look.para("The game stopped by surprise last time. Here is what was recorded. A picture of this page is all that is needed to track the fault down.", 22, pale))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var l := Look.para(Recorder.report(), 19, Color.WHITE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_constant_override("line_spacing", -1)
	scroll.add_child(l)
	col.add_child(Look.label("This start: %s" % Recorder.LEVELS[Recorder.safe], 22, Color("#ffd76a")))
	var row := Look.hbox(12)
	col.add_child(row)
	var go := Look.button("Start", _go.bind(-1), "play", Vector2(210, 64))
	row.add_child(go)
	if Recorder.safe > 0: row.add_child(Look.button("Try full graphics", _go.bind(0), "star", Vector2(270, 64)))
	elif Recorder.fell_at != "" or not Recorder.death.is_empty(): row.add_child(Look.button("Start in Safe Mode", _go.bind(1), "shield", Vector2(290, 64)))
	_copied = Look.button("Copy this text", _copy, "copy", Vector2(240, 64))
	row.add_child(_copied)
	go.grab_focus()


func _go(level: int) -> void:
	if level >= 0:
		Recorder.set_safe(level)
		Options.apply()
	chosen.emit()


func _copy() -> void:
	DisplayServer.clipboard_set(Recorder.report())
	_copied.text = "Copied"
