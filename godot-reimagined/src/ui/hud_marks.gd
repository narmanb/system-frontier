class_name HudMarks
extends Control
## Everything the interface pins to the world: objective brackets, edge arrows, name tags,
## health bars, damage direction, progress bars and rising numbers.

const PAPER := Color("#fff8e6")
const NIGHT := Color("#14152e")
const HOT := Color("#ff4a3c")
const GOLD := Color("#ffd23f")

var view: FlightView
var sim: SectorSim
var safe := Rect2()
var _t := 0.0
var _floats: Array = []             ## [text, pos, color, age, size]
var _hits: Array = []               ## [angle, age, strength]
var _lock := {}                     ## smoothed bracket: pos, r
var _seen := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Look._fonts()


func rise(text: String, pos: Vector2, color := PAPER, size_ := 26) -> void:
	for f in _floats:
		if f[1].distance_to(pos) < 40.0 and f[3] < 0.35:
			pos += Vector2(0, -34)
	_floats.append([text, pos, color, 0.0, size_])
	if _floats.size() > 14:
		_floats.pop_front()


func struck(from: Vector2, strength: float) -> void:
	_hits.append([sim.to(sim.player.pos, from).angle(), 0.0, clampf(strength / 12.0, 0.35, 1.0)])
	if _hits.size() > 6:
		_hits.pop_front()


func _process(dt: float) -> void:
	if view and view.held:
		return
	_t += dt
	for f in _floats: f[3] += dt
	for h in _hits: h[1] += dt
	_floats = _floats.filter(func(f): return f[3] < 1.15)
	_hits = _hits.filter(func(h): return h[1] < 0.8)
	queue_redraw()


# ------------------------------------------------------------------ geometry

func _scale() -> float:
	return size.y / (Stage.VIEW_H * view.zoom * Space.PX)


## Where a sector point would sit on a flat sheet; safe for points behind the camera.
func _flat(p: Vector2) -> Vector2:
	var d := sim.to(view.focus_w, p)
	return size * 0.5 + Vector2(d.x, d.y * 0.875) * _scale()


func _inside(p: Vector2, margin := 0.0) -> bool:
	return Rect2(Vector2(0, 62), size - Vector2(0, 62)).grow(margin).has_point(p)


## Edge arrows ride an ellipse so they never hide under the windows in the corners.
func _rim(p: Vector2) -> Vector2:
	var c := Vector2(safe.get_center().x, 62 + (size.y - 62) * 0.5)
	var d := p - c
	var a := safe.size.x * 0.415
	var b := (size.y - 62) * 0.40
	if d.length() < 1.0:
		return c
	return c + d / sqrt(d.x * d.x / (a * a) + d.y * d.y / (b * b))


func _text(at: Vector2, text: String, fs: int, c: Color, centre := true, strong := true) -> void:
	var f := Look.bold if strong else Look.regular
	if centre:
		at.x -= f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
	draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(NIGHT, c.a * 0.92))
	draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


## A caption on a small raised tag, readable over anything.
func _tag(at: Vector2, text: String, icon := "", c := Look.FACE, ink := Look.INK) -> void:
	const FS := 19
	var w := Look.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x + 16.0
	if icon != "": w += 26.0
	var r := Rect2(at - Vector2(w * 0.5, 0), Vector2(w, 28))
	r.position = r.position.clamp(Vector2(safe.position.x + 4, 66), Vector2(safe.end.x - w - 4, size.y - 34)).round()
	draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0.02, 0.02, 0.08, 0.35))
	draw_rect(r, BevelBox.DARK)
	draw_rect(r.grow(-1.5), BevelBox.LIGHT)
	draw_rect(Rect2(r.position + Vector2(3, 3), r.size - Vector2(4.5, 4.5)), c)
	var x := r.position.x + 8
	if icon != "":
		draw_texture_rect(Look.icon(icon), Rect2(x - 3, r.position.y + 2, 24, 24), false)
		x += 24
	draw_string(Look.bold, Vector2(x, r.position.y + 20.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FS, ink)


func _bar(c: Vector2, w: float, v: float, fill: Color, h := 9.0) -> void:
	var r := Rect2(c - Vector2(w * 0.5, 0), Vector2(w, h)).grow(1.0)
	draw_rect(r.grow(1.5), Color(NIGHT, 0.9))
	draw_rect(r, Color("#e9e3d2"))
	var n := maxi(3, int(w / 9.0))
	var bw := (w - (n - 1) * 1.5) / n
	for i in n:
		var lit := clampf(v * n - i, 0.0, 1.0)
		if lit > 0.05:
			draw_rect(Rect2(r.position.x + 1 + i * (bw + 1.5), r.position.y + 1, bw * lit, h), fill)


func _arrow(at: Vector2, a: float, s: float, c: Color) -> void:
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	var shape := PackedVector2Array([at + d * s, at - d * s * 0.55 + n * s * 0.86, at - d * s * 0.22, at - d * s * 0.55 - n * s * 0.86])
	var big := PackedVector2Array()
	for p in shape: big.append(at + (p - at) * 1.0 + (p - at).normalized() * 3.6)
	draw_colored_polygon(big, Color(NIGHT, c.a * 0.9))
	draw_colored_polygon(PackedVector2Array([shape[0], shape[1], shape[2]]), c)
	draw_colored_polygon(PackedVector2Array([shape[0], shape[2], shape[3]]), c.darkened(0.16))


func _bracket(c: Vector2, r: float, color: Color, w := 4.0) -> void:
	var l := maxf(12.0, r * 0.45)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var p := c + Vector2(sx, sy) * r
			for pass_ in 2:
				var col := Color(NIGHT, 0.75) if pass_ == 0 else color
				var g := 2.0 if pass_ == 0 else 0.0
				draw_rect(Rect2(Vector2(minf(p.x, p.x - sx * l), p.y - w * 0.5), Vector2(l, w)).grow(g), col)
				draw_rect(Rect2(Vector2(p.x - w * 0.5, minf(p.y, p.y - sy * l)), Vector2(w, l)).grow(g), col)


static func far_text(px: float) -> String:
	return "%d km" % roundi(px / 10.0)


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	if view == null or sim == null or sim.player == null or view.cam == null or view.intro < 0.7:
		return
	_draw_ships()
	_draw_files()
	_draw_tasks()
	_draw_goal()
	_draw_pilot()
	for f in _floats:
		var k: float = f[3] / 1.15
		var p := view.screen_of(f[1], 0.6) + Vector2(0, -46.0 - 54.0 * (1.0 - pow(1.0 - k, 2.0)))
		var pop := 1.0 + 0.35 * maxf(0.0, 1.0 - k * 7.0)
		_text(p, f[0], int(f[4] * pop), Color(f[2], 1.0 - smoothstep(0.65, 1.0, k)))


func _draw_ships() -> void:
	var names := bool(Options.get_v("names"))
	var p := sim.player
	for s in sim.ships:
		if s.mind == "clip" or s.boss in ["blot", "crane", "shredder"]:
			continue
		var at := _flat(s.pos)
		var foe := PilotAI.is_hostile(sim, s)
		var far := sim.dist(s.pos, p.pos)
		if _inside(at, -6.0):
			at = view.screen_of(s.pos, 0.2)
			var r := s.r * _scale() * 1.25
			var hurt := s.hull < s.max_hull - 0.5
			var tint := HOT if foe else (Color("#7fe08a") if s.mind == "escort" or s.team == p.team or sim.relation(s.team) >= 25.0 else PAPER)
			if s.team == "Registry": tint = Color("#8ab8ff")
			if hurt or s.champion or s.mind == "courier":
				_bar(at + Vector2(0, r + 9), 58.0 if not s.champion else 96.0, s.health(), Color("#d63d2e") if foe else Color("#2f9a55"))
			if names and far < 720.0:
				_text(at + Vector2(0, r + (40 if hurt or s.champion or s.mind == "courier" else 24)), s.name, 18, Color(tint, 0.95))
			if s.cargo:
				draw_texture_rect(Look.icon("file"), Rect2(at + Vector2(-14, -r - 36 - 3.0 * sin(_t * 6.0)), Vector2(28, 28)), false)
			if s.beam_state == "charging" and fposmod(_t, 0.16) < 0.09:
				_text(at + Vector2(0, -r - 12), "!", 34, GOLD)
			if s.stun > 0.0:
				draw_texture_rect(Look.icon("bolt"), Rect2(at + Vector2(-13, -r - 34), Vector2(26, 26)), false)
		elif foe and far < 1500.0 * p.radar:
			var near := 1.0 - clampf((far - 300.0) / 1100.0, 0.0, 1.0)
			_arrow(_rim(at), (at - size * 0.5).angle(), 11.0 + 8.0 * near, Color(HOT, 0.55 + 0.45 * near))


func _draw_files() -> void:
	if sim.kind in ["race", "boss", "duel"]:
		return
	var list: Array = []
	for f in sim.files:
		if f.carrier == null and not _inside(_flat(f.pos), 10.0):
			list.append([sim.dist(f.pos, sim.player.pos), f])
	list.sort_custom(func(a, b): return a[0] < b[0])
	var all: bool = sim.player.modules.get("scanner", "") == "long"
	for i in mini(list.size(), 99 if all else 3):
		var f: LooseFile = list[i][1]
		var at := _flat(f.pos)
		var q := _rim(at)
		var a := (at - size * 0.5).angle()
		_arrow(q, a, 10.0, Color("#ff7ab8") if f.blotted else PAPER)
		var o := q - Vector2.from_angle(a) * 27.0
		draw_texture_rect(Look.icon("blot" if f.blotted else "file"), Rect2(o - Vector2(12, 12), Vector2(24, 24)), false, Color(1, 1, 1, 0.92))


## Mini progress windows over whatever is being worked on.
func _draw_tasks() -> void:
	for m in sim.markers:
		if m.done or m.need <= 0.0 or not m.kind in ["relay", "signal"]:
			continue
		if m.progress <= 0.01 or (m.hidden and not m.active):
			continue
		var at := view.screen_of(m.pos, 0.4) + Vector2(0, -84)
		var w := 168.0
		var r := Rect2(at - Vector2(w * 0.5, 44), Vector2(w, 50)).abs()
		draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color(0.02, 0.02, 0.08, 0.35))
		draw_rect(r, BevelBox.DARK)
		draw_rect(r.grow(-1.5), BevelBox.LIGHT)
		draw_rect(r.grow(-3.0), Look.FACE)
		draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(w - 6, 20)), Look.NAVY)
		var what := ("Stitching " + m.label) if m.kind == "relay" else "Resolving..."
		draw_string(Look.bold, r.position + Vector2(8, 18.5), what, HORIZONTAL_ALIGNMENT_LEFT, w - 14, 16, Color.WHITE)
		_bar(r.position + Vector2(w * 0.5, 30), w - 20, m.progress / m.need, Look.PICK, 11.0)


func _draw_goal() -> void:
	if sim.mission == null or sim.leaving > 0.0 or sim.over:
		return
	var t: Dictionary = sim.mission.target()
	if t.is_empty():
		_lock.clear()
		return
	var pos: Vector2 = t["pos"]
	var far := sim.dist(pos, sim.player.pos)
	var at := _flat(pos)
	var pulse := 0.5 + 0.5 * sin(_t * 5.0)
	var label := str(t.get("label", ""))
	var c := GOLD.lerp(Color.WHITE, pulse * 0.35)
	if _inside(at, -14.0):
		var on := view.screen_of(pos)
		var r := clampf(float(t.get("r", 40.0)) * _scale(), 22.0, 92.0)
		if t.get("ship"):
			var s: Craft = t["ship"]
			r = clampf(s.r * _scale() * 1.7, 26.0, 120.0)
		elif float(t.get("r", 40.0)) >= 60.0:
			r = clampf(float(t["r"]) * _scale() * 0.95, 40.0, 110.0)
		r += pulse * 4.0
		if _lock.is_empty(): _lock = {"r": r * 2.2}
		_lock["r"] = lerpf(_lock["r"], r, 0.18)
		_bracket(on, _lock["r"], c)
		if far > 150.0 and label != "":
			_tag(on + Vector2(0, float(_lock["r"]) + 10), label)
	else:
		_lock.clear()
		var q := _rim(at)
		var a := (at - size * 0.5).angle()
		_arrow(q, a, 21.0 + 3.0 * pulse, c)
		var o := q - Vector2.from_angle(a) * 46.0
		_tag(o - Vector2(0, 14), far_text(far), {"Fold gate": "gate", "Master Disk": "disk", "Black hole": "hole", "Loose file": "file", "Escape pod": "person", "Signature": "lens"}.get(label, "target"))
	if t.has("next"):
		var n: Vector2 = t["next"]
		var fn := _flat(n)
		if not _inside(fn, 0.0):
			_arrow(_rim(fn), (fn - size * 0.5).angle(), 12.0, Color("#ffffff", 0.6))


func _draw_pilot() -> void:
	var p := sim.player
	if p.dead:
		return
	var at := view.screen_of(view.player_at(), 0.1)
	for h in _hits:
		var k: float = 1.0 - h[1] / 0.8
		var a: float = h[0]
		var q := at + Vector2.from_angle(a) * (74.0 + 10.0 * (1.0 - k))
		var n := Vector2.from_angle(a + PI * 0.5)
		var d := Vector2.from_angle(a)
		var w := 20.0 + 26.0 * float(h[2])
		draw_colored_polygon(PackedVector2Array([q + n * w - d * 9.0, q + d * 5.0, q - n * w - d * 9.0, q - d * 8.0]), Color(HOT, k * 0.9))
	if p.jammed:
		var on := fposmod(_t, 0.4) < 0.26
		_bar(at + Vector2(0, 40), 66, p.heat / 100.0, Color("#ff5a2e") if on else Color("#ffb52e"))
		_text(at + Vector2(0, 70), "VENTING", 20, Color("#ffb52e") if on else PAPER)
	elif p.heat > 58.0:
		_bar(at + Vector2(0, 40), 66, p.heat / 100.0, Color("#e8861c") if p.heat < 84.0 else Color("#e0402c"))
	if p.fuel <= 0.0 and fposmod(_t, 1.0) < 0.6:
		_text(at + Vector2(0, 92), "OUT OF FUEL", 20, GOLD)
	var sp := p.vel.length()
	if sp > 90.0:                                      # where the ship is really going
		var w := Vector2(p.vel.x, p.vel.y * Controls.TILT).normalized()
		var off := absf(angle_difference(p.a, p.vel.angle()))
		_arrow(at + w * 84.0, w.angle(), 9.0, Color("#ffffff", clampf(0.25 + off * 0.5, 0.0, 0.9)))
	if absf(p.spin) > 2.0 and Controls.thrusters():
		var way := -signf(p.spin)
		if fposmod(_t, 0.3) < 0.2:
			for i in 2: _arrow(at + Vector2(way * (104.0 + i * 24.0), 0), 0.0 if way > 0.0 else PI, 15.0, GOLD)
	if p.stun > 0.0:
		draw_texture_rect(Look.icon("bolt"), Rect2(at + Vector2(-16, -70), Vector2(32, 32)), false)
