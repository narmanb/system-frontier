class_name FleetKit
extends RefCounted
## Faction spacecraft. One light and one heavy build per faction, plus the specialists.
## Everything is folded with HullKit's moves; silhouettes are meant to read at 60 pixels.

const H := preload("res://src/view/hull_kit.gd")
const CREAM := HullKit.CREAM
const COAL := HullKit.COAL
const ION := HullKit.ION
const FIRE := HullKit.FIRE


# -------------------------------------------------------------------- Menders: field medics

static func mender(heavy := false) -> PaperKit:
	var k := PaperKit.new(31)
	k.flex = 0.0
	var body := Color("#fdf3e3")
	var coral := Color("#ef5d62")
	var blush := Color("#ffb7a8")
	var deep := Color("#b23b4b")
	H._hull(k, [[-0.98, 0.14, 0.08, -0.09, 0.8], [-0.74, 0.27, 0.22, -0.15, 0.8], [-0.20, 0.31, 0.29, -0.17, 0.8], [0.34, 0.24, 0.24, -0.14, 0.75], [0.70, 0.15, 0.15, -0.09]],
		[[body, body, coral, deep], [body, body, coral, deep], [coral, body, coral, deep], [body, body, coral, deep]])
	H._canopy(k, -0.90, -0.30, 0.21, 0.19, 0.13, Color("#b9ecf2"), coral)
	k.flex = 0.4
	k.both(func():
		# outrigger arm and pod
		H._plate(k, Vector3(0.24, 0.08, -0.22), Vector3(0.80, 0.10, -0.10), Vector3(0.80, 0.09, 0.16), Vector3(0.24, 0.07, 0.24), blush, body, deep, 0.05, 0.5, 0.05)
		for j in 3:                                     # sutures across the arm
			var x := 0.36 + j * 0.14
			k.quad(Vector3(x - 0.03, 0.155, -0.14), Vector3(x, 0.158, -0.14), Vector3(x + 0.06, 0.150, 0.14), Vector3(x + 0.03, 0.150, 0.14), deep)
			k.quad(Vector3(x + 0.05, 0.157, -0.14), Vector3(x + 0.08, 0.157, -0.14), Vector3(x - 0.01, 0.150, 0.14), Vector3(x - 0.04, 0.150, 0.14), deep)
		H._engine(k, 0.88, 0.09, 0.34, 0.14, 0.44, body, coral, Color("#ffc6a0"))
		H._gun(k, 0.20, -0.05, -0.66, -1.10, 0.035, deep, blush)
		H._fin(k, Vector3(0.11, 0.17, 0.30), Vector3(0.10, 0.12, 0.70), Vector3(0.21, 0.38, 0.86), Vector3(0.18, 0.40, 0.58), coral))
	if heavy:
		k.both(func():
			H._plate(k, Vector3(0.96, 0.10, -0.26), Vector3(1.34, 0.06, 0.02), Vector3(1.28, 0.05, 0.40), Vector3(0.96, 0.08, 0.34), body, blush, deep, 0.05, 0.5, 0.05)
			k.quad(Vector3(1.08, 0.135, -0.12), Vector3(1.16, 0.125, -0.06), Vector3(1.13, 0.11, 0.36), Vector3(1.05, 0.115, 0.35), coral)
			H._engine(k, 0.30, 0.14, 0.60, 0.10, 0.36, coral, body, Color("#ffc6a0")))
	else:
		k.poly(PaperKit.ring(Vector3(0, 0.305, 0.04), 0.085, 0.085, 8, Vector3.AXIS_Y), deep)
	return k


# -------------------------------------------------------------------- Tatterjacks: pirates

static func _ragged(k: PaperKit, root: Vector3, a0: float, a1: float, r: float, n: int, c: Color, c2: Color, y := 0.12) -> void:
	# A torn solar sail: spars fan out from the root, the hem between them is ripped.
	for i in n:
		var t0 := lerpf(a0, a1, i / float(n))
		var t1 := lerpf(a0, a1, (i + 1) / float(n))
		var tm := (t0 + t1) * 0.5
		var r0 := r * (0.90 + 0.10 * sin(i * 7.3))
		var r1 := r * (0.90 + 0.10 * sin((i + 1) * 7.3))
		var rm := r * (0.66 + 0.10 * sin(i * 3.1))
		var p0 := root + Vector3(cos(t0) * r0, y * 0.4, sin(t0) * r0)
		var p1 := root + Vector3(cos(t1) * r1, y * 0.4, sin(t1) * r1)
		var pm := root + Vector3(cos(tm) * rm, y, sin(tm) * rm)
		k.tri(root + Vector3(0, y * 0.5, 0), p0, pm, c)
		k.tri(root + Vector3(0, y * 0.5, 0), pm, p1, c2)
		var d := (p0 - root).normalized().cross(Vector3.UP) * 0.018
		k.quad(root + Vector3(0, y * 0.6, 0) + d, p0 + d + Vector3(0, 0.03, 0), p0 - d + Vector3(0, 0.03, 0), root + Vector3(0, y * 0.6, 0) - d, COAL)


static func tatterjack(heavy := false) -> PaperKit:
	var k := PaperKit.new(32)
	k.jitter = 0.07
	k.flex = 0.0
	var tar := Color("#4a3a44")
	var rust := Color("#d4562b")
	var bone := Color("#efe0bf")
	var plum := Color("#7c3350")
	H._hull(k, [[-1.16, 0.03, 0.10, 0.0], [-0.86, 0.11, 0.13, -0.09], [-0.36, 0.23, 0.17, -0.16, 0.8], [0.24, 0.27, 0.19, -0.17, 0.8], [0.64, 0.24, 0.30, -0.13, 0.85], [0.84, 0.20, 0.30, -0.08, 0.85]],
		[[bone, bone, bone, tar], [rust, tar, tar, tar], [tar, rust, tar, tar], [bone, tar, rust, tar], [rust, rust, tar, tar]])
	# hooked prow
	k.tri(Vector3(-0.02, 0.10, -1.14), Vector3(0.02, 0.10, -1.14), Vector3(0.0, 0.30, -1.36), bone)
	k.tri(Vector3(0, 0.30, -1.36), Vector3(-0.02, 0.22, -1.10), Vector3(0.02, 0.22, -1.10), bone)
	# patches
	k.quad(Vector3(-0.15, 0.192, -0.20), Vector3(0.02, 0.196, -0.24), Vector3(0.04, 0.198, -0.02), Vector3(-0.13, 0.195, 0.0), bone)
	k.quad(Vector3(0.02, 0.205, 0.10), Vector3(0.17, 0.200, 0.06), Vector3(0.19, 0.206, 0.24), Vector3(0.05, 0.208, 0.27), plum)
	k.flex = 1.0
	_ragged(k, Vector3(0.20, 0.10, 0.02), -0.95, 0.85, 1.14, 4, rust, plum)
	_ragged(k, Vector3(-0.20, 0.10, -0.10), PI - 0.62, PI + 0.74, 0.86, 3, plum, rust)
	k.flex = 0.0
	H._engine(k, 0.10, 0.06, 0.86, 0.16, 0.18, tar, rust)
	H._engine(k, -0.17, 0.02, 0.80, 0.09, 0.14, bone, tar)
	H._gun(k, 0.20, -0.02, -0.40, -0.92, 0.05, tar, bone)
	H._gun(k, -0.18, -0.02, -0.46, -0.90, 0.035, tar, bone)
	if heavy:
		k.flex = 1.0
		_ragged(k, Vector3(-0.05, 0.30, 0.36), PI - 0.25, PI + 1.05, 1.06, 4, bone, rust, 0.16)
		_ragged(k, Vector3(0.05, 0.30, 0.42), -0.55, 0.62, 0.94, 3, bone, plum, 0.16)
		k.flex = 0.0
		k.tube_y(Vector3(0, 0.18, 0.38), 0.44, 0.045, 0.03, 6, tar)
		k.box(Vector3(0, 0.30, 0.70), Vector3(0.52, 0.16, 0.20), tar, rust)
	return k


# -------------------------------------------------------------------- Silverfish: predators

static func silverfish(heavy := false) -> PaperKit:
	var k := PaperKit.new(33)
	var seg := 7 if heavy else 5
	var steel := Color("#aeb9d6")
	var dusk := Color("#6a4fb8")
	var hot := Color("#ff4fa0")
	k.flex = 0.0
	var z := -0.62
	for i in seg:
		var t := i / float(seg - 1)
		var w := lerpf(0.36, 0.13, pow(t, 0.9)) * (1.0 + 0.10 * sin(i * 2.0))
		var l := lerpf(0.40, 0.24, t)
		var y := 0.10 - i * 0.008
		k.stock = PaperKit.FOIL
		k.both(func():
			# overlapping chevron carapace
			k.quad(Vector3(0, y + 0.17, z), Vector3(w, y + 0.02, z + l * 0.42), Vector3(w * 0.74, y, z + l * 1.05), Vector3(0, y + 0.13, z + l * 1.18), steel if i % 2 == 0 else Color("#8d86c4"))
			k.tri(Vector3(0, y + 0.17, z), Vector3(w * 0.52, y + 0.09, z - l * 0.22), Vector3(w, y + 0.02, z + l * 0.42), steel.lightened(0.15)))
		k.stock = PaperKit.PAPER
		k.both(func():
			k.tri(Vector3(w * 0.72, y - 0.01, z + l * 0.5), Vector3(w * 1.62, y - 0.10, z + l * 1.25), Vector3(w * 0.62, y - 0.02, z + l * 0.9), dusk)
			k.quad(Vector3(0, y - 0.12, z), Vector3(w * 0.8, y - 0.02, z + l * 0.4), Vector3(w * 0.6, y - 0.02, z + l), Vector3(0, y - 0.10, z + l), dusk.darkened(0.3)))
		z += l * 0.80
	# head
	k.stock = PaperKit.FOIL
	k.both(func():
		k.tri(Vector3(0, 0.05, -1.10), Vector3(0.20, 0.06, -0.78), Vector3(0, 0.24, -0.74), steel.lightened(0.1))
		k.quad(Vector3(0, 0.24, -0.74), Vector3(0.20, 0.06, -0.78), Vector3(0.30, 0.09, -0.50), Vector3(0, 0.26, -0.44), steel))
	k.stock = PaperKit.PAPER
	k.both(func():
		H._lamp(k, Vector3(0.135, 0.185, -0.76), 0.055, hot)
		k.tri(Vector3(0.05, 0.03, -1.06), Vector3(0.17, 0.03, -0.98), Vector3(0.10, 0.02, -1.36), dusk)
		k.tri(Vector3(0.14, 0.09, -0.90), Vector3(0.18, 0.09, -0.86), Vector3(0.86, 0.20, -1.34), dusk.lightened(0.15))
		k.mark_gun(Vector3(0.10, 0.02, -1.30)))
	# bristles and drive
	for a in ([-0.5, -0.17, 0.17, 0.5] if heavy else [-0.42, 0.0, 0.42]):
		k.tri(Vector3(-0.03, 0.06, z), Vector3(0.03, 0.06, z), Vector3(sin(a) * 0.85, 0.05, z + cos(a) * 0.72), dusk.lightened(0.1))
	H._engine(k, 0.0, 0.02, z + 0.02, 0.10, 0.10, dusk, steel, hot)
	return k


# -------------------------------------------------------------------- Unbound: solar kites

static func unbound(heavy := false) -> PaperKit:
	var k := PaperKit.new(34)
	var amber := Color("#ffb02e")
	var blue := Color("#2f6fd6")
	var navy := Color("#23305c")
	k.flex = 0.8
	var nose := Vector3(0, 0.10, -1.10)
	var tail := Vector3(0, 0.08, 0.92)
	var rib := Vector3(0, 0.26, -0.14)
	k.both(func():
		var tip := Vector3(1.10, 0.06, -0.16)
		var c1 := blue if k._flip else amber
		var c2 := amber if k._flip else blue
		k.quad(nose, nose.lerp(tip, 0.55) + Vector3(0, 0.02, 0), rib.lerp(tip, 0.55), rib, c1)
		k.tri(nose.lerp(tip, 0.55) + Vector3(0, 0.02, 0), tip, rib.lerp(tip, 0.55), c1.lightened(0.18))
		k.quad(rib, rib.lerp(tip, 0.55), tail.lerp(tip, 0.55), tail, c2)
		k.tri(rib.lerp(tip, 0.55), tip, tail.lerp(tip, 0.55), c2.lightened(0.14))
		k.quad(nose, tip, tip - Vector3(0, 0.03, 0), nose - Vector3(0, 0.03, 0), HullKit.EDGE)
		k.quad(tip, tail, tail - Vector3(0, 0.03, 0), tip - Vector3(0, 0.03, 0), HullKit.EDGE))
	# spars
	k.quad(Vector3(-0.022, 0.13, -1.12), Vector3(0.022, 0.13, -1.12), Vector3(0.022, 0.12, 0.94), Vector3(-0.022, 0.12, 0.94), navy)
	k.quad(Vector3(-1.08, 0.085, -0.19), Vector3(0, 0.285, -0.17), Vector3(0, 0.285, -0.12), Vector3(-1.08, 0.085, -0.13), navy)
	k.quad(Vector3(1.08, 0.085, -0.19), Vector3(0, 0.285, -0.17), Vector3(0, 0.285, -0.12), Vector3(1.08, 0.085, -0.13), navy)
	k.flex = 0.0
	# gondola slung underneath, showing past the nose
	H._hull(k, [[-1.20, 0.02, 0.02, -0.04], [-0.90, 0.11, 0.09, -0.12], [-0.30, 0.16, 0.10, -0.20], [0.50, 0.13, 0.08, -0.16], [0.92, 0.09, 0.05, -0.10]], [[amber, amber, navy, navy], [navy, navy, navy, navy]])
	H._canopy(k, -0.94, -0.56, 0.085, 0.10, 0.10, Color("#ffe0a0"), amber)
	H._engine(k, 0.0, -0.04, 0.94, 0.12, 0.14, navy, amber)
	k.both(func():
		H._gun(k, 0.15, -0.10, -0.60, -1.02, 0.035, navy, amber))
	# bow-tie tail
	k.flex = 1.0
	for i in (4 if heavy else 3):
		var z := 1.24 + i * 0.24
		var s := 0.13 - i * 0.018
		k.tri(Vector3(0, 0.05, z), Vector3(s, 0.09, z - 0.09), Vector3(s, 0.02, z + 0.09), amber if i % 2 == 0 else blue)
		k.tri(Vector3(0, 0.05, z), Vector3(-s, 0.09, z - 0.09), Vector3(-s, 0.02, z + 0.09), blue if i % 2 == 0 else amber)
	k.quad(Vector3(-0.010, 0.05, 1.0), Vector3(0.010, 0.05, 1.0), Vector3(0.008, 0.05, 1.24 + (0.72 if heavy else 0.48)), Vector3(-0.008, 0.05, 1.24 + (0.72 if heavy else 0.48)), HullKit.EDGE)
	if heavy:                                           # box-kite cells
		k.flex = 0.5
		k.both(func():
			for z0 in [-0.62, 0.20]:
				var c := amber if z0 < 0.0 else blue
				k.quad(Vector3(0.40, 0.42, z0), Vector3(0.94, 0.30, z0 + 0.06), Vector3(0.94, 0.30, z0 + 0.40), Vector3(0.40, 0.42, z0 + 0.42), c)
				k.quad(Vector3(0.94, 0.30, z0 + 0.06), Vector3(0.94, 0.06, z0 + 0.06), Vector3(0.94, 0.06, z0 + 0.40), Vector3(0.94, 0.30, z0 + 0.40), c.darkened(0.15))
				k.quad(Vector3(0.0, 0.46, z0), Vector3(0.40, 0.42, z0), Vector3(0.40, 0.42, z0 + 0.42), Vector3(0.0, 0.46, z0 + 0.42), c.lightened(0.16)))
	return k


# -------------------------------------------------------------------- Pulpkin: lantern saucers

static func _lantern(k: PaperKit, c: Vector3, r: float, squash: float, col: Color, glow: Color, n := 12) -> void:
	var lat := [1.30, 0.95, 0.55, 0.10, -0.35]
	for i in n:
		var a0 := TAU * i / n
		var am := TAU * (i + 0.5) / n
		var a1 := TAU * (i + 1) / n
		for j in lat.size() - 1:
			var p := []
			for l in [lat[j], lat[j + 1]]:
				for a in [a0, am, a1]:
					var rr: float = cos(l) * r * (1.0 if a != am else 1.09)
					p.append(c + Vector3(cos(a) * rr, sin(l) * r * squash, sin(a) * rr))
			var shade := col if i % 2 == 0 else col.lightened(0.14)
			k.quad(p[0], p[1], p[4], p[3], shade)
			k.quad(p[1], p[2], p[5], p[4], shade.darkened(0.10))
		# glowing pleat seam
		k.stock = PaperKit.LAMP
		var s := 0.022 * r / 0.6
		for j in range(1, lat.size() - 1):
			var l0: float = lat[j]; var l1: float = lat[j + 1]
			var u := Vector3(-sin(a0), 0, cos(a0)) * s
			var q0 := c + Vector3(cos(a0) * cos(l0) * r * 1.01, sin(l0) * r * squash * 1.02, sin(a0) * cos(l0) * r * 1.01)
			var q1 := c + Vector3(cos(a0) * cos(l1) * r * 1.01, sin(l1) * r * squash * 1.02, sin(a0) * cos(l1) * r * 1.01)
			k.quad(q0 - u, q0 + u, q1 + u, q1 - u, glow)
		k.stock = PaperKit.PAPER


static func pulpkin(heavy := false) -> PaperKit:
	var k := PaperKit.new(35)
	k.flex = 0.0
	var butter := Color("#ffc53d")
	var pumpkin := Color("#ff9a3a")
	var leaf := Color("#4b8f57")
	var glow := Color("#fff0a6")
	# brim
	var n := 16
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var r0 := 0.60
		var r1 := 0.94 + (0.05 if i % 2 == 0 else 0.0)
		k.quad(Vector3(cos(a0) * r0, 0.02, sin(a0) * r0), Vector3(cos(a0) * r1, -0.05, sin(a0) * r1), Vector3(cos(a1) * r1, -0.05, sin(a1) * r1), Vector3(cos(a1) * r0, 0.02, sin(a1) * r0), CREAM if i % 2 == 0 else pumpkin)
	_lantern(k, Vector3(0, 0.10, 0), 0.62, 0.72, butter, glow)
	k.poly(PaperKit.ring(Vector3(0, 0.55, 0), 0.17, 0.17, 8, Vector3.AXIS_Y), leaf)
	k.tube_y(Vector3(0, 0.54, 0), 0.16, 0.06, 0.035, 6, leaf.darkened(0.15))
	k.both(func():
		H._lamp(k, Vector3(0.17, 0.44, -0.44), 0.07, Color("#fffbe0"))
		k.poly(PaperKit.ring(Vector3(0.17, 0.455, -0.47), 0.032, 0.032, 6, Vector3.AXIS_Y), COAL)
		H._engine(k, 0.34, -0.06, 0.74, 0.10, 0.14, leaf, pumpkin, glow)
		k.mark_gun(Vector3(0.24, 0.0, -0.92)))
	if heavy:
		k.both(func():
			_lantern(k, Vector3(0.98, 0.02, 0.24), 0.34, 0.75, pumpkin, glow, 10)
			k.poly(PaperKit.ring(Vector3(0.98, 0.265, 0.24), 0.10, 0.10, 6, Vector3.AXIS_Y), leaf)
			k.quad(Vector3(0.50, 0.12, 0.02), Vector3(0.80, 0.08, 0.14), Vector3(0.80, 0.08, 0.24), Vector3(0.50, 0.12, 0.14), leaf))
	return k


# -------------------------------------------------------------------- Vellum Order: star knights

static func vellum(heavy := false) -> PaperKit:
	var k := PaperKit.new(36)
	k.flex = 0.0
	var ivory := Color("#f7ecd0")
	var gold := Color("#e0a526")
	var royal := Color("#5a2f86")
	var shade := Color("#b99a63")
	# lance and body
	H._hull(k, [[-1.78, 0.012, 0.03, 0.0], [-1.10, 0.05, 0.07, -0.04], [-1.02, 0.12, 0.12, -0.08], [-0.60, 0.17, 0.18, -0.11], [0.10, 0.20, 0.24, -0.13], [0.72, 0.13, 0.15, -0.09]],
		[[gold, gold, shade, shade], [gold, gold, gold, shade], [ivory, ivory, royal, shade], [ivory, ivory, royal, shade], [royal, ivory, royal, shade]])
	k.flex = 0.4
	k.both(func():
		# heater shields as wings
		var a := Vector3(0.20, 0.08, -0.62)
		var b := Vector3(0.86, 0.12, -0.54)
		var c := Vector3(0.90, 0.10, 0.02)
		var d := Vector3(0.52, 0.06, 0.66)
		var e := Vector3(0.20, 0.08, 0.34)
		var m := Vector3(0.52, 0.22, -0.14)
		k.tri(a, b, m, ivory); k.tri(b, c, m, ivory.darkened(0.05)); k.tri(c, d, m, royal); k.tri(d, e, m, royal.lightened(0.10)); k.tri(e, a, m, ivory)
		for q in [[a, b], [b, c], [c, d], [d, e]]:      # gilt border
			var p0: Vector3 = q[0]
			var p1: Vector3 = q[1]
			k.quad(p0 + Vector3(0, 0.012, 0), p1 + Vector3(0, 0.012, 0), p1.lerp(m, 0.14) + Vector3(0, 0.012, 0), p0.lerp(m, 0.14) + Vector3(0, 0.012, 0), gold)
			k.quad(p0, p1, p1 - Vector3(0, 0.05, 0), p0 - Vector3(0, 0.05, 0), HullKit.EDGE)
		k.poly(PaperKit.ring(m + Vector3(0, 0.012, 0), 0.085, 0.085, 6, Vector3.AXIS_Y), gold)
		H._gun(k, 0.34, 0.02, -0.58, -1.04, 0.035, royal, gold)
		H._fin(k, Vector3(0.10, 0.18, 0.24), Vector3(0.09, 0.14, 0.74), Vector3(0.18, 0.44, 0.98), Vector3(0.15, 0.46, 0.60), royal))
	k.flex = 0.0
	H._engine(k, 0.0, 0.03, 0.74, 0.14, 0.12, royal, gold)
	k.stock = PaperKit.CELLO
	k.both(func(): k.quad(Vector3(0, 0.215, -0.52), Vector3(0.10, 0.15, -0.50), Vector3(0.10, 0.17, -0.40), Vector3(0, 0.235, -0.40), Color("#c8b2ff")))
	k.stock = PaperKit.PAPER
	if heavy:
		k.flex = 0.5
		k.both(func():
			H._plate(k, Vector3(0.80, 0.02, -0.10), Vector3(1.34, 0.0, 0.30), Vector3(1.20, -0.02, 0.78), Vector3(0.66, 0.0, 0.44), royal, royal.lightened(0.12), shade, 0.05, 0.5, 0.05)
			k.quad(Vector3(1.10, 0.055, 0.16), Vector3(1.22, 0.045, 0.24), Vector3(1.08, 0.02, 0.70), Vector3(0.96, 0.03, 0.62), gold)
			k.flex = 0.0
			H._engine(k, 0.40, 0.0, 0.62, 0.10, 0.20, royal, gold))
		# plume
		k.flex = 1.0
		for i in 4:
			var z := -0.30 + i * 0.16
			k.tri(Vector3(0, 0.22 + i * 0.01, z), Vector3(0, 0.23 + i * 0.01, z + 0.14), Vector3(0.0, 0.56 - i * 0.03, z + 0.30), Color("#d8324b"))
			k.tri(Vector3(-0.07, 0.22, z + 0.02), Vector3(0.07, 0.22, z + 0.02), Vector3(0.0, 0.50 - i * 0.03, z + 0.28), Color("#ef5a5f"))
	return k


# -------------------------------------------------------------------- Comet Post: racers

static func comet_post(heavy := false) -> PaperKit:
	var k := PaperKit.new(37)
	var white := Color("#fcfbf4")
	var mint := Color("#8fe3cf")
	var red := Color("#e8443f")
	var blue := Color("#2f6fd6")
	k.flex = 0.7
	# the one ship everybody has folded: a dart, with an airmail border
	var nose := Vector3(0, 0.10, -1.40)
	k.both(func():
		var tip := Vector3(0.86, 0.14, 0.74)
		var mid := Vector3(0.10, 0.08, 0.80)
		k.tri(nose, tip, mid, white)
		k.tri(nose + Vector3(0, 0.01, 0), Vector3(0.40, 0.14, 0.20), Vector3(0.07, 0.10, 0.52), mint)
		k.quad(nose, Vector3(0, -0.22, 0.10), Vector3(0, -0.20, 0.78), mid, white.darkened(0.10))
		for i in 9:                                     # striped edge
			var t0 := 0.10 + i * 0.10
			var t1 := t0 + 0.055
			var c := red if i % 2 == 0 else blue
			var p0 := nose.lerp(tip, t0) + Vector3(0, 0.012, 0)
			var p1 := nose.lerp(tip, t1) + Vector3(0, 0.012, 0)
			var inw := Vector3(-0.10, 0, 0.05)
			k.quad(p0, p1, p1 + inw * minf(1.0, t1 * 2.0), p0 + inw * minf(1.0, t0 * 2.0), c))
	k.flex = 0.0
	H._canopy(k, -0.52, 0.06, 0.085, 0.10, 0.11, Color("#ffd1cf"), red)
	k.both(func():
		H._engine(k, 0.20, 0.02, 0.76, 0.10, 0.36, white, red, ION)
		k.mark_gun(Vector3(0.12, 0.0, -1.10)))
	H._fin(k, Vector3(0, 0.10, 0.26), Vector3(0, 0.08, 0.80), Vector3(0, 0.48, 1.00), Vector3(0, 0.46, 0.66), red)
	if heavy:
		k.both(func():
			H._plate(k, Vector3(0.30, 0.18, -0.10), Vector3(1.16, 0.26, 0.44), Vector3(1.10, 0.25, 0.70), Vector3(0.34, 0.18, 0.40), mint, white, blue, 0.05, 0.5, 0.04)
			H._engine(k, 0.62, 0.14, 0.74, 0.12, 0.44, blue, red, ION))
	return k


# -------------------------------------------------------------------- Registry: the law

static func registry(heavy := false) -> PaperKit:
	var k := PaperKit.new(38)
	k.flex = 0.0
	var navy := Color("#2d4a86")
	var night := Color("#1c2748")
	var steel := Color("#dfe6ee")
	var gold := Color("#efb93f")
	var red := Color("#ff3b4e")
	var cyan := Color("#3fb6ff")
	# twin prongs forward, round seal amidships, block tail
	k.both(func():
		H._plate(k, Vector3(0.24, 0.10, -1.18), Vector3(0.56, 0.08, -1.02), Vector3(0.66, 0.10, 0.10), Vector3(0.22, 0.13, 0.10), navy, navy.lightened(0.08), night, 0.13, 0.5, 0.05)
		k.quad(Vector3(0.30, 0.155, -0.98), Vector3(0.36, 0.158, -0.96), Vector3(0.40, 0.18, -0.36), Vector3(0.33, 0.18, -0.36), steel)
		H._lamp(k, Vector3(0.40, 0.165, -1.04), 0.085, red if k._flip else cyan)
		H._gun(k, 0.44, -0.02, -0.92, -1.34, 0.045, night, steel)
		H._plate(k, Vector3(0.50, 0.06, -0.10), Vector3(1.02, 0.03, 0.20), Vector3(1.02, 0.03, 0.62), Vector3(0.50, 0.06, 0.56), navy, navy.darkened(0.08), night, 0.07, 0.5, 0.05)
		for j in 3:
			k.quad(Vector3(0.62 + j * 0.13, 0.112 - j * 0.006, 0.02 + j * 0.07), Vector3(0.68 + j * 0.13, 0.108 - j * 0.006, 0.05 + j * 0.07), Vector3(0.68 + j * 0.13, 0.08, 0.58), Vector3(0.62 + j * 0.13, 0.085, 0.57), steel)
		H._engine(k, 0.42, 0.04, 0.72, 0.14, 0.24, night, steel, ION))
	k.box(Vector3(0, 0.06, 0.52), Vector3(0.66, 0.26, 0.40), navy, navy.lightened(0.10))
	var n := 20
	for i in n:                                          # serrated notary seal
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var r := 0.44 if i % 2 == 0 else 0.40
		k.tri(Vector3(0, 0.27, 0.06), Vector3(cos(a0) * r, 0.20, 0.06 + sin(a0) * r), Vector3(cos(a1) * r, 0.20, 0.06 + sin(a1) * r), gold)
	k.poly(PaperKit.ring(Vector3(0, 0.285, 0.06), 0.27, 0.27, 12, Vector3.AXIS_Y), steel)
	k.poly(PaperKit.ring(Vector3(0, 0.295, 0.06), 0.20, 0.20, 12, Vector3.AXIS_Y), navy)
	k.poly(PackedVector3Array([Vector3(0, 0.305, -0.08), Vector3(0.12, 0.305, 0.02), Vector3(0.07, 0.305, 0.17), Vector3(-0.07, 0.305, 0.17), Vector3(-0.12, 0.305, 0.02)]), gold)
	if heavy:
		k.both(func():
			H._plate(k, Vector3(0.94, 0.05, -0.66), Vector3(1.20, 0.04, -0.52), Vector3(1.26, 0.04, 0.62), Vector3(0.96, 0.05, 0.66), steel, steel.darkened(0.06), night, 0.12, 0.5, 0.04)
			H._lamp(k, Vector3(1.09, 0.10, -0.42), 0.07, cyan if k._flip else red)
			H._gun(k, 1.08, 0.0, -0.44, -0.98, 0.055, night, gold))
	return k


# -------------------------------------------------------------------- specialists

## Burning-glass ship: a lens in a hoop that focuses starlight into a beam.
static func burnglass(tint := Color("#8fd8ea")) -> PaperKit:
	var k := PaperKit.new(39)
	k.flex = 0.0
	var brass := HullKit.BRASS
	var wood := Color("#8a4b32")
	var c := Vector3(0, 0.10, -0.62)
	var n := 18
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var o0 := c + Vector3(cos(a0), 0, sin(a0)) * 0.84
		var o1 := c + Vector3(cos(a1), 0, sin(a1)) * 0.84
		var m0 := c + Vector3(cos(a0), 0, sin(a0)) * 0.72 + Vector3(0, 0.09, 0)
		var m1 := c + Vector3(cos(a1), 0, sin(a1)) * 0.72 + Vector3(0, 0.09, 0)
		var i0 := c + Vector3(cos(a0), 0, sin(a0)) * 0.62
		var i1 := c + Vector3(cos(a1), 0, sin(a1)) * 0.62
		k.quad(o0, o1, m1, m0, brass)
		k.quad(m0, m1, i1, i0, brass.darkened(0.14))
		k.quad(o0, o1, o1 - Vector3(0, 0.10, 0), o0 - Vector3(0, 0.10, 0), brass.darkened(0.25))
		k.stock = PaperKit.CELLO
		k.tri(c + Vector3(0, 0.13, 0), i0, i1, tint if i % 2 == 0 else tint.lightened(0.12))
		k.stock = PaperKit.PAPER
	H._hull(k, [[0.20, 0.12, 0.17, -0.08], [0.42, 0.19, 0.24, -0.13], [1.10, 0.15, 0.20, -0.12], [1.40, 0.10, 0.13, -0.08]], [[brass, brass, wood, wood], [wood, wood, wood.darkened(0.2), wood.darkened(0.3)], [brass, wood, wood, wood]])
	H._canopy(k, 0.44, 0.94, 0.12, 0.20, 0.10, tint, brass)
	k.both(func():
		H._plate(k, Vector3(0.14, 0.05, 0.66), Vector3(0.66, 0.03, 0.98), Vector3(0.62, 0.03, 1.28), Vector3(0.14, 0.05, 1.20), brass, wood, wood.darkened(0.3), 0.05, 0.5, 0.05)
		H._engine(k, 0.30, 0.02, 1.30, 0.10, 0.26, wood, brass))
	k.mark_gun(Vector3(0, 0.08, -1.50))
	return k


## Paperclip drone: guards loose files.
static func clip_drone() -> PaperKit:
	var k := PaperKit.new(40)
	k.stock = PaperKit.FOIL
	var wire := Color("#cfd9e6")
	var path := [Vector2(0.10, 0.52), Vector2(0.10, -0.40), Vector2(0.0, -0.52), Vector2(-0.14, -0.52), Vector2(-0.24, -0.40), Vector2(-0.24, 0.58), Vector2(-0.12, 0.74),
		Vector2(0.14, 0.74), Vector2(0.28, 0.58), Vector2(0.28, -0.56), Vector2(0.12, -0.74), Vector2(-0.10, -0.74)]
	for i in path.size() - 1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var d := (b - a).normalized()
		var s := Vector2(-d.y, d.x) * 0.042
		var y := 0.04 + i * 0.006
		var a3 := Vector3(a.x, y, a.y); var b3 := Vector3(b.x, y, b.y); var s3 := Vector3(s.x, 0, s.y)
		k.quad(a3 - s3, b3 - s3, b3 + Vector3(0, 0.05, 0), a3 + Vector3(0, 0.05, 0), wire)
		k.quad(a3 + Vector3(0, 0.05, 0), b3 + Vector3(0, 0.05, 0), b3 + s3, a3 + s3, wire.darkened(0.18))
	k.stock = PaperKit.PAPER
	k.box(Vector3(0.02, 0.10, 0.02), Vector3(0.24, 0.12, 0.30), Color("#ffd23f"), Color("#ffe27a"))
	H._lamp(k, Vector3(0.02, 0.172, -0.05), 0.065, Color("#ff5a4a"))
	k.mark_gun(Vector3(0.02, 0.06, -0.80))
	k.mark_jet(Vector3(0.0, 0.02, 0.72), 0.06)
	return k


## Automated gun platform.
static func sentry_base() -> PaperKit:
	var k := PaperKit.new(41)
	var slate := Color("#55617d")
	var a := PaperKit.ring(Vector3(0, -0.10, 0), 0.92, 0.92, 6, Vector3.AXIS_Y)
	var b := PaperKit.ring(Vector3(0, 0.05, 0), 0.72, 0.72, 6, Vector3.AXIS_Y)
	k.loft([a, b], [slate, slate.lightened(0.08)])
	k.poly(b, slate.lightened(0.16))
	for i in 6:
		var t := TAU * (i + 0.5) / 6
		var d := Vector3(cos(t), 0, sin(t))
		var s := Vector3(-d.z, 0, d.x)
		k.quad(d * 0.70 + s * 0.12 + Vector3(0, 0.02, 0), d * 1.14 + s * 0.07 - Vector3(0, 0.05, 0), d * 1.14 - s * 0.07 - Vector3(0, 0.05, 0), d * 0.70 - s * 0.12 + Vector3(0, 0.02, 0), Color("#ffb347") if i % 2 == 0 else slate)
		H._lamp(k, d * 0.56 + Vector3(0, 0.062, 0), 0.05, Color("#ff6a4a"))
	return k


static func sentry_gun() -> PaperKit:
	var k := PaperKit.new(42)
	var red := Color("#d8453a")
	k.tube_y(Vector3(0, 0.05, 0), 0.10, 0.44, 0.40, 8, HullKit.INKY)
	H._hull(k, [[-0.30, 0.22, 0.34, 0.10, 0.8], [0.0, 0.34, 0.44, 0.10, 0.8], [0.42, 0.24, 0.32, 0.10, 0.8]], [[red.lightened(0.1), red, red.darkened(0.15), HullKit.INKY]])
	k.both(func(): H._gun(k, 0.15, 0.24, -0.26, -0.86, 0.06, HullKit.INKY, HullKit.BRASS))
	H._lamp(k, Vector3(0, 0.455, 0.0), 0.07, Color("#ffe27a"))
	return k


## The Thousandth Crane: guardian of the burn-through. Wings are separate so they can beat.
static func crane_body() -> PaperKit:
	var k := PaperKit.new(43)
	var paper := Color("#fdf6ea")
	var shade := Color("#e9d7cf")
	var gold := HullKit.BRASS
	var red := Color("#d8324b")
	k.both(func():
		k.quad(Vector3(0, 0.62, -0.30), Vector3(0.44, 0.10, -0.52), Vector3(0.40, 0.08, 0.62), Vector3(0, 0.66, 0.42), paper)
		k.quad(Vector3(0.44, 0.10, -0.52), Vector3(0, -0.32, -0.30), Vector3(0, -0.30, 0.44), Vector3(0.40, 0.08, 0.62), shade)
		# neck, bent like a real fold, then the head
		k.quad(Vector3(0, 0.40, -0.42), Vector3(0.18, 0.08, -0.56), Vector3(0.085, 0.60, -1.72), Vector3(0, 0.80, -1.62), paper)
		k.quad(Vector3(0.18, 0.08, -0.56), Vector3(0, -0.10, -0.62), Vector3(0, 0.50, -1.80), Vector3(0.085, 0.60, -1.72), shade)
		k.tri(Vector3(0, 0.84, -1.60), Vector3(0.10, 0.62, -1.70), Vector3(0, 0.40, -2.46), red)
		k.tri(Vector3(0.10, 0.62, -1.70), Vector3(0, 0.50, -1.80), Vector3(0, 0.40, -2.46), red.darkened(0.2))
		# tail blade
		k.quad(Vector3(0, 0.42, 0.50), Vector3(0.17, 0.10, 0.62), Vector3(0.05, 0.46, 2.10), Vector3(0, 0.62, 2.16), paper)
		k.quad(Vector3(0.17, 0.10, 0.62), Vector3(0, -0.06, 0.60), Vector3(0, 0.40, 2.12), Vector3(0.05, 0.46, 2.10), shade)
		k.quad(Vector3(0.06, 0.665, -0.24), Vector3(0.24, 0.42, -0.30), Vector3(0.22, 0.42, 0.36), Vector3(0.06, 0.69, 0.32), gold))
	k.both(func(): H._lamp(k, Vector3(0.05, 0.775, -1.78), 0.045, Color("#ff6a4a")))
	k.mark_gun(Vector3(0, 0.40, -2.50))
	return k


static func crane_wing() -> PaperKit:
	var k := PaperKit.new(44)
	var paper := Color("#fdf6ea")
	var gold := HullKit.BRASS
	var red := Color("#d8324b")
	var rf := Vector3(0, 0.0, -0.56)
	var rb := Vector3(0, 0.0, 0.62)
	var knee := Vector3(1.50, 0.34, -0.72)
	var tip := Vector3(3.30, 0.06, 0.52)
	var trail := Vector3(1.30, 0.10, 0.86)
	k.quad(rf, knee, trail, rb, paper)
	k.tri(knee, tip, trail, paper.darkened(0.05))
	k.quad(rf + Vector3(0.06, 0.02, 0.0), knee + Vector3(0, 0.02, 0.02), knee + Vector3(-0.03, 0.02, 0.24), rf + Vector3(0.06, 0.02, 0.22), red)
	k.tri(knee + Vector3(0, 0.02, 0.02), tip + Vector3(0, 0.015, 0), knee + Vector3(-0.03, 0.02, 0.24), red)
	for i in 5:                                          # printed fans
		var t := 0.16 + i * 0.17
		var p := rf.lerp(knee, t).lerp(rb.lerp(trail, t), 0.62) + Vector3(0, 0.022, 0)
		for j in 5:
			var a0 := PI + j * PI / 5
			var a1 := a0 + PI / 5
			k.tri(p, p + Vector3(cos(a0), 0, sin(a0)) * 0.17, p + Vector3(cos(a1), 0, sin(a1)) * 0.17, gold if j % 2 == 0 else red)
	for i in 3:
		var q := knee.lerp(tip, 0.24 + i * 0.22).lerp(trail.lerp(tip, 0.24 + i * 0.22), 0.5) + Vector3(0, 0.02, 0)
		for j in 4:
			var a0 := PI + j * PI / 4
			var a1 := a0 + PI / 4
			k.tri(q, q + Vector3(cos(a0), 0, sin(a0)) * (0.17 - i * 0.03), q + Vector3(cos(a1), 0, sin(a1)) * (0.17 - i * 0.03), gold if j % 2 == 0 else red)
	return k


## Tinker: friendly repair tug with an umbrella dish and a toolbox hull.
static func tinker() -> PaperKit:
	var k := PaperKit.new(45)
	var teal := Color("#2fa39b")
	var red := Color("#e5533f")
	H._hull(k, [[-0.90, 0.16, 0.12, -0.10, 0.8], [-0.66, 0.34, 0.26, -0.18, 0.8], [0.30, 0.36, 0.28, -0.18, 0.8], [0.62, 0.24, 0.18, -0.12, 0.8]], [[CREAM, CREAM, teal, teal.darkened(0.3)], [teal, CREAM, teal, teal.darkened(0.3)], [red, teal, teal, teal.darkened(0.3)]])
	H._canopy(k, -0.80, -0.20, 0.24, 0.23, 0.15, HullKit.GLASS, red)
	k.tube_y(Vector3(0, 0.24, 0.20), 0.40, 0.03, 0.03, 6, CREAM)
	for i in 10:
		var a0 := TAU * i / 10
		var a1 := TAU * (i + 1) / 10
		k.tri(Vector3(0, 0.78, 0.20), Vector3(cos(a0) * 0.66, 0.58, 0.20 + sin(a0) * 0.66), Vector3(cos(a1) * 0.66, 0.58, 0.20 + sin(a1) * 0.66), red if i % 2 == 0 else CREAM)
	k.both(func():
		k.box(Vector3(0.52, 0.0, -0.10), Vector3(0.24, 0.24, 0.52), HullKit.BRASS, HullKit.BRASS.lightened(0.15))
		k.quad(Vector3(0.46, 0.13, -0.40), Vector3(0.58, 0.13, -0.40), Vector3(0.66, 0.10, -0.98), Vector3(0.56, 0.10, -1.02), Color("#c6cee0"))
		k.tri(Vector3(0.52, 0.10, -0.98), Vector3(0.72, 0.10, -0.96), Vector3(0.74, 0.10, -1.20), Color("#c6cee0"))
		H._engine(k, 0.30, 0.02, 0.68, 0.13, 0.30, teal, red, ION))
	return k
