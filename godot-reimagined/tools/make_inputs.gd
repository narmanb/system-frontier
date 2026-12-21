extends SceneTree
## Writes the input map into project.godot so it stays editable in the Project Settings.
##   godot --headless --path . --script res://tools/make_inputs.gd

func _key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.device = -1
	return e

func _btn(b: int) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.device = -1
	return e

func _axis(a: int, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	e.device = -1
	return e

func _init() -> void:
	var map := {
		"thrust": [_key(KEY_W), _key(KEY_UP), _btn(JOY_BUTTON_DPAD_UP)],
		"turn_left": [_key(KEY_A), _key(KEY_LEFT), _btn(JOY_BUTTON_DPAD_LEFT)],
		"turn_right": [_key(KEY_D), _key(KEY_RIGHT), _btn(JOY_BUTTON_DPAD_RIGHT)],
		"fire": [_key(KEY_SPACE), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0), _btn(JOY_BUTTON_A), _btn(JOY_BUTTON_RIGHT_SHOULDER)],
		"dart": [_key(KEY_X), _key(KEY_SHIFT), _btn(JOY_BUTTON_X), _btn(JOY_BUTTON_LEFT_SHOULDER)],
		"fold": [_key(KEY_C), _key(KEY_F), _btn(JOY_BUTTON_B), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)],
		"navigator": [_key(KEY_Q), _btn(JOY_BUTTON_Y)],
		"pause": [_key(KEY_ESCAPE), _key(KEY_P), _btn(JOY_BUTTON_START)],
		"orders": [_key(KEY_TAB), _btn(JOY_BUTTON_BACK)],
		"aim_left": [_axis(JOY_AXIS_LEFT_X, -1.0)], "aim_right": [_axis(JOY_AXIS_LEFT_X, 1.0)],
		"aim_up": [_axis(JOY_AXIS_LEFT_Y, -1.0)], "aim_down": [_axis(JOY_AXIS_LEFT_Y, 1.0)],
		"tab_prev": [_btn(JOY_BUTTON_LEFT_SHOULDER), _key(KEY_PAGEUP)], "tab_next": [_btn(JOY_BUTTON_RIGHT_SHOULDER), _key(KEY_PAGEDOWN)],
		"tinker": [_key(KEY_T), _btn(JOY_BUTTON_RIGHT_STICK)],
		"mute": [_key(KEY_M)], "fullscreen": [_key(KEY_F11)]}
	for a in map:
		ProjectSettings.set_setting("input/" + a, {"deadzone": 0.12 if a.begins_with("aim") else 0.4, "events": map[a]})
	ProjectSettings.set_setting("autoload/Sound", "*res://src/core/sound.gd")
	ProjectSettings.set_setting("autoload/Options", "*res://src/core/options.gd")
	ProjectSettings.set_setting("autoload/Controls", "*res://src/core/controls.gd")
	print("saved: ", error_string(ProjectSettings.save()))
	quit()
