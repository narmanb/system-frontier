class_name Radar
extends Control
## The sector chart, centred on the pilot. The sheet wraps, so the chart wraps with it.

var view: FlightView
var chart: Texture2D
var _t := 0.0
var _w := 0.0
var _z := 1.0                           ## blips grow with the window


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(dt: float) -> void:
	_t += dt
	_w -= dt
	if _w <= 0.0:                       # 20 redraws a second are plenty for a map
		_w = 0.05
		queue_redraw()


func _at(p: Vector2) -> Vector2:
	var sim := view.sim
	return size * 0.5 + sim.to(view.focus_w, p) * (size.x / sim.size.x)


func _blip(p: Vector2, r: float, c: Color, shape := 0) -> void:
	p = p.clamp(Vector2(4, 4), size - Vector2(4, 4))
	r *= _z
	var dark := Color(0.03, 0.04, 0.12, 0.9)
	match shape:
		0:
			draw_rect(Rect2(p - Vector2(r + 1.5, r + 1.5), Vector2(r + 1.5, r + 1.5) * 2.0), dark)
			draw_rect(Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), c)
		1:
			draw_circle(p, r + 1.5, dark)
			draw_circle(p, r, c)
		2:
			draw_arc(p, r + 1.0, 0, TAU, 18, dark, 4.0)
			draw_arc(p, r + 1.0, 0, TAU, 18, c, 2.0)


## The large chart has room for names.
func _name(at: Vector2, text: String, c: Color, lift := 0.0) -> void:
	Look._fonts()
	var w := Look.regular.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var o := Vector2(clampf(at.x - w * 0.5, 3.0, size.x - w - 3.0), clampf(at.y + 21.0 + lift, 16.0, size.y - 5.0))
	draw_string_outline(Look.regular, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0.03, 0.04, 0.12, 0.9))
	draw_string(Look.regular, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c.lightened(0.25))


func _draw() -> void:
	if view == null or view.sim == null or view.sim.player == null:
		return
	var sim := view.sim
	var k := size.x / sim.size.x
	_z = clampf(size.x / 260.0, 1.0, 1.9)
	var sheet := sim.size * k
	var o := size * 0.5 - view.focus_w * k
	o = Vector2(fposmod(o.x, sheet.x), fposmod(o.y, sheet.y))
	for ix in [-1, 0]:
		for iy in [-1, 0]:
			if chart:
				draw_texture_rect(chart, Rect2(o + Vector2(ix, iy) * sheet, sheet), false)
	# what the camera sees
	var seen := get_viewport_rect().size
	var vh := Stage.VIEW_H * view.zoom * Space.PX
	var box := Vector2(vh * seen.x / seen.y, vh / 0.875) * k
	draw_rect(Rect2(size * 0.5 - box * 0.5, box), Color(1, 1, 1, 0.45), false, 1.0)
	var p := sim.player
	var blink := fposmod(_t, 0.7) < 0.42
	var reach := 1250.0 * p.radar
	for h in sim.hazards:                                 # solid things, faint: enough to plan a line
		if h.kind in ["rock", "bumper"]:
			var c := Color("#ffd23f", 0.7) if h.kind == "bumper" else Color("#cfd6ea", 0.6)
			draw_circle(_at(h.pos).clamp(Vector2(2, 2), size - Vector2(2, 2)), maxf(1.0, h.r * k), c)
	for h in sim.hazards:
		if not h.kind in ["rock", "bumper"] and sim.dist(h.pos, p.pos) < reach:
			_blip(_at(h.pos), 1.8, Color("#c07bff") if h.kind == "cloud" else Color("#ff8a5a"), 1)
	for c in sim.pickups:
		if c.kind == "disk":
			_blip(_at(c.pos), 5.0, Color("#ffd23f"), 0)
		elif c.kind == "fuel" and sim.dist(c.pos, p.pos) < reach:
			_blip(_at(c.pos), 1.6, Color("#5cc4ff"), 1)
	for f in sim.files:
		if f.carrier == null:
			_blip(_at(f.pos), 2.6, Color("#ff5fa8") if f.blotted else Color("#fff4d0"), 0)
	for m in sim.markers:
		if m.done and m.kind != "block":
			continue
		match m.kind:
			"signal": _blip(_at(m.pos + (m.vel if m.hidden else Vector2.ZERO)), 5.0 if m.hidden else 4.0, Color("#8ff0dc"), 2 if m.hidden else 0)
			"ring": _blip(_at(m.pos), 4.5 if m.active else 2.6, Color("#ffd23f") if m.active else Color("#e0483a"), 2)
			"cache", "lost", "vendor", "quarantine":
				if sim.dist(m.pos, p.pos) < reach: _blip(_at(m.pos), 2.6, Color("#6fdcc0"), 0)
			"hole": _blip(_at(m.pos), 5.0, Color("#ff9a6a"), 2)
			"block": _blip(_at(m.pos), 3.5 if m.active or m.done else 2.6, Color("#ffd23f") if m.active else (Color("#7fd89a") if m.done else Color("#c8d4f0")), 0)
			_: _blip(_at(m.pos), 3.8, Color("#ffd23f"), 0)
	for s in sim.ships:
		var far := sim.dist(s.pos, p.pos)
		if s.boss == "" and far > reach and not s.cargo:
			continue
		var foe := PilotAI.is_hostile(sim, s)
		var c := Color("#ff4a3c") if foe else (Color("#7fe08a") if s.team == p.team or sim.relation(s.team) >= 25.0 else Color("#ffffff"))
		if s.team == "Registry": c = Color("#6fa8ff")
		if s.mind == "clip": continue
		_blip(_at(s.pos), 6.0 if s.boss in ["blot", "crane", "shredder"] else (3.4 if foe else 2.6), c, 1)
		if s.cargo and blink:
			_blip(_at(s.pos), 6.0, Color("#fff4d0"), 2)
		if _z > 1.0 and s.boss == "": _name(_at(s.pos), s.name, c)
	if sim.kind != "endless":
		_blip(_at(sim.gate_pos), 5.0, Color("#8ff0ff") if sim.gate_open and blink else Color("#5a86b8"), 2)
	var t: Dictionary = sim.mission.target() if sim.mission else {}
	if not t.is_empty():
		if blink: _blip(_at(t["pos"]), 7.0, Color("#ffd23f"), 2)
		if _z > 1.0: _name(_at(t["pos"]), str(t["label"]), Color("#ffe48a"), 2.0)
	# the pilot: a little arrow
	var c0 := _at(view.player_at())
	var d := p.facing() * _z
	draw_colored_polygon(PackedVector2Array([c0 + d * 9.0, c0 - d * 6.0 + d.orthogonal() * 6.5, c0 - d * 3.0, c0 - d * 6.0 - d.orthogonal() * 6.5]), Color(0.03, 0.04, 0.12))
	draw_colored_polygon(PackedVector2Array([c0 + d * 7.0, c0 - d * 4.5 + d.orthogonal() * 4.6, c0 - d * 2.0, c0 - d * 4.5 - d.orthogonal() * 4.6]), Color.WHITE)
