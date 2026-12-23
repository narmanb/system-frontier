class_name TouchPad
extends Control
## On-screen flight controls: a floating stick under the left thumb and three chiselled
## buttons under the right one. Any finger order works, and a thumb can roll between buttons.

var sim: SectorSim
var safe := Rect2()                     ## area clear of camera holes and rounded corners
var blocked: Array[Control] = []        ## interface parts that keep their own touches
var enabled := true

var _roles := {}                        ## finger index -> "stick" | "fire" | "thrust" | "both" | "dart" | "fold"
var _base := Vector2.ZERO
var _thumb := Vector2.ZERO
var _glow := {"thrust": 0.0, "fire": 0.0, "dart": 0.0, "fold": 0.0}
var _boxes := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for k in ["up", "down"]:
		_boxes[k] = BevelBox.make(BevelBox.RAISED if k == "up" else BevelBox.PRESSED)
		(_boxes[k] as BevelBox).w = 3.0
	_boxes["well"] = BevelBox.make(BevelBox.SUNKEN, Color("#b8b3a7"))
	(_boxes["well"] as BevelBox).w = 3.0


func _s() -> float:
	return float(Options.get_v("touch_scale"))


func _lefty() -> bool:
	return bool(Options.get_v("lefty"))


func _side(x: float) -> float:
	return safe.position.x + safe.end.x - x if _lefty() else x


func spots() -> Dictionary:
	var s := _s()
	var r := safe.end
	var out := {
		"fire": Rect2(Vector2(_side(r.x - 112 * s), r.y - 116 * s) - Vector2(80, 80) * s, Vector2(160, 160) * s),
		"dart": Rect2(Vector2(_side(r.x - 278 * s), r.y - 88 * s) - Vector2(58, 58) * s, Vector2(116, 116) * s),
		"fold": Rect2(Vector2(_side(r.x - 90 * s), r.y - 282 * s) - Vector2(58, 58) * s, Vector2(116, 116) * s)}
	if Controls.thrusters():
		out["thrust"] = Rect2(Vector2(_side(r.x - 282 * s), r.y - 116 * s) - Vector2(80, 80) * s, Vector2(160, 160) * s)
		out["dart"].position = Vector2(_side(r.x - 226 * s), r.y - 282 * s) - Vector2(58, 58) * s
	return out


func _home() -> Vector2:
	return Vector2(_side(safe.position.x + 160 * _s()), safe.end.y - 150 * _s())


func _reach() -> float:
	return 92.0 * _s()


func release() -> void:
	_roles.clear()
	Controls.touch["aim"] = Vector2.ZERO
	for k in ["thrust", "fire", "dart", "fold"]:
		Controls.touch[k] = false


func _input(e: InputEvent) -> void:
	if not enabled or not is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		var p := (make_input_local(e) as InputEventScreenTouch).position
		if e.pressed:
			for c in blocked:
				if c.is_visible_in_tree() and c.get_global_rect().grow(4).has_point(p):
					return
			_press(e.index, p)
		else:
			if _roles.get(e.index, "") == "stick":
				Controls.touch["aim"] = Vector2.ZERO
			_roles.erase(e.index)
		_apply()
	elif e is InputEventScreenDrag and _roles.has(e.index):
		var p := (make_input_local(e) as InputEventScreenDrag).position
		if _roles[e.index] == "stick":
			_push(p)
		else:
			var near := _nearest(p)
			if near != "" and near != _roles[e.index]:
				_roles[e.index] = near
				_apply()


func _press(i: int, p: Vector2) -> void:
	var near := _nearest(p)
	if near != "":
		_roles[i] = near
		for k in (["thrust", "fire"] if near == "both" else [near]): _glow[k] = 1.0
		return
	var left := p.x < size.x * 0.5
	if left != _lefty():
		for k in _roles.values():
			if k == "stick":
				return
		_roles[i] = "stick"
		var m := _reach() + 14.0
		_base = p.clamp(safe.position + Vector2(m, m), safe.end - Vector2(m, m)) if str(Options.get_v("stick")) == "float" else _home()
		_push(p)


func _nearest(p: Vector2) -> String:
	var best := ""
	var low := 64.0 * _s()
	var all := spots()
	if all.has("thrust") and _seam(all).has_point(p):
		return "both"
	for k in all:
		var r: Rect2 = all[k]
		var d := p.distance_to(p.clamp(r.position, r.end))
		if d < low:
			low = d
			best = k
	return best


## Between THRUST and FIRE one thumb holds both.
func _seam(all: Dictionary) -> Rect2:
	var a: Rect2 = all["thrust"]
	var b: Rect2 = all["fire"]
	var x := (a.get_center().x + b.get_center().x) * 0.5
	var w := 40.0 * _s()
	return Rect2(x - w, a.position.y - 20.0, w * 2.0, a.size.y + 60.0)


func _push(p: Vector2) -> void:
	var d := p - _base
	var reach := _reach()
	if d.length() > reach * 1.35 and str(Options.get_v("stick")) == "float":
		_base = p - d.normalized() * reach * 1.35      # the base follows a thumb that runs off
		d = p - _base
	_thumb = d.limit_length(reach)
	Controls.touch["aim"] = d / reach if d.length() < reach else d.normalized()


func _apply() -> void:
	for k in ["thrust", "fire", "dart", "fold"]:
		Controls.touch[k] = k in _roles.values() or k in ["thrust", "fire"] and "both" in _roles.values()


func _process(dt: float) -> void:
	for k in _glow:
		_glow[k] = maxf(0.0, _glow[k] - dt * 4.0)
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	var a := float(Options.get_v("touch_alpha"))
	var ci := get_canvas_item()
	var s := _s()
	var held := "stick" in _roles.values()
	var c := _base if held else _home()
	var half := (_reach() + 16.0)
	var real := Controls.thrusters()
	var tall := half * 0.62 if real else half          # a lever that only goes left and right
	var well: BevelBox = _boxes["well"]
	well.alpha = a * (0.62 if held else 0.30)
	well.draw(ci, Rect2(c - Vector2(half, tall), Vector2(half, tall) * 2.0))
	for i in ([0, 2] if real else [0, 1, 2, 3]):                                        # chiselled direction marks
		var d := Vector2.from_angle(i * PI * 0.5)
		var o := c + d * (half - 20.0 * s)
		var n := d.orthogonal() * 9.0 * s
		draw_colored_polygon(PackedVector2Array([o + d * 9.0 * s, o + n, o - n]), Color(0.15, 0.14, 0.2, a * (0.7 if held else 0.4)))
	if held and not real:                              # inside this ring the ship only turns
		draw_arc(c, _reach() * 0.52, 0, TAU, 40, Color(0.12, 0.16, 0.42, a * 0.5), 2.0)
	var knob := 38.0 * s
	var up: BevelBox = _boxes["up"]
	up.alpha = a * (1.0 if held else 0.55)
	up.face = Look.FACE.lightened(0.12) if held else Look.FACE
	var at := c + ((Vector2(_thumb.x, 0) if real else _thumb) if held else Vector2.ZERO)
	up.draw(ci, Rect2(at - Vector2(knob, knob), Vector2(knob, knob) * 2.0))
	draw_texture_rect(Look.icon("ship"), Rect2(at - Vector2(26, 26) * s, Vector2(52, 52) * s), false, Color(1, 1, 1, a * (1.0 if held else 0.6)))
	var all := spots()
	for k in all:
		_button(ci, k, all[k], a, s)
	if real:                                           # the clasp that joins THRUST and FIRE
		var z := _seam(all)
		var on: BevelBox = _boxes["down" if "both" in _roles.values() else "up"]
		on.alpha = a
		on.face = Look.FACE
		on.draw(ci, Rect2(z.get_center() - Vector2(17, 22) * s, Vector2(34, 44) * s))
		draw_texture_rect(Look.icon("burst"), Rect2(z.get_center() - Vector2(12, 12) * s, Vector2(24, 24) * s), false, Color(1, 1, 1, a))


func _button(ci: RID, k: String, r: Rect2, a: float, s: float) -> void:
	var p := sim.player
	var down := bool(Controls.touch[k])
	var b: BevelBox = _boxes["down" if down else "up"]
	b.alpha = a
	b.face = Look.FACE.lightened(0.18 * _glow[k])
	b.draw(ci, r)
	var inner := r.grow(-7.0 * s)
	var off := Vector2(3, 3) if down else Vector2.ZERO
	var dim := 1.0
	match k:
		"fire":
			var hot := p.heat / 100.0
			if hot > 0.02:
				var h := inner.size.y * hot
				draw_rect(Rect2(inner.position.x, inner.end.y - h, inner.size.x, h), Color(0.86, 0.26, 0.16, a * 0.55) if p.jammed else Color(0.95, 0.60, 0.12, a * 0.45))
			dim = 0.5 if p.jammed else 1.0
		"fold":
			var full := SectorSim.FOLD_COOLDOWN * float(sim.perks.get("fold", 1.0))
			var w := clampf(p.fold_cd / full, 0.0, 1.0)
			if w > 0.01:
				draw_rect(Rect2(inner.position, Vector2(inner.size.x, inner.size.y * w)), Color(0.10, 0.12, 0.30, a * 0.42))
			dim = 0.55 if w > 0.01 or p.fuel < 2.0 else 1.0
		"thrust": dim = 1.0 if p.fuel > 0.0 else 0.45
		"dart":
			dim = 1.0 if int(sim.wallet["missiles"]) > 0 else 0.4
	var name: String = {"thrust": "ship", "fire": "gun", "dart": "dart", "fold": "fold"}[k]
	if k == "dart" and p.modules.get("secondary", "") == "emp":
		name = "bolt"
	var side := r.size.x * 0.52
	draw_texture_rect(Look.icon(name), Rect2(r.get_center() - Vector2(side, side) * 0.5 + off - Vector2(0, 10 * s), Vector2(side, side)), false, Color(1, 1, 1, a * dim))
	Look._fonts()
	var fs := int(20 * s)
	var text: String = {"thrust": "THRUST", "fire": "FIRE", "dart": "DART", "fold": "FOLD"}[k]
	if k == "fire" and p.jammed: text = "HOT!"
	var tw := Look.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(Look.bold, Vector2(r.get_center().x - tw * 0.5, r.end.y - 13.0 * s) + off, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.12, 0.11, 0.15, a))
	if k == "dart":
		var n := str(sim.wallet["missiles"])
		var bw := maxf(34.0, 14.0 * n.length() + 16.0) * s
		var tag := Rect2(r.end.x - bw - 2, r.position.y - 6, bw, 32 * s)
		draw_rect(tag, Color(0.09, 0.14, 0.42, a))
		draw_string(Look.bold, Vector2(tag.position.x, tag.end.y - 8 * s), n, HORIZONTAL_ALIGNMENT_CENTER, bw, int(21 * s), Color(1, 1, 1, a))
