class_name Curtain
extends CanvasLayer
## A pleated paper screen that closes over the view while the scene behind it changes.
## Anything added to `root` (the loading window) sits in front of the paper.

var root: Control
var _sheet: ColorRect
var _mat: ShaderMaterial
var _tween: Tween
var shut := 0.0: set = set_shut


func _init() -> void:
	layer = 50


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sheet = ColorRect.new()
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/fold_wipe.gdshader")
	_mat.set_shader_parameter("grain", Skins.grain())
	_sheet.material = _mat
	add_child(_sheet)
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Look.theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(root)
	get_viewport().size_changed.connect(_fit)
	_fit()
	set_shut(shut)


func _fit() -> void:
	_mat.set_shader_parameter("canvas", get_viewport().get_visible_rect().size)


func set_shut(v: float) -> void:
	shut = v
	if _sheet:
		_mat.set_shader_parameter("shut", v)
		_sheet.visible = v > 0.0
		_sheet.mouse_filter = Control.MOUSE_FILTER_STOP if v > 0.0 else Control.MOUSE_FILTER_IGNORE


func draw_shut(time := 0.42) -> void:
	await _move(1.0, time)


func draw_open(time := 0.55) -> void:
	await _move(0.0, time)


func _move(to: float, time: float) -> void:
	if _tween: _tween.kill()
	if is_equal_approx(shut, to):
		set_shut(to)
		return
	Sound.play("fold", 0.55, 0.8 if to > 0.5 else 0.95)
	_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(self, "shut", to, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await _tween.finished
