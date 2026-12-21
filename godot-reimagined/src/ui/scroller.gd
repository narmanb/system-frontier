class_name Scroller
extends ScrollContainer
## A scroll area you can drag from anywhere, buttons included. A tap still presses the
## button; a drag scrolls and cancels the press. The right stick scrolls too, and a page
## without any buttons takes the focus itself, so that up and down scroll it.

var _from := Vector2.INF
var _start := Vector2.ZERO
var _moved := false
var _speed := 0.0


func _ready() -> void:
	scroll_deadzone = 10000                # the built-in drag would fight this one
	follow_focus = true
	if not _usable(self):
		focus_mode = Control.FOCUS_ALL
		draw_focus_border = true


static func _usable(n: Node) -> bool:
	for c in n.get_children():
		if c is Control and (c as Control).focus_mode == Control.FOCUS_ALL or _usable(c): return true
	return false


func _gui_input(e: InputEvent) -> void:
	var d := int(e.is_action_pressed("ui_down", true)) - int(e.is_action_pressed("ui_up", true))
	if d == 0: return
	var was := scroll_vertical
	scroll_vertical += d * 90
	if scroll_vertical != was: accept_event()     # at either end the focus moves on


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventScreenTouch and e.index == 0:
		var p: Vector2 = e.position
		if e.pressed:
			if get_global_rect().has_point(p) and not get_v_scroll_bar().get_global_rect().has_point(p):
				_from = p
				_start = Vector2(scroll_horizontal, scroll_vertical)
				_moved = false
				_speed = 0.0
		else:
			if _moved:
				_release_buttons(self)
			_from = Vector2.INF
	elif e is InputEventScreenDrag and e.index == 0 and _from != Vector2.INF:
		var d: Vector2 = e.position - _from
		if not _moved and absf(d.y) > 14.0:
			_moved = true
		if _moved:
			scroll_vertical = int(_start.y - d.y)
			_speed = -e.velocity.y
			get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if Controls.device == Controls.PAD and is_visible_in_tree():
		var push := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
		if absf(push) > 0.25: scroll_vertical += int(push * 1100.0 * dt)
	if _from == Vector2.INF and absf(_speed) > 20.0:
		scroll_vertical += int(_speed * dt)
		_speed *= exp(-dt * 4.5)


## Buttons under a finger that turned into a drag must not fire.
func _release_buttons(n: Node) -> void:
	for c in n.get_children():
		if c is BaseButton and (c as BaseButton).is_pressed() and not (c as BaseButton).toggle_mode:
			var was: bool = c.disabled
			c.disabled = true
			c.set_deferred("disabled", was)
		_release_buttons(c)
