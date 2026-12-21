class_name BossKit
extends RefCounted
## The Blot and its splotches, the office shredder and the small paper cranes.

const H := preload("res://src/view/hull_kit.gd")
const CREAM := HullKit.CREAM
const INKY := HullKit.INKY


## One sheet of a splat: rounded arms of uneven length, thick cut edge, slightly domed.
static func splat(seed_value: int, r: float, arms: int, reach: float, c: Color, dome := 0.16) -> PaperKit:
	var k := PaperKit.new(600 + seed_value)
	k.stock = PaperKit.INK
	k.jitter = 0.02
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 97 + 13
	var n := arms * 10
	var len := []
	for i in arms:
		len.append(rng.randf_range(0.45, 1.0))
	var phase := rng.randf() * TAU
	var rim := PackedVector3Array()
	var mid := PackedVector3Array()
	for i in n:
		var a := phase + TAU * i / n
		var u := float(i) / 10.0
		var which := int(u) % arms
		var f := fposmod(u, 1.0) * 2.0 - 1.0
		var bulge := pow(maxf(0.0, 1.0 - f * f), 1.6)
		var rr := r * (1.0 + reach * float(len[which]) * bulge)
		rim.append(Vector3(cos(a) * rr, 0, sin(a) * rr))
		mid.append(Vector3(cos(a) * r * 0.58, dome, sin(a) * r * 0.58))
	for i in n:
		var j := (i + 1) % n
		k.quad(mid[i], mid[j], rim[j], rim[i], c)
		k.tri(Vector3(0, dome * 1.25, 0), mid[j], mid[i], c.lightened(0.05))
		k.quad(rim[i], rim[j], rim[j] - Vector3(0, 0.12, 0), rim[i] - Vector3(0, 0.12, 0), c.lightened(0.22))
	# a bead at the end of each arm
	for i in arms:
		if float(len[i]) > 0.72:
			var a := phase + TAU * (i + 0.5) / arms
			var d := Vector3(cos(a), 0, sin(a)) * r * (1.0 + reach * float(len[i]) + 0.20)
			k.ball(d - Vector3(0, 0.02, 0), r * 0.085, c)
	return k


const BLOT_SHEETS := [
	[1, 1.95, 11, 0.62, "#160818", -0.55], [2, 1.72, 9, 0.52, "#3a0b34", -0.28], [3, 1.44, 8, 0.46, "#7a1250", 0.02],
	[4, 1.14, 7, 0.40, "#c21a5c", 0.32], [5, 0.80, 6, 0.34, "#ff3f7c", 0.60]]
const SPLOTCH_SHEETS := [[11, 0.62, 7, 0.55, "#1c0a30", -0.18], [12, 0.48, 6, 0.46, "#6a1c8c", 0.06], [13, 0.31, 5, 0.40, "#c04cff", 0.26]]


static func eye(r: float, lid: Color) -> PaperKit:
	var k := PaperKit.new(620)
	k.stock = PaperKit.PAPER
	k.jitter = 0.0
	var rim := PaperKit.ring(Vector3.ZERO, r, r, 16, Vector3.AXIS_Y)
	k.poly(rim, Color("#fffaf0"))
	for i in 16:
		var j := (i + 1) % 16
		k.quad(rim[j], rim[i], rim[i] - Vector3(0, 0.10, 0), rim[j] - Vector3(0, 0.10, 0), Color("#d8c8d0"))
	# heavy lid, cut straight across for a scowl
	k.stock = PaperKit.INK
	var lid_pts := PackedVector3Array()
	for i in 9:
		var a := PI + PI * i / 8.0
		lid_pts.append(Vector3(cos(a) * r * 1.10, 0.06, sin(a) * r * 1.10 + r * -0.22))
	k.poly(lid_pts, lid)
	return k


static func pupil(r: float) -> PaperKit:
	var k := PaperKit.new(621)
	k.stock = PaperKit.INK
	k.jitter = 0.0
	k.poly(PaperKit.ring(Vector3.ZERO, r, r, 12, Vector3.AXIS_Y), Color("#1a0a1c"))
	k.stock = PaperKit.LAMP
	k.poly(PaperKit.ring(Vector3(-r * 0.32, 0.015, -r * 0.35), r * 0.28, r * 0.28, 8, Vector3.AXIS_Y), Color.WHITE)
	return k


static func maw() -> PaperKit:
	var k := PaperKit.new(622)
	k.stock = PaperKit.INK
	var pts := PackedVector3Array()
	for i in 13:
		var a := PI * i / 12.0
		pts.append(Vector3(cos(a) * 0.62, 0, sin(a) * 0.34))
	k.poly(pts, Color("#1a0514"))
	k.stock = PaperKit.PAPER
	for i in 6:
		var x := -0.52 + i * 0.208
		k.tri(Vector3(x - 0.10, 0.03, -0.01), Vector3(x + 0.10, 0.03, -0.01), Vector3(x, 0.03, 0.17), CREAM)
	return k


# ---------------------------------------------------------------- the shredder

static func shredder_body() -> PaperKit:
	var k := PaperKit.new(640)
	var grey := Color("#8d95ab")
	var org := Color("#ff9a3d")
	k.box(Vector3(0, 0, 0.35), Vector3(2.30, 0.86, 1.30), grey, grey.lightened(0.14))
	k.box(Vector3(0, 0.46, 0.35), Vector3(1.90, 0.10, 0.96), INKY.lightened(0.1))
	k.box(Vector3(0, 0.53, 0.55), Vector3(1.60, 0.06, 0.20), Color("#0c0e18"))
	# hazard collar round the mouth
	for i in 8:
		var x := -1.16 + i * 0.29
		k.quad(Vector3(x, 0.45, -0.32), Vector3(x + 0.29, 0.45, -0.32), Vector3(x + 0.35, 0.30, -0.62), Vector3(x + 0.06, 0.30, -0.62), org if i % 2 == 0 else INKY)
	k.both(func():
		k.quad(Vector3(1.15, 0.43, -0.30), Vector3(1.15, -0.43, -0.30), Vector3(1.42, -0.30, -1.02), Vector3(1.42, 0.26, -1.02), org)
		k.quad(Vector3(1.15, 0.43, -0.30), Vector3(1.42, 0.26, -1.02), Vector3(1.20, 0.30, -1.02), Vector3(0.95, 0.43, -0.30), org.lightened(0.15))
		H._lamp(k, Vector3(0.62, 0.52, 0.06), 0.13, Color("#ff3a3a"))
		H._engine(k, 0.72, 0.0, 1.00, 0.20, 0.36, grey.darkened(0.2), org))
	# the strips it has already chewed
	for i in 11:
		var x := -0.92 + i * 0.184
		var l := 0.9 + 0.35 * sin(i * 2.3)
		k.quad(Vector3(x - 0.055, -0.20, 1.0), Vector3(x + 0.055, -0.20, 1.0), Vector3(x + 0.055 + 0.10 * sin(i * 1.7), -0.34, 1.0 + l), Vector3(x - 0.055 + 0.10 * sin(i * 1.7), -0.34, 1.0 + l), CREAM if i % 3 != 1 else Color("#ffd98a"))
	k.mark_gun(Vector3(0, 0.1, -1.0))
	return k


static func shredder_roller() -> PaperKit:
	var k := PaperKit.new(641)
	k.stock = PaperKit.FOIL
	for d in 7:
		var x := -0.96 + d * 0.32
		var n := 8
		for i in n:
			var a0 := TAU * i / n + d * 0.35
			var a1 := TAU * (i + 0.55) / n + d * 0.35
			var p0 := Vector3(x - 0.07, sin(a0) * 0.20, cos(a0) * 0.20)
			var p1 := Vector3(x + 0.07, sin(a0) * 0.20, cos(a0) * 0.20)
			var q := Vector3(x, sin(a1) * 0.36, cos(a1) * 0.36)
			var a2 := TAU * (i + 1) / n + d * 0.35
			var p2 := Vector3(x + 0.07, sin(a2) * 0.20, cos(a2) * 0.20)
			var p3 := Vector3(x - 0.07, sin(a2) * 0.20, cos(a2) * 0.20)
			k.tri(p0, p1, q, Color("#e6edf6"))
			k.quad(p1, p2, p3, q, Color("#b9c4d6"))
	return k


# ---------------------------------------------------------------- small cranes

static func chick(tint: Color) -> PaperKit:
	var k := PaperKit.new(660)
	k.append_kit(FleetKit.crane_body(), tint)
	var wing := FleetKit.crane_wing()
	k.xf = Transform3D(Basis(Vector3.BACK, 0.35), Vector3(0.24, 0.36, 0.05))
	k.append_kit(wing, tint)
	k.xf = Transform3D(Basis(Vector3.BACK, -0.35) * Basis.from_scale(Vector3(-1, 1, 1)), Vector3(-0.24, 0.36, 0.05))
	k.append_kit(wing, tint)
	k.xf = Transform3D.IDENTITY
	return k


# ---------------------------------------------------------------- black hole

## One turning sheet of the hole: a ring with curling tails.
static func whirl(seed_value: int, r0: float, r1: float, arms: int, c: Color, c2: Color) -> PaperKit:
	var k := PaperKit.new(680 + seed_value)
	k.jitter = 0.03
	var n := arms * 8
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var f0 := fposmod(i / 8.0, 1.0)
		var f1 := fposmod((i + 1) / 8.0, 1.0)
		if f1 == 0.0: f1 = 1.0
		var o0 := lerpf(r1, r1 * 1.42, pow(f0, 1.7))
		var o1 := lerpf(r1, r1 * 1.42, pow(f1, 1.7))
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var col := c.lerp(c2, f0)
		k.quad(d0 * o0, d1 * o1, d1 * r0 - Vector3(0, 0.10, 0), d0 * r0 - Vector3(0, 0.10, 0), col)
		k.quad(d0 * o0, d1 * o1, d1 * o1 - Vector3(0, 0.05, 0), d0 * o0 - Vector3(0, 0.05, 0), CREAM)
	return k
