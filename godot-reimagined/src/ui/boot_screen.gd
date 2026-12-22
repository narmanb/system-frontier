class_name BootScreen
extends CanvasLayer
## A short start-up screen in the spirit of an old desktop computer. The first planets are
## cut on another thread while it counts. Tap or press anything to hurry it along.

signal done

const LINES := [
	["NIBBLE Modular BIOS v1.0", 0.0], ["Folded, scored and glued by hand", 0.04], ["", 0.0],
	["Paper memory test", 0.10, "640 sheets OK"], ["", 0.0],
	["Unfolding drive C:", 0.12, "Cobalt"], ["Unfolding drive D:", 0.10, "Rosefire"], ["Unfolding drive E:", 0.10, "Old Amber"], ["Unfolding drive X:", 0.10, "not named yet"], ["", 0.0],
	["Navigator module", 0.12, "NIB, awake"], ["Looking for the Blot", 0.34, "found. That is not good."], ["", 0.0],
	["Starting System Frontier...", 0.30]]

var hold := Callable()                  ## returns true while the caller still needs time
var _box: Control
var _row := 0
var _wait := 0.25
var _left: VBoxContainer
var _over := 0.0
var _cursor: ColorRect
var _t := 0.0
var _note: Label


func _init() -> void:
	layer = 60


func _ready() -> void:
	Look.theme()
	_box = ColorRect.new()
	(_box as ColorRect).color = Color("#070710")
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.theme = Look.theme()
	add_child(_box)
	var safe := Look.safe_rect(get_viewport())
	_left = Look.vbox(1)
	_left.position = safe.position + Vector2(48, 40)
	_box.add_child(_left)
	var badge := Look.pic("ship", 150)
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	badge.position = Vector2(safe.end.x - 210, safe.position.y + 44)
	badge.size = Vector2(150, 150)
	_box.add_child(badge)
	var foot := Look.label("Tap or press any key to skip", 20, Color("#6d6f86"))
	foot.position = Vector2(safe.position.x + 48, safe.end.y - 60)
	_box.add_child(foot)
	_cursor = ColorRect.new()
	_cursor.color = Color("#cfd2e6")
	_cursor.custom_minimum_size = Vector2(14, 24)
	_cursor.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_left.add_child(_cursor)


func _process(dt: float) -> void:
	_t += dt
	_cursor.modulate.a = 1.0 if fposmod(_t, 0.5) < 0.3 else 0.0
	_wait -= dt
	if _row < LINES.size():
		if _wait <= 0.0:
			var l: Array = LINES[_row]
			_add(l)
			_row += 1
			_wait = float(l[1]) + 0.05
		return
	_over += dt
	if _over > 0.45 and not (hold.is_valid() and hold.call()):
		set_process(false)
		done.emit()


func _add(l: Array) -> void:
	var h := Look.hbox(0)
	var a := Look.label(l[0] if l[0] != "" else " ", 24, Color("#cfd2e6") if _row > 1 else Color("#fff1c9"), _row == 0)
	a.custom_minimum_size.x = 330 if l.size() > 2 else 0
	h.add_child(a)
	if l.size() > 2:
		h.add_child(Look.label(l[2], 24, Color("#ffb52e") if "Blot" in l[0] else Color("#8fe6b0")))
		Sound.play("ui_move", 0.25)
	_left.add_child(h)
	_left.move_child(_cursor, -1)


## One more line under the others that keeps changing: what is being unfolded right now.
func note(text: String) -> void:
	if _note == null:
		_note = Look.label("", 24, Color("#8fe6b0"))
		_left.add_child(_note)
	_note.text = text


func _input(e: InputEvent) -> void:
	if _over > 0.45: return
	if (e is InputEventKey or e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventJoypadButton) and e.is_pressed():
		get_viewport().set_input_as_handled()
		while _row < LINES.size():
			_add(LINES[_row])
			_row += 1
		_over = 1.0
