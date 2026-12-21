class_name Desk
extends CanvasLayer
## Holds windows. Only the front one is live: the rest go grey behind a dithered veil,
## focus stays inside, and Back, Esc or B closes it.

var root: Control
var stack: Array = []                    ## [Control window, Callable cancel, Control last focus, bool veil]
var _veil: TextureRect
var _guard := false
var foot := 0.0                           ## height of a taskbar to stay clear of
var _calm := 0.0


func _init() -> void:
	layer = 20


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Look.theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(root)
	_veil = TextureRect.new()
	_veil.texture = load("res://art/ui/dither.png")
	_veil.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_veil.stretch_mode = TextureRect.STRETCH_TILE
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.modulate = Color(0.05, 0.05, 0.16, 0.55)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.visible = false
	root.add_child(_veil)
	get_viewport().gui_focus_changed.connect(_focus)
	get_viewport().size_changed.connect(_resized)


## For windows that pop up by themselves: a player who is still shooting must not buy by accident.
func calm(seconds := 0.45) -> void:
	_calm = seconds


func _process(dt: float) -> void:
	_calm = maxf(0.0, _calm - dt)


func _input(e: InputEvent) -> void:
	if _calm > 0.0 and busy() and (e.is_action_pressed("ui_accept") or e is InputEventMouseButton and e.pressed):
		get_viewport().set_input_as_handled()


## Opens `w` in front. `cancel` runs on Back/Esc/B; an invalid Callable means "not closable".
func open(w: Control, cancel := Callable(), at := Vector2.INF, veil := true) -> Control:
	var last := get_viewport().gui_get_focus_owner()
	if not stack.is_empty() and stack[-1][0] is Win:
		(stack[-1][0] as Win).active = false
	stack.append([w, cancel, last, veil])
	root.add_child(w)
	_restack()
	if w is Win:
		(w as Win).pop(at, foot)
	else:
		w.reset_size()
		if at != Vector2.INF: w.position = at
	w.tree_exited.connect(_gone.bind(w))
	if Controls.device != Controls.TOUCH:
		Win.focus_first(w)
	elif last:
		last.release_focus()
	return w


func shut(w: Control = null) -> void:
	if w == null:
		if stack.is_empty(): return
		w = stack[-1][0]
	if is_instance_valid(w) and w.get_parent():
		w.get_parent().remove_child(w)
		w.queue_free()


func shut_all() -> void:
	while not stack.is_empty():
		shut()


func busy() -> bool:
	return not stack.is_empty()


func top() -> Control:
	return stack[-1][0] if not stack.is_empty() else null


## Runs the front window's cancel action. True when there was a window to answer.
func back() -> bool:
	if stack.is_empty():
		return false
	var c: Callable = stack[-1][1]
	if c.is_valid():
		c.call()
	return true


func _gone(w: Control) -> void:
	for i in range(stack.size() - 1, -1, -1):
		if not is_instance_valid(stack[i][0]) or stack[i][0] == w:
			var last: Variant = stack[i][2]
			stack.remove_at(i)
			if is_inside_tree() and last != null and is_instance_valid(last) and (last as Control).is_inside_tree() and Controls.device != Controls.TOUCH:
				Win.take_focus(last)
	if is_inside_tree():
		_restack()
		if not stack.is_empty() and stack[-1][0] is Win:
			(stack[-1][0] as Win).active = true


func _restack() -> void:
	_veil.visible = false
	if stack.is_empty():
		return
	var front: Control = stack[-1][0]
	if not is_instance_valid(front) or front.get_parent() != root:
		return
	if stack[-1][3]:
		_veil.visible = true
		root.move_child(_veil, -1)
	root.move_child(front, -1)


func _focus(c: Control) -> void:
	if stack.is_empty() or _guard:
		return
	var front: Control = stack[-1][0]
	if is_instance_valid(front) and front.is_inside_tree() and c != front and not front.is_ancestor_of(c):
		_guard = true
		if not Win.focus_first(front):
			c.release_focus.call_deferred()
		_guard = false


func _resized() -> void:
	for s in stack:
		var w: Control = s[0]
		if w is Win and is_instance_valid(w):
			var room := root.get_viewport_rect().size
			w.position = w.position.clamp(Vector2.ZERO, (room - w.size).max(Vector2.ZERO))


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and busy():
		get_viewport().set_input_as_handled()
		back()


# ------------------------------------------------------------------ stock dialogs

## A message box. `buttons` = [[text, Callable, icon]...]; each closes the box first.
func message(title: String, icon: String, text: String, buttons: Array, face := "", width := 560.0) -> Win:
	var w := Win.make(title, icon, false)
	var row := Look.hbox(18)
	if face != "":
		row.add_child(Look.portrait(face, 128))
	else:
		row.add_child(Look.pic(icon, 76))
	var p := Look.para(text)
	p.custom_minimum_size.x = width - 180.0
	p.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(p)
	w.body.add_child(row)
	w.body.add_child(Look.gap(0, 4))
	var foot := Look.hbox(12)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	w.body.add_child(foot)
	var last := Callable()
	for b in buttons:
		var act: Callable = b[1]
		var go := func():
			shut(w)
			if act.is_valid(): act.call()
		foot.add_child(Look.button(b[0], go, b[2] if b.size() > 2 else "", Vector2(180, 72)))
		last = go
	open(w, last)
	return w
