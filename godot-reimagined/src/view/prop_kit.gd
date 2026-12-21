class_name PropKit
extends RefCounted
## Original pop-up scenery, folded from the same paper as the ships. Every function returns a
## PaperKit standing on y = 0. Colours marked WHITE are tinted per instance by the biome.

const PAPER_WHITE := Color("#f7eedb")
const INKY := Color("#2a2438")


static func _pleat(k: PaperKit, y0: float, y1: float, r0: float, r1: float, n: int, c1: Color, c2: Color, depth := 0.22, spin := 0.0) -> void:
	# Accordion-folded cone: alternating ridge and valley folds.
	for i in n:
		var a0 := spin + TAU * i / n
		var a1 := spin + TAU * (i + 0.5) / n
		var a2 := spin + TAU * (i + 1) / n
		var b0 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
		var b1 := Vector3(cos(a1) * r0 * (1.0 - depth), y0 + 0.02, sin(a1) * r0 * (1.0 - depth))
		var b2 := Vector3(cos(a2) * r0, y0, sin(a2) * r0)
		if r1 <= 0.001:
			var t := Vector3(0, y1, 0)
			k.tri(b0, t, b1, c1)
			k.tri(b1, t, b2, c2)
		else:
			var t0 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var t1 := Vector3(cos(a1) * r1 * (1.0 - depth), y1, sin(a1) * r1 * (1.0 - depth))
			var t2 := Vector3(cos(a2) * r1, y1, sin(a2) * r1)
			k.quad(b0, t0, t1, b1, c1)
			k.quad(b1, t1, t2, b2, c2)


static func _disc(k: PaperKit, c: Vector3, r: float, n: int, col: Color, thick := 0.05, edge := PAPER_WHITE) -> void:
	k.card(PaperKit.ring(c, r, r, n, Vector3.AXIS_Y), thick, col, edge)


static func fir() -> PaperKit:
	var k := PaperKit.new(3)
	k.tube_y(Vector3.ZERO, 0.30, 0.05, 0.05, 5, Color("#7a5236"))
	_pleat(k, 0.22, 0.78, 0.44, 0.0, 7, Color.WHITE, Color(0.86, 0.86, 0.88), 0.30)
	_pleat(k, 0.56, 1.06, 0.33, 0.0, 7, Color.WHITE, Color(0.86, 0.86, 0.88), 0.30, 0.4)
	_pleat(k, 0.86, 1.34, 0.22, 0.0, 6, Color(1.0, 1.0, 1.0), Color(0.90, 0.90, 0.92), 0.30, 0.8)
	return k


## Two interlocking cut-out crowns, the classic pop-up tree.
static func round_tree() -> PaperKit:
	var k := PaperKit.new(4)
	for q in 2:
		k.xf = Transform3D(Basis(Vector3.UP, q * PI * 0.5), Vector3.ZERO)
		var pts := PackedVector3Array()
		var n := 11
		for i in n:
			var t := TAU * i / n + 0.2
			var r := 0.46 * (1.0 + 0.13 * sin(i * 2.4 + q))
			pts.append(Vector3(cos(t) * r, 0.86 + sin(t) * r * 1.05, 0))
		k.poly(pts, Color.WHITE if q == 0 else Color(0.88, 0.88, 0.90))
		k.quad(Vector3(-0.05, 0, 0), Vector3(-0.035, 0.6, 0), Vector3(0.035, 0.6, 0), Vector3(0.05, 0, 0), Color("#8a5c3c"))
	return k


static func tuft() -> PaperKit:
	var k := PaperKit.new(5)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var o := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-o.z, 0, o.x) * 0.045
		k.tri(o * 0.06 - s, o * 0.24 + Vector3(0, 0.34 + 0.10 * sin(i * 2.1), 0), o * 0.06 + s, Color.WHITE if i % 2 == 0 else Color(0.85, 0.87, 0.85))
	return k


static func gear(teeth := 10, r := 0.62, thick := 0.14) -> PaperKit:
	var k := PaperKit.new(6)
	var rim := PackedVector3Array()
	for i in teeth:
		for q in 4:
			var a := TAU * (i + q * 0.25) / teeth
			var rr := r if q < 2 else r * 0.80
			rim.append(Vector3(cos(a) * rr, thick, sin(a) * rr))
	var hole := r * 0.30
	var n := rim.size()
	for i in n:                      # ring of facets around a hub hole
		var j := (i + 1) % n
		var a0 := TAU * float(i) / n
		var a1 := TAU * float(i + 1) / n
		var h0 := Vector3(cos(a0) * hole, thick, sin(a0) * hole)
		var h1 := Vector3(cos(a1) * hole, thick, sin(a1) * hole)
		k.stock = PaperKit.NOCREASE
		k.quad(rim[i], rim[j], h1, h0, Color.WHITE)
		k.stock = PaperKit.PAPER
		var lo := Vector3(0, -thick, 0)
		k.quad(rim[j], rim[i], rim[i] + lo, rim[j] + lo, Color(0.72, 0.70, 0.68))
	for i in 5:                      # printed rivets
		var a := TAU * i / 5.0
		_disc(k, Vector3(cos(a) * r * 0.55, thick + 0.012, sin(a) * r * 0.55), r * 0.07, 6, INKY, 0.0)
	return k


static func gear_stack() -> PaperKit:
	var k := gear(12, 0.70, 0.12)
	k.xf = Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.05, 0.13, 0.02))
	var g := gear(9, 0.44, 0.12)
	k.append_kit(g, Color(0.90, 0.90, 0.94))
	k.xf = Transform3D(Basis(), Vector3(0.05, 0.26, 0.02))
	k.tube_y(Vector3.ZERO, 0.30, 0.09, 0.07, 6, Color(0.80, 0.78, 0.76))
	return k


static func chimney() -> PaperKit:
	var k := PaperKit.new(8)
	k.box(Vector3(0, 0.22, 0), Vector3(0.80, 0.44, 0.62), Color(0.96, 0.95, 0.92))
	k.quad(Vector3(-0.40, 0.44, -0.31), Vector3(0, 0.70, -0.31), Vector3(0, 0.70, 0.31), Vector3(-0.40, 0.44, 0.31), Color.WHITE)
	k.quad(Vector3(0, 0.70, -0.31), Vector3(0.40, 0.44, -0.31), Vector3(0.40, 0.44, 0.31), Vector3(0, 0.70, 0.31), Color(0.86, 0.84, 0.84))
	k.tri(Vector3(-0.40, 0.44, 0.31), Vector3(0, 0.70, 0.31), Vector3(0.40, 0.44, 0.31), Color(0.96, 0.95, 0.92))
	k.tube_y(Vector3(0.20, 0.40, -0.05), 1.10, 0.13, 0.10, 8, PAPER_WHITE)
	k.tube_y(Vector3(0.20, 1.30, -0.05), 0.10, 0.125, 0.125, 8, Color.WHITE)
	for i in 3:
		k.quad(Vector3(-0.28 + i * 0.22, 0.10, 0.315), Vector3(-0.28 + i * 0.22, 0.28, 0.315), Vector3(-0.16 + i * 0.22, 0.28, 0.315), Vector3(-0.16 + i * 0.22, 0.10, 0.315), Color("#f6cf7a"))
	return k


static func punch_tower() -> PaperKit:
	var k := PaperKit.new(9)
	for i in 4:
		k.xf = Transform3D(Basis(Vector3.UP, i * 0.16), Vector3(0, i * 0.34, 0))
		k.box(Vector3(0, 0.16, 0), Vector3(0.62 - i * 0.05, 0.30, 0.44 - i * 0.03), PAPER_WHITE if i % 2 == 0 else Color.WHITE, Color.WHITE)
		for q in 5:
			if (q * 7 + i * 3) % 4 != 0:
				var x := -0.22 + q * 0.105
				k.quad(Vector3(x, 0.08, 0.223 - i * 0.015), Vector3(x, 0.23, 0.223 - i * 0.015), Vector3(x + 0.05, 0.23, 0.223 - i * 0.015), Vector3(x + 0.05, 0.08, 0.223 - i * 0.015), INKY)
	return k


static func die() -> PaperKit:
	var k := PaperKit.new(10)
	k.xf = Transform3D(Basis(Vector3.UP, 0.5), Vector3(0, 0.35, 0))
	k.box(Vector3.ZERO, Vector3(0.7, 0.7, 0.7), PAPER_WHITE, Color.WHITE)
	for p in [Vector2(-0.18, -0.18), Vector2(0.18, -0.18), Vector2(0, 0), Vector2(-0.18, 0.18), Vector2(0.18, 0.18)]:
		_disc(k, Vector3(p.x, 0.358, p.y), 0.062, 7, INKY, 0.0)
	for p in [Vector2(-0.17, 0.16), Vector2(0, 0), Vector2(0.17, -0.16)]:
		k.poly(PaperKit.ring(Vector3(p.x, p.y, 0.357), 0.06, 0.06, 7), INKY)
	return k


static func pawn() -> PaperKit:
	var k := PaperKit.new(12)
	_disc(k, Vector3(0, 0.10, 0), 0.28, 10, Color.WHITE, 0.10)
	_pleat(k, 0.10, 0.72, 0.22, 0.07, 8, Color.WHITE, Color(0.86, 0.85, 0.88), 0.12)
	_disc(k, Vector3(0, 0.76, 0), 0.14, 8, Color(0.92, 0.92, 0.94), 0.05)
	k.ball(Vector3(0, 0.93, 0), 0.17, Color.WHITE)
	return k


static func card_house() -> PaperKit:
	var k := PaperKit.new(13)
	for row in 2:
		for i in 2 - row:
			var x := (i - (1 - row) * 0.5) * 0.52
			var y := row * 0.62
			k.quad(Vector3(x - 0.24, y, -0.22), Vector3(x, y + 0.58, -0.22), Vector3(x, y + 0.58, 0.22), Vector3(x - 0.24, y, 0.22), PAPER_WHITE)
			k.quad(Vector3(x, y + 0.58, -0.22), Vector3(x + 0.24, y, -0.22), Vector3(x + 0.24, y, 0.22), Vector3(x, y + 0.58, 0.22), Color.WHITE)
	k.box(Vector3(0, 0.60, 0), Vector3(0.84, 0.03, 0.46), PAPER_WHITE, Color(0.95, 0.80, 0.80))
	return k


static func book_stack() -> PaperKit:
	var k := PaperKit.new(14)
	var tints := [Color.WHITE, Color(0.78, 0.86, 0.90), Color(0.95, 0.76, 0.66), Color(0.90, 0.88, 0.70)]
	var y := 0.0
	for i in 4:
		var h: float = [0.20, 0.15, 0.22, 0.13][i]
		k.xf = Transform3D(Basis(Vector3.UP, [0.1, -0.25, 0.3, -0.1][i]), Vector3([0.0, 0.05, -0.03, 0.04][i], y, 0))
		_book(k, Vector3(0.92 - i * 0.07, h, 0.64 - i * 0.03), tints[i])
		y += h
	return k


static func _book(k: PaperKit, s: Vector3, cover: Color) -> void:
	var t := 0.028
	k.box(Vector3(0.015, s.y * 0.5, 0), Vector3(s.x - 0.05, s.y - t * 2, s.z - 0.05), PAPER_WHITE)
	k.box(Vector3(0, t * 0.5, 0), Vector3(s.x, t, s.z), cover)
	k.box(Vector3(0, s.y - t * 0.5, 0), Vector3(s.x, t, s.z), cover)
	k.box(Vector3(-s.x * 0.5 + t * 0.5, s.y * 0.5, 0), Vector3(t, s.y, s.z), cover.darkened(0.12))


static func standing_books() -> PaperKit:
	var k := PaperKit.new(15)
	var x := -0.55
	for i in 6:
		var w: float = [0.16, 0.22, 0.13, 0.24, 0.17, 0.15][i]
		var h: float = [0.95, 1.10, 0.85, 1.22, 0.92, 1.04][i]
		var c: Color = [Color.WHITE, Color(0.62, 0.82, 0.82), Color(0.96, 0.72, 0.58), Color(0.94, 0.90, 0.72), Color(0.70, 0.72, 0.86), Color(0.92, 0.84, 0.80)][i]
		var tilt := 0.0 if i < 5 else -0.22
		k.xf = Transform3D(Basis(Vector3(0, 0, 1), tilt), Vector3(x + w * 0.5 + (0.10 if i == 5 else 0.0), 0, 0))
		k.box(Vector3(0, h * 0.5, 0), Vector3(w, h, 0.62), c, PAPER_WHITE)
		k.quad(Vector3(-w * 0.5, h * 0.70, 0.316), Vector3(-w * 0.5, h * 0.80, 0.316), Vector3(w * 0.5, h * 0.80, 0.316), Vector3(w * 0.5, h * 0.70, 0.316), PAPER_WHITE)
		x += w + 0.012
	return k


static func parcel() -> PaperKit:
	var k := PaperKit.new(16)
	k.box(Vector3(0, 0.20, 0), Vector3(0.62, 0.40, 0.46), Color(0.92, 0.80, 0.62), Color(0.98, 0.88, 0.72))
	k.box(Vector3(0, 0.202, 0), Vector3(0.05, 0.41, 0.468), Color("#c2402f"))
	k.box(Vector3(0, 0.202, 0), Vector3(0.628, 0.41, 0.05), Color("#c2402f"))
	k.both(func(): k.blade(Vector3(0.0, 0.41, -0.03), Vector3(0.0, 0.41, 0.03), Vector3(0.18, 0.50, 0.05), 0.02, Color("#d9604c"), Color("#b03525")))
	return k


static func horn() -> PaperKit:
	var k := PaperKit.new(17)
	k.box(Vector3(0, 0.12, 0), Vector3(0.62, 0.24, 0.62), Color(0.62, 0.45, 0.40), Color(0.78, 0.58, 0.48))
	_disc(k, Vector3(0, 0.29, 0), 0.27, 14, INKY, 0.035, INKY)
	_disc(k, Vector3(0, 0.295, 0), 0.09, 8, Color.WHITE, 0.0)
	k.xf = Transform3D(Basis(Vector3(1, 0, 0), 0.75) , Vector3(0, 0.34, -0.18))
	_pleat(k, 0.0, 0.55, 0.05, 0.13, 8, Color.WHITE, Color(0.88, 0.86, 0.88), 0.10)
	_pleat(k, 0.55, 0.95, 0.13, 0.46, 9, Color.WHITE, Color(0.84, 0.82, 0.86), 0.16)
	return k


static func note_standee() -> PaperKit:
	var k := PaperKit.new(18)
	k.quad(Vector3(0.10, 0.18, 0), Vector3(0.10, 1.10, 0), Vector3(0.16, 1.10, 0), Vector3(0.16, 0.18, 0), Color.WHITE)
	k.quad(Vector3(0.62, 0.06, 0), Vector3(0.62, 0.98, 0), Vector3(0.68, 0.98, 0), Vector3(0.68, 0.06, 0), Color.WHITE)
	k.quad(Vector3(0.10, 0.96, 0), Vector3(0.10, 1.14, 0), Vector3(0.68, 1.00, 0), Vector3(0.68, 0.82, 0), Color(0.92, 0.92, 0.94))
	k.poly(PaperKit.ring(Vector3(0.02, 0.18, 0.001), 0.15, 0.115, 9), Color.WHITE)
	k.poly(PaperKit.ring(Vector3(0.54, 0.09, 0.001), 0.15, 0.115, 9), Color.WHITE)
	return k


static func metronome() -> PaperKit:
	var k := PaperKit.new(19)
	k.loft([PaperKit.ring(Vector3(0, 0, 0), 0.40, 0.40, 4, Vector3.AXIS_Y, PI / 4), PaperKit.ring(Vector3(0, 0.98, 0), 0.17, 0.17, 4, Vector3.AXIS_Y, PI / 4)], [Color.WHITE, Color(0.86, 0.84, 0.86)])
	k.poly(PaperKit.ring(Vector3(0, 0.98, 0), 0.17, 0.17, 4, Vector3.AXIS_Y, PI / 4), PAPER_WHITE)
	k.quad(Vector3(-0.02, 0.14, 0.292), Vector3(0.20, 0.92, 0.17), Vector3(0.24, 0.90, 0.17), Vector3(0.03, 0.14, 0.292), INKY)
	return k


static func crumple(seed_value := 21) -> PaperKit:
	var k := PaperKit.new(seed_value)
	k.jitter = 0.10
	k.ball(Vector3(0, 0.30, 0), 0.38, Color.WHITE, 0.24, 1)
	return k


static func torn_sheets() -> PaperKit:
	var k := PaperKit.new(22)
	for i in 4:
		k.xf = Transform3D(Basis(Vector3.UP, i * 0.7), Vector3(0.03 * i, 0.03 + i * 0.045, -0.02 * i))
		var pts := PackedVector3Array()
		for q in 9:
			var a := TAU * q / 9.0
			var r := 0.55 * (0.78 + 0.22 * absf(sin(q * 2.7 + i)))
			pts.append(Vector3(cos(a) * r, 0.02 * sin(q * 1.9), sin(a) * r * 0.75))
		k.poly(pts, [PAPER_WHITE, Color.WHITE, Color(0.86, 0.88, 0.82), PAPER_WHITE][i])
	return k


static func bottle() -> PaperKit:
	var k := PaperKit.new(23)
	k.stock = PaperKit.CELLO
	k.tube_y(Vector3.ZERO, 0.62, 0.20, 0.20, 9, Color(0.75, 0.92, 0.80))
	k.tube_y(Vector3(0, 0.62, 0), 0.16, 0.20, 0.08, 9, Color(0.75, 0.92, 0.80))
	k.tube_y(Vector3(0, 0.78, 0), 0.20, 0.08, 0.08, 7, Color(0.75, 0.92, 0.80))
	k.stock = PaperKit.PAPER
	k.tube_y(Vector3(0, 0.16, 0), 0.30, 0.206, 0.206, 9, PAPER_WHITE)
	k.tube_y(Vector3(0, 0.96, 0), 0.10, 0.07, 0.07, 6, Color(0.72, 0.52, 0.34))
	return k


static func palm() -> PaperKit:
	var k := PaperKit.new(24)
	var top := Vector3(0.18, 1.02, 0)
	k.loft([PaperKit.ring(Vector3.ZERO, 0.07, 0.07, 5, Vector3.AXIS_Y), PaperKit.ring(Vector3(0.05, 0.5, 0), 0.055, 0.055, 5, Vector3.AXIS_Y), PaperKit.ring(top, 0.045, 0.045, 5, Vector3.AXIS_Y)], [Color("#b98a56"), Color("#a0733f")])
	for i in 7:
		var a := TAU * i / 7.0 + 0.2
		var o := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-o.z, 0, o.x)
		var m := top + o * 0.34 + Vector3(0, 0.14, 0)
		var t := top + o * 0.66 + Vector3(0, -0.10, 0)
		k.quad(top, m - s * 0.11, t, m, Color.WHITE)
		k.quad(top, m, t, m + s * 0.11, Color(0.82, 0.88, 0.80))
	return k


static func boat() -> PaperKit:
	var k := PaperKit.new(25)
	var c := PAPER_WHITE
	k.both(func():
		k.quad(Vector3(0, 0.04, -0.42), Vector3(0, 0.30, -0.66), Vector3(0.24, 0.24, 0), Vector3(0.10, 0.0, 0), c)
		k.quad(Vector3(0.10, 0.0, 0), Vector3(0.24, 0.24, 0), Vector3(0, 0.30, 0.66), Vector3(0, 0.04, 0.42), c.darkened(0.08))
		k.quad(Vector3(0, 0.12, -0.34), Vector3(0, 0.74, 0), Vector3(0.05, 0.14, 0), Vector3(0.05, 0.14, -0.02), Color.WHITE)
		k.tri(Vector3(0, 0.74, 0), Vector3(0, 0.12, 0.34), Vector3(0.05, 0.14, 0), Color(0.90, 0.90, 0.92)))
	return k


static func lighthouse() -> PaperKit:
	var k := PaperKit.new(26)
	var red := Color("#e4573d")
	for i in 5:
		var r0 := 0.42 - i * 0.045
		k.tube_y(Vector3(0, i * 0.42, 0), 0.42, r0, r0 - 0.045, 10, PAPER_WHITE if i % 2 == 0 else red)
	_disc(k, Vector3(0, 2.16, 0), 0.34, 10, INKY, 0.06)
	k.stock = PaperKit.LAMP
	k.tube_y(Vector3(0, 2.16, 0), 0.26, 0.15, 0.15, 8, Color("#ffdf8a"))
	k.stock = PaperKit.PAPER
	_pleat(k, 2.42, 2.72, 0.27, 0.0, 8, red, red.darkened(0.15), 0.12)
	return k


static func nib() -> PaperKit:
	# A giant pen nib driven into the page like a fallen sword.
	var k := PaperKit.new(27)
	k.xf = Transform3D(Basis(Vector3(0, 0, 1), 0.28) * Basis(Vector3.UP, 0.4), Vector3(0, -0.15, 0))
	k.stock = PaperKit.FOIL
	k.both(func():
		k.tri(Vector3(0, 0, 0), Vector3(0, 1.15, 0.10), Vector3(0.30, 1.30, 0), Color.WHITE)
		k.quad(Vector3(0, 1.15, 0.10), Vector3(0, 1.95, 0.16), Vector3(0.26, 1.95, 0), Vector3(0.30, 1.30, 0), Color(0.90, 0.88, 0.90)))
	k.stock = PaperKit.PAPER
	k.poly(PaperKit.ring(Vector3(0, 1.22, 0.125), 0.055, 0.055, 8), INKY)
	k.quad(Vector3(-0.008, 0.10, 0.03), Vector3(-0.008, 1.2, 0.125), Vector3(0.008, 1.2, 0.125), Vector3(0.008, 0.10, 0.03), INKY)
	k.tube_y(Vector3(0, 1.93, 0.04), 0.75, 0.20, 0.17, 8, Color("#3a2436"))
	return k


static func thorn() -> PaperKit:
	var k := PaperKit.new(28)
	for i in 5:
		var a := TAU * i / 5.0
		var o := Vector3(cos(a), 0, sin(a)) * 0.16
		k.xf = Transform3D(Basis(Vector3(o.z, 0, -o.x).normalized(), 0.35 + 0.1 * (i % 3)), o)
		_pleat(k, 0.0, 0.55 + 0.22 * (i % 3), 0.10, 0.0, 4, Color.WHITE, Color(0.72, 0.68, 0.74), 0.0)
	return k


static func drip() -> PaperKit:
	var k := PaperKit.new(29)
	k.stock = PaperKit.INK
	k.tube_y(Vector3.ZERO, 0.10, 0.52, 0.34, 11, INKY)
	k.tube_y(Vector3(0, 0.10, 0), 0.35, 0.34, 0.13, 11, INKY)
	k.tube_y(Vector3(0, 0.45, 0), 0.55, 0.13, 0.09, 9, INKY)
	k.ball(Vector3(0, 1.06, 0), 0.15, INKY)
	return k


static func pinwheel_pole() -> PaperKit:
	var k := PaperKit.new(30)
	k.tube_y(Vector3.ZERO, 1.35, 0.035, 0.03, 5, PAPER_WHITE)
	return k


static func pinwheel_head() -> PaperKit:
	var k := PaperKit.new(31)
	for i in 6:
		k.xf = Transform3D(Basis(Vector3(0, 0, 1), TAU * i / 6.0), Vector3.ZERO)
		k.tri(Vector3.ZERO, Vector3(0.10, 0.50, 0.12), Vector3(0.40, 0.36, 0.0), Color.WHITE if i % 2 == 0 else Color("#f7c948"))
	k.xf = Transform3D.IDENTITY
	k.poly(PaperKit.ring(Vector3(0, 0, 0.13), 0.06, 0.06, 7), Color("#e4573d"))
	return k


# ---------------------------------------------------------------- worlds: sky, habitats, flora

## Layered cloud: scalloped sheets stacked like a paper cut-out.
static func cloud(v := 1) -> PaperKit:
	var k := PaperKit.new(400 + v)
	k.stock = PaperKit.NOCREASE
	k.jitter = 0.0
	var puffs: Array = [
		[Vector2(-1.7, 0.1), 0.85, Vector2(-0.6, -0.35), 1.15, Vector2(0.7, -0.15), 1.05, Vector2(1.8, 0.2), 0.72, Vector2(0.1, 0.45), 0.95],
		[Vector2(-1.2, 0.0), 0.9, Vector2(0.0, -0.3), 1.0, Vector2(1.1, 0.1), 0.85, Vector2(0.2, 0.5), 0.8]][v - 1]
	for layer in 3:
		var s := 1.0 - layer * 0.24
		var y := layer * 0.16
		var c := Color.WHITE.darkened([0.20, 0.09, 0.0][layer])
		for i in range(0, puffs.size(), 2):
			var p: Vector2 = puffs[i]
			var r: float = puffs[i + 1] * s
			var ctr := Vector3(p.x * (0.72 + 0.28 * s), y + i * 0.002, p.y * (0.72 + 0.28 * s) - layer * 0.10)
			var rim := PaperKit.ring(ctr, r, r, 16, Vector3.AXIS_Y)
			k.poly(rim, c)
			for j in 16:
				k.quad(rim[j], rim[(j + 1) % 16], rim[(j + 1) % 16] - Vector3(0, 0.05, 0), rim[j] - Vector3(0, 0.05, 0), c.darkened(0.12))
	return k


static func dome() -> PaperKit:
	var k := PaperKit.new(410)
	_disc(k, Vector3(0, 0.10, 0), 0.92, 14, PAPER_WHITE, 0.10)
	var n := 12
	var lat := [0.0, 0.42, 0.84, 1.22]
	k.stock = PaperKit.CELLO
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		for j in 3:
			var p := func(l: float, a: float) -> Vector3: return Vector3(cos(a) * cos(l) * 0.72, 0.10 + sin(l) * 0.70, sin(a) * cos(l) * 0.72)
			k.quad(p.call(lat[j], a0), p.call(lat[j], a1), p.call(lat[j + 1], a1), p.call(lat[j + 1], a0), Color(0.72, 0.93, 0.97) if (i + j) % 2 == 0 else Color(0.85, 0.98, 1.0))
	k.stock = PaperKit.PAPER
	_disc(k, Vector3(0, 0.80, 0), 0.26, 8, Color.WHITE, 0.05)
	k.box(Vector3(0.80, 0.22, 0), Vector3(0.36, 0.26, 0.30), Color.WHITE, PAPER_WHITE)
	k.stock = PaperKit.LAMP
	k.poly(PaperKit.ring(Vector3(0, 0.83, 0), 0.10, 0.10, 6, Vector3.AXIS_Y), Color("#ffd977"))
	return k


static func dish() -> PaperKit:
	var k := PaperKit.new(411)
	k.tube_y(Vector3.ZERO, 0.34, 0.34, 0.22, 6, Color.WHITE)
	k.tube_y(Vector3(0, 0.32, 0), 0.42, 0.09, 0.07, 6, INKY)
	var tilt := Basis(Vector3(1, 0, 0), -0.62)
	var c := Vector3(0, 1.02, 0)
	for i in 12:
		var a0 := TAU * i / 12
		var a1 := TAU * (i + 1) / 12
		var r0 := c + tilt * Vector3(cos(a0) * 0.72, 0.24, sin(a0) * 0.72)
		var r1 := c + tilt * Vector3(cos(a1) * 0.72, 0.24, sin(a1) * 0.72)
		k.tri(c + tilt * Vector3(0, -0.05, 0), r0, r1, PAPER_WHITE if i % 2 == 0 else Color(0.90, 0.90, 0.94))
	k.tube_y(c + tilt * Vector3(0, 0.0, 0), 0.05, 0.03, 0.03, 5, INKY)
	k.quad(c + tilt * Vector3(-0.015, 0, 0), c + tilt * Vector3(0.015, 0, 0), c + tilt * Vector3(0.015, 0.50, 0), c + tilt * Vector3(-0.015, 0.50, 0), INKY)
	k.stock = PaperKit.LAMP
	k.ball(c + tilt * Vector3(0, 0.54, 0), 0.07, Color("#ff5a4a"))
	return k


static func rocket() -> PaperKit:
	var k := PaperKit.new(412)
	_disc(k, Vector3(0, 0.08, 0), 0.86, 10, Color("#8b90a8"), 0.08)
	k.tube_y(Vector3(0, 0.26, 0), 0.26, 0.26, 0.34, 8, INKY)
	k.tube_y(Vector3(0, 0.50, 0), 0.66, 0.34, 0.34, 8, PAPER_WHITE)
	k.tube_y(Vector3(0, 0.86, 0), 0.12, 0.35, 0.35, 8, Color.WHITE)
	k.tube_y(Vector3(0, 1.16, 0), 0.62, 0.34, 0.02, 8, Color.WHITE)
	for i in 4:
		var a := TAU * i / 4 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		k.quad(d * 0.32 + Vector3(0, 0.92, 0), d * 0.68 + Vector3(0, 0.44, 0), d * 0.68 + Vector3(0, 0.10, 0), d * 0.32 + Vector3(0, 0.42, 0), Color.WHITE)
	# gantry
	k.box(Vector3(0.62, 0.86, 0.36), Vector3(0.12, 1.60, 0.12), Color("#5a6484"))
	k.box(Vector3(0.40, 1.20, 0.24), Vector3(0.46, 0.06, 0.08), Color("#5a6484"))
	return k


static func crystal() -> PaperKit:
	var k := PaperKit.new(413)
	k.stock = PaperKit.FOIL
	for s in [[Vector3(0, 0, 0), 1.35, 0.26, 0.0], [Vector3(0.28, 0, 0.10), 0.86, 0.19, 0.5], [Vector3(-0.24, 0, 0.16), 0.70, 0.17, -0.5], [Vector3(0.04, 0, -0.30), 0.60, 0.15, 0.2]]:
		var b: Vector3 = s[0]
		var h: float = s[1]
		var r: float = s[2]
		var lean := Vector3(sin(s[3]) * 0.35, 1.0, b.z * 0.8).normalized()
		for i in 5:
			var a0 := TAU * i / 5
			var a1 := TAU * (i + 1) / 5
			var p0 := b + Vector3(cos(a0) * r * 0.8, 0, sin(a0) * r * 0.8)
			var p1 := b + Vector3(cos(a1) * r * 0.8, 0, sin(a1) * r * 0.8)
			var m0 := b + lean * h * 0.70 + Vector3(cos(a0) * r, 0, sin(a0) * r)
			var m1 := b + lean * h * 0.70 + Vector3(cos(a1) * r, 0, sin(a1) * r)
			var c := Color.WHITE.darkened(0.10 * (i % 3))
			k.quad(p0, p1, m1, m0, c)
			k.tri(m0, m1, b + lean * h, c.lightened(0.1))
	return k


## Quilled alien plant: rolled paper strips on springy stems.
static func quill() -> PaperKit:
	var k := PaperKit.new(414)
	for s in 3:
		var a := s * 2.1 + 0.4
		var h: float = [1.15, 0.86, 0.66][s]
		var lean := Vector3(cos(a) * 0.30, h, sin(a) * 0.30)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.035
		k.quad(-side, side, lean + side, lean - side, Color("#5a7d58"))
		var n := 15
		var c := lean
		for i in n:                                      # the coil, seen from above
			var t0 := i / float(n)
			var t1 := (i + 1) / float(n)
			var r0 := 0.36 * (1.0 - t0 * 0.86) * (h * 0.5 + 0.45)
			var r1 := 0.36 * (1.0 - t1 * 0.86) * (h * 0.5 + 0.45)
			var q0 := c + Vector3(cos(t0 * TAU * 2.1 + s) * r0, 0, sin(t0 * TAU * 2.1 + s) * r0)
			var q1 := c + Vector3(cos(t1 * TAU * 2.1 + s) * r1, 0, sin(t1 * TAU * 2.1 + s) * r1)
			var up := Vector3(0, 0.15, 0)
			var tint := Color.WHITE.darkened(0.16 * t0)
			k.quad(q0, q1, q1 + up, q0 + up, tint)
			var inw0 := (c - q0) * 0.24
			var inw1 := (c - q1) * 0.24
			k.quad(q0 + up, q1 + up, q1 + up + inw1, q0 + up + inw0, tint)
	return k


## Bowl flower: a cut disc with petals folded up, common on wet worlds.
static func bowl_flower() -> PaperKit:
	var k := PaperKit.new(415)
	for i in 7:
		var a := TAU * i / 7
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x)
		k.quad(d * 0.10 + s * 0.05 + Vector3(0, 0.05, 0), d * 0.42 + s * 0.17 + Vector3(0, 0.22, 0), d * 0.42 - s * 0.17 + Vector3(0, 0.22, 0), d * 0.10 - s * 0.05 + Vector3(0, 0.05, 0), Color.WHITE)
		k.tri(d * 0.42 + s * 0.17 + Vector3(0, 0.22, 0), d * 0.66 + Vector3(0, 0.55, 0), d * 0.42 - s * 0.17 + Vector3(0, 0.22, 0), Color(0.90, 0.90, 0.90))
	k.stock = PaperKit.LAMP
	k.ball(Vector3(0, 0.22, 0), 0.13, Color("#ffe08a"))
	return k


## Impact crater rim: a crown of torn paper.
static func crater() -> PaperKit:
	var k := PaperKit.new(416)
	var n := 16
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var h := 0.26 + 0.10 * sin(i * 2.7)
		var h1 := 0.26 + 0.10 * sin(((i + 1) % n) * 2.7)
		var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
		k.quad(d0 * 1.28, d1 * 1.28, d1 * 0.98 + Vector3(0, h1, 0), d0 * 0.98 + Vector3(0, h, 0), Color.WHITE)
		k.quad(d0 * 0.98 + Vector3(0, h, 0), d1 * 0.98 + Vector3(0, h1, 0), d1 * 0.74 + Vector3(0, 0.02, 0), d0 * 0.74 + Vector3(0, 0.02, 0), Color(0.62, 0.62, 0.66))
	k.poly(PaperKit.ring(Vector3(0, 0.02, 0), 0.75, 0.75, n, Vector3.AXIS_Y), Color(0.42, 0.42, 0.48))
	return k


static func wreck_prop() -> PaperKit:
	var k := PaperKit.new(417)
	k.xf = Transform3D(Basis.from_euler(Vector3(0.22, 0.5, 0.30)).scaled(Vector3.ONE * 0.8), Vector3(0, 0.30, 0))
	k.append_kit(ThingKit.wreck(2))
	return k
