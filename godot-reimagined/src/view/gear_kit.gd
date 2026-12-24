class_name GearKit
extends RefCounted
## Mission gear, salvage, discoveries and shots. Everything here is folded in code.

const H := preload("res://src/view/hull_kit.gd")
const CREAM := HullKit.CREAM
const INKY := HullKit.INKY
const BRASS := HullKit.BRASS
const RED := Color("#e0483a")
const TEAL := Color("#2fa39b")
const BLUE := Color("#2f6fd6")
const KRAFT := Color("#c79a63")
const EDGE_DARK := Color("#141a30")


static func _y(p: Vector3, y: float) -> Vector3:
	return Vector3(p.x, y, p.z)


## A flat disc with visible thickness.
static func _pad(k: PaperKit, c: Vector3, r: float, n: int, thick: float, top: Color, side: Color, phase := 0.0) -> void:
	var rim := PaperKit.ring(c, r, r, n, Vector3.AXIS_Y, phase)
	k.poly(rim, top)
	for i in n:
		var j := (i + 1) % n
		k.quad(rim[j], rim[i], rim[i] - Vector3(0, thick, 0), rim[j] - Vector3(0, thick, 0), side)


## An annulus with thickness, optionally only part of the way round.
static func _band(k: PaperKit, c: Vector3, r0: float, r1: float, a0: float, a1: float, n: int, thick: float, cols: Array, side: Color) -> void:
	for i in n:
		var t0 := lerpf(a0, a1, i / float(n))
		var t1 := lerpf(a0, a1, (i + 1) / float(n))
		var d0 := Vector3(cos(t0), 0, sin(t0))
		var d1 := Vector3(cos(t1), 0, sin(t1))
		k.quad(c + d0 * r1, c + d1 * r1, c + d1 * r0, c + d0 * r0, cols[i % cols.size()])
		k.quad(c + d1 * r1, c + d0 * r1, c + d0 * r1 - Vector3(0, thick, 0), c + d1 * r1 - Vector3(0, thick, 0), side)
		k.quad(c + d0 * r0, c + d1 * r0, c + d1 * r0 - Vector3(0, thick, 0), c + d0 * r0 - Vector3(0, thick, 0), side.darkened(0.2))


# ---------------------------------------------------------------- pickups

## A Master Disk: gold foil, red star, a halo of cut rays.
static func disk() -> PaperKit:
	var k := PaperKit.new(501)
	k.stock = PaperKit.LAMP
	for i in 12:
		var a := TAU * i / 12
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * 0.075
		k.tri(d * 0.62 + s + Vector3(0, -0.10, 0), d * 0.62 - s + Vector3(0, -0.10, 0), d * (1.22 if i % 2 == 0 else 0.98) + Vector3(0, -0.10, 0), Color("#ffe9a0") if i % 2 == 0 else Color("#ffc24a"))
	k.stock = PaperKit.FOIL
	var gold := Color("#ffc530")
	k.card(PackedVector3Array([Vector3(-0.56, 0.08, -0.60), Vector3(0.46, 0.08, -0.60), Vector3(0.56, 0.08, -0.50), Vector3(0.56, 0.08, 0.60), Vector3(-0.56, 0.08, 0.60)]), 0.14, gold, gold.darkened(0.25))
	k.box(Vector3(0.02, 0.10, -0.40), Vector3(0.56, 0.05, 0.38), Color("#dfe6f0"))
	k.stock = PaperKit.PAPER
	k.quad(Vector3(0.10, 0.128, -0.54), Vector3(0.22, 0.128, -0.54), Vector3(0.22, 0.128, -0.28), Vector3(0.10, 0.128, -0.28), INKY)
	k.quad(Vector3(-0.42, 0.088, -0.02), Vector3(0.42, 0.088, -0.02), Vector3(0.42, 0.088, 0.56), Vector3(-0.42, 0.088, 0.56), CREAM)
	for i in 10:
		var a0 := -PI / 2 + TAU * i / 10
		var a1 := -PI / 2 + TAU * (i + 1) / 10
		var r0 := 0.23 if i % 2 == 0 else 0.095
		var r1 := 0.095 if i % 2 == 0 else 0.23
		var c := Vector3(0, 0.12, 0.27)
		k.tri(c, Vector3(cos(a0) * r0, 0.095, 0.27 + sin(a0) * r0), Vector3(cos(a1) * r1, 0.095, 0.27 + sin(a1) * r1), RED if i % 2 == 0 else RED.darkened(0.18))
	return k


static func alloy() -> PaperKit:
	var k := PaperKit.new(502)
	k.stock = PaperKit.FOIL
	var c := Color("#c4d3e8")
	for j in 2:
		var o := Vector3(-0.10 + j * 0.16, j * 0.19, 0.10 - j * 0.20)
		var a := [Vector3(-0.38, 0, -0.18), Vector3(0.38, 0, -0.18), Vector3(0.38, 0, 0.18), Vector3(-0.38, 0, 0.18)]
		var b := [Vector3(-0.28, 0.17, -0.11), Vector3(0.28, 0.17, -0.11), Vector3(0.28, 0.17, 0.11), Vector3(-0.28, 0.17, 0.11)]
		k.quad(b[0] + o, b[1] + o, b[2] + o, b[3] + o, c.lightened(0.25))
		for i in 4:
			var n := (i + 1) % 4
			k.quad(b[i] + o, b[n] + o, a[n] + o, a[i] + o, c if i % 2 == 0 else c.darkened(0.12))
	return k


static func circuits() -> PaperKit:
	var k := PaperKit.new(503)
	k.box(Vector3.ZERO, Vector3(0.66, 0.08, 0.66), Color("#2f9a63"))
	k.stock = PaperKit.FOIL
	for i in 4:
		var x := -0.24 + i * 0.16
		for s in [-1, 1]:
			k.box(Vector3(x, 0.02, 0.40 * s), Vector3(0.075, 0.06, 0.18), BRASS)
			k.box(Vector3(0.40 * s, 0.02, x), Vector3(0.18, 0.06, 0.075), BRASS)
	k.stock = PaperKit.PAPER
	k.box(Vector3(0, 0.09, 0), Vector3(0.36, 0.12, 0.36), INKY)
	H._lamp(k, Vector3(0, 0.155, 0), 0.09, Color("#6fe8f6"))
	return k


static func data() -> PaperKit:
	var k := PaperKit.new(504)
	for i in 3:
		var y := -0.22 + i * 0.17
		k.tube_y(Vector3(0, y, 0), 0.13, 0.36, 0.36, 12, Color("#8a63e0") if i % 2 == 0 else Color("#a98af0"))
		k.tube_y(Vector3(0, y + 0.13, 0), 0.04, 0.33, 0.33, 12, CREAM)
	H._lamp(k, Vector3(0, 0.30, 0), 0.10, Color("#ff9ad8"))
	return k


static func darts() -> PaperKit:
	var k := PaperKit.new(505)
	var one := ThingKit.paper_missile()
	for i in 3:
		k.xf = Transform3D(Basis(Vector3.UP, (i - 1) * 0.42), Vector3((i - 1) * 0.24, i * 0.03, absf(i - 1) * 0.10))
		k.append_kit(one)
	k.xf = Transform3D.IDENTITY
	k.box(Vector3(0, 0.02, 0.14), Vector3(0.70, 0.12, 0.13), RED)
	return k


# ---------------------------------------------------------------- mission objects

## Escape pod: a paper lantern with someone inside.
static func pod() -> PaperKit:
	var k := PaperKit.new(510)
	var orange := Color("#ff8a3c")
	var bands := []
	for i in 10:
		bands.append(orange if i % 2 == 0 else CREAM)
	var rings := []
	for q in [[-0.62, 0.16], [-0.44, 0.38], [-0.10, 0.50], [0.26, 0.46], [0.52, 0.26]]:
		rings.append(PaperKit.ring(Vector3(0, 0, q[0]), q[1], q[1] * 0.86, 10))
	k.loft(rings, bands)
	k.poly(rings[4], INKY)
	k.tube(Vector2.ZERO, 0.52, 0.70, 0.17, 0.22, 8, [INKY, INKY.lightened(0.12)], BRASS)
	# window and the pilot behind it
	k.ball(Vector3(0, 0.40, -0.06), 0.15, Color("#f3c9a0"))
	k.stock = PaperKit.CELLO
	var win := PaperKit.ring(Vector3(0, 0.40, -0.04), 0.27, 0.30, 8, Vector3.AXIS_Y)
	for i in 8:
		k.tri(Vector3(0, 0.66, -0.04), win[i], win[(i + 1) % 8], HullKit.GLASS)
	k.stock = PaperKit.PAPER
	_band(k, Vector3(0, 0.42, -0.04), 0.26, 0.34, 0, TAU, 10, 0.05, [CREAM], CREAM.darkened(0.2))
	H._lamp(k, Vector3(0, 0.47, 0.36), 0.075, Color("#ff5a4a"))
	k.both(func(): k.quad(Vector3(0.44, 0.02, 0.0), Vector3(0.80, 0.0, 0.26), Vector3(0.76, 0.0, 0.42), Vector3(0.40, 0.02, 0.34), INKY))
	return k


## Half of a signal relay. Two of these make the whole; torn ones drift apart.
static func relay_half() -> PaperKit:
	var k := PaperKit.new(511)
	_band(k, Vector3(0, 0, 0), 0.98, 1.62, -PI / 2, PI / 2, 9, 0.20, [Color("#5a74c8"), Color("#4a62b4"), Color("#5a74c8")], INKY)
	_band(k, Vector3(0, 0.05, 0), 1.18, 1.38, -PI / 2 + 0.06, PI / 2 - 0.06, 9, 0.05, [CREAM, RED], CREAM.darkened(0.2))
	# ribs towards the hub
	for a in [-0.95, 0.0, 0.95]:
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x)
		k.quad(d * 0.24 + s * 0.10, d * 1.02 + s * 0.08, d * 1.02 - s * 0.08, d * 0.24 - s * 0.10, BRASS)
	# a solar wing
	k.quad(Vector3(1.60, 0.02, -0.40), Vector3(2.50, 0.06, -0.46), Vector3(2.50, 0.06, 0.46), Vector3(1.60, 0.02, 0.40), Color("#2a3f86"))
	for i in 3:
		var x := 1.74 + i * 0.26
		k.quad(Vector3(x, 0.075, -0.36), Vector3(x + 0.18, 0.08, -0.37), Vector3(x + 0.18, 0.08, 0.37), Vector3(x, 0.075, 0.36), Color("#7fb0ff"))
	# torn edge: pale fibres along the cut
	for i in 7:
		var z := -1.55 + i * 0.52
		if absf(z) < 0.9: continue
		k.tri(Vector3(0.02, 0.03, z - 0.16), Vector3(-0.16, 0.02, z), Vector3(0.02, 0.03, z + 0.16), CREAM)
	return k


static func relay_core() -> PaperKit:
	var k := PaperKit.new(512)
	k.tube_y(Vector3(0, -0.16, 0), 0.34, 0.34, 0.28, 8, INKY)
	k.tube_y(Vector3(0, 0.18, 0), 0.62, 0.05, 0.04, 6, CREAM)
	for i in 10:
		var a0 := TAU * i / 10
		var a1 := TAU * (i + 1) / 10
		k.tri(Vector3(0, 0.42, 0), Vector3(cos(a0) * 0.58, 0.72, sin(a0) * 0.58), Vector3(cos(a1) * 0.58, 0.72, sin(a1) * 0.58), CREAM if i % 2 == 0 else Color("#e8d9b8"))
	return k


static func lamp_ball(c := Color("#ff5a4a"), r := 0.16) -> PaperKit:
	var k := PaperKit.new(513)
	k.stock = PaperKit.LAMP
	k.ball(Vector3.ZERO, r, c)
	return k


## A drum on a spring collar: striped so it cannot be mistaken for scenery.
static func bumper() -> PaperKit:
	var k := PaperKit.new(541)
	_pad(k, Vector3(0, -0.16, 0), 0.80, 16, 0.42, INKY, EDGE_DARK)
	_band(k, Vector3(0, 0.02, 0), 0.62, 1.0, 0.0, TAU, 16, 0.20, [RED, CREAM], RED.darkened(0.35))
	_pad(k, Vector3(0, 0.16, 0), 0.62, 16, 0.20, Color("#ffd23f"), Color("#c98a1c"), PI / 16)
	_pad(k, Vector3(0, 0.24, 0), 0.40, 16, 0.10, CREAM, KRAFT)
	k.stock = PaperKit.LAMP
	_pad(k, Vector3(0, 0.29, 0), 0.20, 12, 0.06, Color("#fff2b0"), Color("#ffc24a"))
	return k


## Mail terminal: a landing pad and a very large letter box.
static func terminal() -> PaperKit:
	var k := PaperKit.new(514)
	_pad(k, Vector3(0, -0.70, 0), 2.55, 16, 0.26, Color("#38508f"), INKY)
	_band(k, Vector3(0, -0.66, 0), 1.72, 2.10, 0, TAU, 24, 0.03, [CREAM, Color("#f2a63a")], CREAM.darkened(0.2))
	_band(k, Vector3(0, -0.67, 0), 0.92, 1.02, 0, TAU, 20, 0.02, [Color("#8fb4ff")], INKY)
	# letter box
	k.tube_y(Vector3(0, -0.70, -1.5), 0.55, 0.16, 0.16, 6, INKY)
	k.box(Vector3(0, 0.12, -1.5), Vector3(1.10, 0.62, 0.80), RED, RED.lightened(0.1))
	for i in 6:
		var a0 := PI * i / 6
		var a1 := PI * (i + 1) / 6
		k.quad(Vector3(-0.55, 0.43 + sin(a0) * 0.34, -1.5 + cos(a0) * 0.40), Vector3(0.55, 0.43 + sin(a0) * 0.34, -1.5 + cos(a0) * 0.40), Vector3(0.55, 0.43 + sin(a1) * 0.34, -1.5 + cos(a1) * 0.40), Vector3(-0.55, 0.43 + sin(a1) * 0.34, -1.5 + cos(a1) * 0.40), RED.lightened(0.12 if i % 2 == 0 else 0.04))
	k.box(Vector3(0, 0.30, -1.09), Vector3(0.74, 0.10, 0.04), INKY)
	k.quad(Vector3(-0.30, 0.20, -1.06), Vector3(0.30, 0.20, -1.06), Vector3(0.30, 0.02, -0.98), Vector3(-0.30, 0.02, -0.98), CREAM)
	k.tube_y(Vector3(0.62, 0.30, -1.5), 0.62, 0.035, 0.035, 5, BRASS)
	k.quad(Vector3(0.62, 0.92, -1.5), Vector3(1.10, 0.86, -1.42), Vector3(1.10, 0.62, -1.42), Vector3(0.62, 0.66, -1.5), Color("#ffd23f"))
	return k


const BLOCK_TINTS := ["#e5533f", "#f2a63a", "#58b368", "#3f86d8", "#9a63d8"]

## Numbered memory block. The digit is printed by the view.
static func block(tint := Color("#3f86d8")) -> PaperKit:
	var k := PaperKit.new(515)
	k.box(Vector3.ZERO, Vector3(1.20, 1.20, 1.20), tint, tint.lightened(0.10))
	k.box(Vector3(0, 0.61, 0), Vector3(0.94, 0.03, 0.94), CREAM)
	for s in [-1, 1]:
		k.box(Vector3(0, 0, 0.61 * s), Vector3(0.90, 0.90, 0.03), CREAM.darkened(0.05))
		k.box(Vector3(0.61 * s, 0, 0), Vector3(0.03, 0.90, 0.90), CREAM.darkened(0.08))
	k.stock = PaperKit.FOIL
	for i in 4:
		var x := -0.42 + i * 0.28
		k.box(Vector3(x, -0.66, 0.40), Vector3(0.12, 0.16, 0.10), BRASS)
		k.box(Vector3(x, -0.66, -0.40), Vector3(0.12, 0.16, 0.10), BRASS)
	return k


# ---------------------------------------------------------------- discoveries

static func cache() -> PaperKit:
	var k := PaperKit.new(520)
	k.box(Vector3(0, -0.10, 0), Vector3(1.30, 0.80, 1.05), KRAFT, KRAFT.darkened(0.5))
	for s in [-1.0, 1.0]:
		k.quad(Vector3(-0.65, 0.30, 0.52 * s), Vector3(0.65, 0.30, 0.52 * s), Vector3(0.60, 0.46, 0.98 * s), Vector3(-0.60, 0.46, 0.98 * s), KRAFT.lightened(0.12))
		k.quad(Vector3(0.65 * s, 0.30, -0.52), Vector3(0.65 * s, 0.30, 0.52), Vector3(1.05 * s, 0.44, 0.46), Vector3(1.05 * s, 0.44, -0.46), KRAFT.lightened(0.05))
	k.box(Vector3(0, -0.10, 0), Vector3(0.24, 0.81, 1.07), Color("#e8c890"))
	k.xf = Transform3D(Basis(Vector3.RIGHT, -0.4).scaled(Vector3.ONE * 1.5), Vector3(0, 0.52, 0))
	k.append_kit(ThingKit.credit_star())
	k.xf = Transform3D.IDENTITY
	return k


static func lost() -> PaperKit:
	var k := PaperKit.new(521)
	var steel := Color("#7f93b8")
	k.box(Vector3(0, 0, 0), Vector3(0.96, 0.92, 1.50), steel, steel.lightened(0.10))
	for i in 3:
		var z := -0.48 + i * 0.48
		k.box(Vector3(0, 0.47, z), Vector3(0.80, 0.04, 0.38), steel.darkened(0.14))
		k.box(Vector3(0, 0.51, z), Vector3(0.24, 0.05, 0.07), BRASS)
	k.box(Vector3(0, 0.68, 0.0), Vector3(0.78, 0.46, 0.36), steel.lightened(0.16), INKY)
	for i in 4:
		k.quad(Vector3(-0.32, 0.86, -0.11 + i * 0.075), Vector3(0.32, 0.86, -0.11 + i * 0.075), Vector3(0.30, 1.16 + 0.04 * (i % 2), -0.13 + i * 0.075), Vector3(-0.30, 1.12, -0.13 + i * 0.075), [CREAM, Color("#ffd98a"), Color("#a8d8ff"), CREAM][i])
	return k


static func quarantine() -> PaperKit:
	var k := PaperKit.new(522)
	var yel := Color("#ffcf33")
	k.box(Vector3.ZERO, Vector3(1.24, 0.96, 1.24), INKY, INKY.lightened(0.06))
	for i in 4:
		var x := -0.62 + i * 0.31
		k.quad(Vector3(x, 0.49, 0.62), Vector3(x + 0.155, 0.49, 0.62), Vector3(x + 0.31, 0.49, 0.40), Vector3(x + 0.155, 0.49, 0.40), yel)
		k.quad(Vector3(x, 0.49, -0.40), Vector3(x + 0.155, 0.49, -0.40), Vector3(x + 0.31, 0.49, -0.62), Vector3(x + 0.155, 0.49, -0.62), yel)
		k.quad(Vector3(x, 0.20, 0.63), Vector3(x + 0.155, 0.20, 0.63), Vector3(x + 0.31, -0.10, 0.63), Vector3(x + 0.155, -0.10, 0.63), yel)
	k.box(Vector3(0, 0.55, 0), Vector3(0.46, 0.12, 0.40), yel, yel.lightened(0.2))
	_band(k, Vector3(0, 0.58, -0.20), 0.12, 0.20, PI, TAU, 6, 0.08, [Color("#d8e0ee")], INKY)
	k.stock = PaperKit.INK
	k.ball(Vector3(0.70, -0.20, 0.30), 0.22, Color("#c42a7a"))
	k.ball(Vector3(0.50, -0.42, 0.66), 0.15, Color("#8c1f6a"))
	return k


## A pressed star-moth, the fossil in Deep Survey.
static func moth() -> PaperKit:
	var k := PaperKit.new(523)
	_pad(k, Vector3(0, -0.12, 0), 1.45, 14, 0.12, Color("#efe2c2"), KRAFT)
	var a := Color("#b98a4c")
	var b := Color("#8a5c34")
	k.both(func():
		k.blade(Vector3(0.05, 0.02, -0.45), Vector3(0.05, 0.02, 0.06), Vector3(1.18, 0.10, -0.72), 0.06, a, b, 0.7)
		k.blade(Vector3(0.05, 0.02, 0.0), Vector3(0.05, 0.02, 0.48), Vector3(0.84, 0.08, 0.78), 0.05, b, a, 0.66)
		k.poly(PaperKit.ring(Vector3(0.70, 0.14, -0.46), 0.12, 0.12, 8, Vector3.AXIS_Y), CREAM)
		k.poly(PaperKit.ring(Vector3(0.70, 0.15, -0.46), 0.06, 0.06, 8, Vector3.AXIS_Y), INKY)
		k.quad(Vector3(0.02, 0.10, -0.58), Vector3(0.05, 0.10, -0.58), Vector3(0.36, 0.12, -1.02), Vector3(0.32, 0.12, -1.04), b))
	H._hull(k, [[-0.62, 0.05, 0.12, 0.0], [-0.44, 0.10, 0.17, 0.0], [0.10, 0.09, 0.16, 0.0], [0.70, 0.03, 0.08, 0.0]], [[a, b, b, b], [b, a, a, a], [a, b, b, b]])
	return k


## A cardboard cut-out pretending to be a signal.
static func decoy() -> PaperKit:
	var k := PaperKit.new(524)
	k.box(Vector3(0, -0.2, 0), Vector3(1.2, 0.5, 1.2), KRAFT)
	for i in 10:
		var a0 := -PI / 2 + TAU * i / 10
		var a1 := -PI / 2 + TAU * (i + 1) / 10
		var r0 := 0.95 if i % 2 == 0 else 0.42
		var r1 := 0.42 if i % 2 == 0 else 0.95
		k.tri(Vector3(0, 0.30, 0), Vector3(cos(a0) * r0, 0.22, sin(a0) * r0), Vector3(cos(a1) * r1, 0.22, sin(a1) * r1), Color("#ffd23f") if i % 2 == 0 else Color("#ff9a3c"))
	for s in [-1, 1]:
		var d := Vector3(0.36, 0, 0.36 * s)
		var w := Vector3(0.07, 0, -0.07 * s)
		k.quad(-d + w + Vector3(0, 0.36, 0), d + w + Vector3(0, 0.36, 0), d - w + Vector3(0, 0.36, 0), -d - w + Vector3(0, 0.36, 0), RED)
	return k


# ---------------------------------------------------------------- ink cloud

static func cloud_layer(v: int, r: float, c: Color) -> PaperKit:
	var k := PaperKit.new(530 + v)
	k.stock = PaperKit.INK
	k.jitter = 0.0
	var n := 40
	var rim := PackedVector3Array()
	for i in n:
		var a := TAU * i / n
		var lobes := absf(sin(a * (3.5 + v * 0.5) + v)) * 0.20 + absf(sin(a * (6.0 - v) + v * 2.0)) * 0.10
		rim.append(Vector3(cos(a), 0, sin(a)) * r * (0.74 + lobes))
	k.poly(rim, c)
	for i in n:
		var j := (i + 1) % n
		k.quad(rim[j], rim[i], rim[i] - Vector3(0, 0.10, 0), rim[j] - Vector3(0, 0.10, 0), c.lightened(0.10))
	return k


# ---------------------------------------------------------------- shots
# Every shot is a small sticker: a dark backing cut slightly larger than the bright face,
# so it reads on pale paper and on deep space alike. Length runs along -Z.

static func _sticker(k: PaperKit, pts: Array, face: Color, back := EDGE_DARK, grow := 0.05, lit := true, core := Color(0, 0, 0, 0)) -> void:
	var mid := Vector2.ZERO
	for p: Vector2 in pts:
		mid += p / pts.size()
	var under := PackedVector3Array()
	var top := PackedVector3Array()
	var inner := PackedVector3Array()
	for p: Vector2 in pts:
		var o := p + (p - mid).normalized() * grow
		under.append(Vector3(o.x, -0.03, o.y))
		top.append(Vector3(p.x, 0.02, p.y))
		var q := mid + (p - mid) * 0.52
		inner.append(Vector3(q.x, 0.045, q.y))
	k.stock = PaperKit.NOCREASE
	k.poly(under, back)
	k.stock = PaperKit.LAMP if lit else PaperKit.PAPER
	k.poly(top, face)
	if core.a > 0.0:
		k.poly(inner, core)


static func shot(kind: String) -> PaperKit:
	var k := PaperKit.new(540)
	k.jitter = 0.0
	match kind:
		"staple":
			_sticker(k, [Vector2(-0.075, -0.34), Vector2(0, -0.44), Vector2(0.075, -0.34), Vector2(0.075, 0.30), Vector2(-0.075, 0.30)], Color("#8ff3ff"), Color("#0f2a52"), 0.05, true, Color("#ffffff"))
		"punch":
			_sticker(k, _round(0.13, 8), Color("#a8fff0"), Color("#0f3a52"), 0.05, true, Color("#ffffff"))
		"press":
			_sticker(k, [Vector2(-0.24, -0.20), Vector2(0, -0.40), Vector2(0.24, -0.20), Vector2(0.20, 0.24), Vector2(-0.20, 0.24)], Color("#ffe066"), Color("#5a2410"), 0.07, true, Color("#ffffff"))
		"stitch":
			_sticker(k, [Vector2(-0.06, -0.30), Vector2(0, -0.42), Vector2(0.06, -0.30), Vector2(0.05, 0.34), Vector2(-0.05, 0.34)], Color("#ff5a66"), Color("#3a0a20"), 0.055, true, Color("#ffd9d0"))
		"scrap":
			_sticker(k, [Vector2(-0.16, -0.10), Vector2(0.02, -0.30), Vector2(0.17, -0.02), Vector2(0.06, 0.22), Vector2(-0.12, 0.16)], Color("#ff7a35"), Color("#3a1410"), 0.055, true, Color("#ffd9a0"))
		"needle":
			_sticker(k, [Vector2(-0.05, -0.20), Vector2(0, -0.50), Vector2(0.05, -0.20), Vector2(0.03, 0.34), Vector2(-0.03, 0.34)], Color("#c79bff"), Color("#1c1040"), 0.055, true, Color("#ffffff"))
		"kite":
			_sticker(k, [Vector2(0, -0.28), Vector2(0.17, -0.04), Vector2(0, 0.30), Vector2(-0.17, -0.04)], Color("#ffb02e"), Color("#3a1a10"), 0.055, true, Color("#fff0b0"))
		"lantern":
			_sticker(k, _round(0.25, 10), Color("#ff8a2c"), Color("#4a1610"), 0.07, true, Color("#fff1a6"))
		"lance":
			_sticker(k, [Vector2(-0.07, -0.34), Vector2(0, -0.66), Vector2(0.07, -0.34), Vector2(0.05, 0.42), Vector2(-0.05, 0.42)], Color("#ffd978"), Color("#3a1450"), 0.06, true, Color("#ffffff"))
		"stamp":
			_sticker(k, [Vector2(-0.17, -0.17), Vector2(0.17, -0.17), Vector2(0.17, 0.17), Vector2(-0.17, 0.17)], Color("#6fa8ff"), Color("#0c1840"), 0.055, true, Color("#ffffff"))
		"sentry":
			_sticker(k, _round(0.15, 8), Color("#ff5548"), Color("#3a0a14"), 0.065, true, Color("#ffd0b0"))
		"glob":
			_sticker(k, _round(0.30, 12), Color("#ff3f8a"), Color("#22081f"), 0.10, true, Color("#ffc2dc"))
		"feather":
			_sticker(k, [Vector2(0, -0.42), Vector2(0.11, -0.12), Vector2(0.07, 0.24), Vector2(0, 0.38), Vector2(-0.07, 0.24), Vector2(-0.11, -0.12)], Color("#ffe9b0"), Color("#5a1a2c"), 0.055, true, Color("#ff7a5c"))
		"strip":
			_sticker(k, [Vector2(-0.07, -0.36), Vector2(0.07, -0.36), Vector2(0.07, 0.36), Vector2(-0.07, 0.36)], Color("#fff0d0"), Color("#4a2410"), 0.055, true, Color("#ff9a3d"))
		_:
			_sticker(k, _round(0.14, 8), Color.WHITE)
	return k


static func _round(r: float, n: int) -> Array:
	var out := []
	for i in n:
		out.append(Vector2(cos(TAU * i / n), sin(TAU * i / n)) * r)
	return out
