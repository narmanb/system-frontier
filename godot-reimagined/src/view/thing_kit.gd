class_name ThingKit
extends RefCounted
## Everything afloat that is not a ship: lost files, pickups, gates, stations, rocks, markers.

const H := preload("res://src/view/hull_kit.gd")
const CREAM := HullKit.CREAM
const COAL := HullKit.COAL
const BRASS := HullKit.BRASS
const KRAFT := Color("#c79a63")
const RED := Color("#e0483a")
const TEAL := Color("#2fa39b")
const BLUE := Color("#2f6fd6")


# ---------------------------------------------------------------- lost files

static func file_letter() -> PaperKit:
	var k := PaperKit.new(61)
	var z := 0.44
	k.box(Vector3(0, 0, 0), Vector3(1.02, 0.07, 0.70), CREAM)
	k.quad(Vector3(-0.51, 0.04, -0.35), Vector3(0.51, 0.04, -0.35), Vector3(0.04, 0.09, 0.06), Vector3(-0.04, 0.09, 0.06), CREAM.lightened(0.3))
	k.tri(Vector3(-0.51, 0.04, 0.35), Vector3(-0.02, 0.06, 0.02), Vector3(0.51, 0.04, 0.35), CREAM.darkened(0.06))
	k.poly(PaperKit.ring(Vector3(0, 0.105, 0.05), 0.12, 0.12, 9, Vector3.AXIS_Y), RED)
	for i in 6:
		var x := -0.46 + i * 0.17
		k.quad(Vector3(x, 0.042, 0.30), Vector3(x + 0.08, 0.042, 0.30), Vector3(x + 0.06, 0.042, 0.35), Vector3(x - 0.02, 0.042, 0.35), RED if i % 2 == 0 else BLUE)
	return k


static func file_picture() -> PaperKit:
	var k := PaperKit.new(62)
	k.box(Vector3.ZERO, Vector3(0.92, 0.08, 0.80), CREAM)
	k.quad(Vector3(-0.38, 0.05, -0.32), Vector3(0.38, 0.05, -0.32), Vector3(0.38, 0.05, 0.18), Vector3(-0.38, 0.05, 0.18), Color("#5cc4e6"))
	k.poly(PaperKit.ring(Vector3(0.18, 0.058, -0.16), 0.09, 0.09, 10, Vector3.AXIS_Y), Color("#ffd23f"))
	k.tri(Vector3(-0.38, 0.06, 0.18), Vector3(-0.12, 0.09, -0.16), Vector3(0.14, 0.06, 0.18), Color("#3f8f5f"))
	k.tri(Vector3(-0.06, 0.066, 0.18), Vector3(0.18, 0.09, -0.06), Vector3(0.38, 0.066, 0.18), Color("#5fb06f"))
	return k


static func file_record() -> PaperKit:
	var k := PaperKit.new(63)
	for i in 16:
		var a0 := TAU * i / 16
		var a1 := TAU * (i + 1) / 16
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		k.stock = PaperKit.NOCREASE
		k.quad(d0 * 0.22 + Vector3(0, 0.05, 0), d1 * 0.22 + Vector3(0, 0.05, 0), d1 * 0.50 + Vector3(0, 0.03, 0), d0 * 0.50 + Vector3(0, 0.03, 0), Color("#5d5688") if i % 4 < 2 else Color("#443e6c"))
		k.quad(d0 * 0.34 + Vector3(0, 0.048, 0), d1 * 0.34 + Vector3(0, 0.048, 0), d1 * 0.36 + Vector3(0, 0.046, 0), d0 * 0.36 + Vector3(0, 0.046, 0), Color("#8f88bc"))
		k.quad(d0 * 0.50 + Vector3(0, 0.03, 0), d1 * 0.50 + Vector3(0, 0.03, 0), d1 * 0.50 - Vector3(0, 0.04, 0), d0 * 0.50 - Vector3(0, 0.04, 0), COAL)
		k.stock = PaperKit.PAPER
		k.tri(Vector3(0, 0.06, 0), d0 * 0.22 + Vector3(0, 0.055, 0), d1 * 0.22 + Vector3(0, 0.055, 0), Color("#ef5d8f") if i % 2 == 0 else Color("#ffb7c8"))
	k.poly(PaperKit.ring(Vector3(0, 0.07, 0), 0.04, 0.04, 6, Vector3.AXIS_Y), COAL)
	return k


static func file_ledger() -> PaperKit:
	var k := PaperKit.new(64)
	k.box(Vector3(0, 0.05, 0), Vector3(0.68, 0.24, 0.86), Color("#f4ecd6"))
	k.box(Vector3(0.0, 0.185, 0), Vector3(0.78, 0.045, 0.94), TEAL)
	k.box(Vector3(0.0, -0.085, 0), Vector3(0.78, 0.045, 0.94), TEAL.darkened(0.15))
	k.box(Vector3(-0.37, 0.05, 0), Vector3(0.06, 0.29, 0.94), TEAL.darkened(0.10))
	k.quad(Vector3(-0.18, 0.212, -0.26), Vector3(0.26, 0.212, -0.26), Vector3(0.26, 0.212, 0.0), Vector3(-0.18, 0.212, 0.0), CREAM)
	k.quad(Vector3(-0.12, 0.216, -0.18), Vector3(0.20, 0.216, -0.18), Vector3(0.20, 0.216, -0.14), Vector3(-0.12, 0.216, -0.14), COAL)
	k.quad(Vector3(-0.12, 0.216, -0.10), Vector3(0.12, 0.216, -0.10), Vector3(0.12, 0.216, -0.06), Vector3(-0.12, 0.216, -0.06), COAL)
	k.tri(Vector3(0.12, 0.18, 0.46), Vector3(0.22, 0.18, 0.46), Vector3(0.17, 0.10, 0.64), RED)
	return k


static func file_block() -> PaperKit:
	# a wooden type block carrying an arrow glyph
	var k := PaperKit.new(65)
	k.box(Vector3.ZERO, Vector3(0.66, 0.50, 0.66), Color("#e2a55a"), Color("#f0bd77"))
	var y := 0.275
	k.poly(PackedVector3Array([Vector3(0, y, -0.24), Vector3(0.22, y, 0.02), Vector3(0.09, y, 0.02), Vector3(0.09, y, 0.23), Vector3(-0.09, y, 0.23), Vector3(-0.09, y, 0.02), Vector3(-0.22, y, 0.02)]), COAL)
	return k


static func file_parcel() -> PaperKit:
	var k := PaperKit.new(66)
	k.box(Vector3.ZERO, Vector3(0.80, 0.44, 0.62), KRAFT, KRAFT.lightened(0.12))
	k.box(Vector3(0, 0.004, 0), Vector3(0.82, 0.45, 0.07), RED)
	k.box(Vector3(0.10, 0.004, 0), Vector3(0.07, 0.45, 0.64), RED)
	for s in [-1.0, 1.0]:
		k.tri(Vector3(0.10, 0.24, 0), Vector3(0.10 + s * 0.22, 0.33, -0.12), Vector3(0.10 + s * 0.20, 0.27, 0.08), RED.lightened(0.12))
	return k


static func file_chart() -> PaperKit:
	# a half-unfolded star chart
	var k := PaperKit.new(67)
	var pale := Color("#26407e")
	for i in 4:
		var x0 := -0.56 + i * 0.28
		var y0 := 0.02 if i % 2 == 0 else 0.16
		var y1 := 0.16 if i % 2 == 0 else 0.02
		k.quad(Vector3(x0, y0, -0.40), Vector3(x0 + 0.28, y1, -0.40), Vector3(x0 + 0.28, y1, 0.40), Vector3(x0, y0, 0.40), pale if i % 2 == 0 else pale.lightened(0.10))
		for j in 2:
			var p := Vector3(x0 + 0.14, 0.105, -0.20 + j * 0.34 + i * 0.05)
			k.poly(PaperKit.ring(p, 0.030, 0.030, 5, Vector3.AXIS_Y), Color("#ffe19c"))
	k.quad(Vector3(-0.40, 0.112, -0.18), Vector3(0.38, 0.112, 0.20), Vector3(0.38, 0.112, 0.225), Vector3(-0.40, 0.112, -0.155), Color("#9fd0f5"))
	return k


const FILES := ["file_letter", "file_picture", "file_record", "file_ledger", "file_block", "file_parcel", "file_chart"]


## Two crossed hoops that mark a file as salvageable.
static func hoop(c := Color("#ffe19c"), r := 0.86) -> PaperKit:
	var k := PaperKit.new(68)
	k.stock = PaperKit.NOCREASE
	for i in 28:
		if i % 7 == 6:
			continue
		var a0 := TAU * i / 28
		var a1 := TAU * (i + 1) / 28
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		k.quad(d0 * r, d1 * r, d1 * (r - 0.055), d0 * (r - 0.055), c)
	return k


# ---------------------------------------------------------------- pickups and shots

static func credit_star() -> PaperKit:
	var k := PaperKit.new(70)
	k.stock = PaperKit.FOIL
	k.jitter = 0.0
	var gold := Color("#ffcb3a")
	for i in 10:
		var a0 := -PI / 2 + TAU * i / 10
		var a1 := -PI / 2 + TAU * (i + 1) / 10
		var r0 := 0.34 if i % 2 == 0 else 0.15
		var r1 := 0.15 if i % 2 == 0 else 0.34
		var c := gold if i % 2 == 0 else gold.darkened(0.22)
		k.tri(Vector3(0, 0.09, 0), Vector3(cos(a0) * r0, 0, sin(a0) * r0), Vector3(cos(a1) * r1, 0, sin(a1) * r1), c)
		k.tri(Vector3(0, -0.09, 0), Vector3(cos(a0) * r0, 0, sin(a0) * r0), Vector3(cos(a1) * r1, 0, sin(a1) * r1), c)
	return k


static func fuel_can() -> PaperKit:
	var k := PaperKit.new(71)
	k.tube(Vector2.ZERO, -0.34, 0.34, 0.20, 0.20, 8, [Color("#3fb6ff"), Color("#5cc4ff")], CREAM)
	k.tube(Vector2.ZERO, -0.10, 0.10, 0.215, 0.215, 8, [CREAM])
	k.poly(PaperKit.ring(Vector3(0, 0, -0.34), 0.20, 0.20, 8), CREAM)
	return k


static func repair_roll() -> PaperKit:
	var k := PaperKit.new(72)
	for i in 14:
		var a0 := TAU * i / 14
		var a1 := TAU * (i + 1) / 14
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		k.quad(d0 * 0.34 + Vector3(0, 0.12, 0), d1 * 0.34 + Vector3(0, 0.12, 0), d1 * 0.15 + Vector3(0, 0.12, 0), d0 * 0.15 + Vector3(0, 0.12, 0), Color("#ff8b7a") if i % 2 == 0 else CREAM)
		k.quad(d0 * 0.34 + Vector3(0, 0.12, 0), d1 * 0.34 + Vector3(0, 0.12, 0), d1 * 0.34 - Vector3(0, 0.12, 0), d0 * 0.34 - Vector3(0, 0.12, 0), Color("#ef5d62"))
	k.quad(Vector3(0.30, 0.10, 0.10), Vector3(0.62, 0.02, 0.30), Vector3(0.56, 0.02, 0.44), Vector3(0.24, 0.10, 0.24), CREAM)
	return k


static func paper_missile() -> PaperKit:
	var k := PaperKit.new(73)
	var nose := Vector3(0, 0.02, -0.52)
	k.both(func():
		k.tri(nose, Vector3(0.24, 0.05, 0.30), Vector3(0.04, 0.02, 0.32), CREAM)
		k.tri(nose, Vector3(0.04, 0.02, 0.32), Vector3(0, -0.12, 0.30), RED)
		k.tri(nose + Vector3(0, 0.01, 0.0), Vector3(0.10, 0.045, -0.12), Vector3(0.02, 0.03, -0.10), RED))
	k.mark_jet(Vector3(0, 0, 0.32), 0.07)
	return k


static func mine() -> PaperKit:
	var k := PaperKit.new(74)
	k.ball(Vector3.ZERO, 0.34, Color("#3a3f5c"), 0.0, 1)
	for i in 6:
		var a := TAU * i / 6
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * 0.05
		k.tri(d * 0.28 + s, d * 0.28 - s, d * 0.60, RED)
	k.tri(Vector3(0.05, 0.28, 0), Vector3(-0.05, 0.28, 0.03), Vector3(0, 0.56, 0), RED)
	return k


# ---------------------------------------------------------------- navigation

## The exit: space folded through a punched hole. An octagonal frame with hinged flaps.
static func gate() -> PaperKit:
	var k := PaperKit.new(75)
	var frame := Color("#f3e3bf")
	var ink := HullKit.INKY
	for i in 8:
		var a0 := TAU * (i - 0.5) / 8
		var a1 := TAU * (i + 0.5) / 8
		var am := TAU * i / 8
		var o0 := Vector3(cos(a0), 0, sin(a0)) * 2.35
		var o1 := Vector3(cos(a1), 0, sin(a1)) * 2.35
		var m0 := Vector3(cos(a0), 0, sin(a0)) * 2.02 + Vector3(0, 0.22, 0)
		var m1 := Vector3(cos(a1), 0, sin(a1)) * 2.02 + Vector3(0, 0.22, 0)
		var i0 := Vector3(cos(a0), 0, sin(a0)) * 1.72
		var i1 := Vector3(cos(a1), 0, sin(a1)) * 1.72
		k.quad(o0, o1, m1, m0, frame if i % 2 == 0 else ink)
		k.quad(m0, m1, i1, i0, frame.darkened(0.12) if i % 2 == 0 else ink.lightened(0.10))
		k.quad(o0, o1, o1 - Vector3(0, 0.26, 0), o0 - Vector3(0, 0.26, 0), frame.darkened(0.25))
		k.quad(i0, i1, i1 - Vector3(0, 0.30, 0), i0 - Vector3(0, 0.30, 0), BRASS)
		# flaps folded back out of the hole
		var d := Vector3(cos(am), 0, sin(am))
		var s := Vector3(-d.z, 0, d.x)
		k.tri(d * 2.18 + s * 0.52 + Vector3(0, 0.02, 0), d * 2.18 - s * 0.52 + Vector3(0, 0.02, 0), d * 3.05 + Vector3(0, 0.42, 0), BRASS if i % 2 == 0 else RED)
		H._lamp(k, d * 1.90 + Vector3(0, 0.225, 0), 0.075, Color("#6fe8f6") if i % 2 == 0 else Color("#ffe19c"))
	return k


static func beacon(c := Color("#ff8a4c")) -> PaperKit:
	var k := PaperKit.new(76)
	k.tube_y(Vector3(0, -0.55, 0), 0.30, 0.34, 0.20, 8, HullKit.INKY)
	k.tube_y(Vector3(0, -0.25, 0), 0.55, 0.075, 0.055, 6, CREAM)
	for i in 4:
		var a := TAU * i / 4 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x)
		k.quad(d * 0.14 + s * 0.10 - Vector3(0, 0.30, 0), d * 0.78 + s * 0.16 - Vector3(0, 0.36, 0), d * 0.78 - s * 0.16 - Vector3(0, 0.36, 0), d * 0.14 - s * 0.10 - Vector3(0, 0.30, 0), Color("#35519a") if i % 2 == 0 else Color("#4a6cc0"))
	k.stock = PaperKit.LAMP
	k.ball(Vector3(0, 0.42, 0), 0.17, c)
	return k


## Checkpoint hoop for races: a pennant ring you fly through.
static func race_ring(c := RED) -> PaperKit:
	var k := PaperKit.new(77)
	for i in 20:
		var a0 := TAU * i / 20
		var a1 := TAU * (i + 1) / 20
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var col := c if i % 2 == 0 else CREAM
		k.quad(d0 * 1.95, d1 * 1.95, d1 * 1.68 + Vector3(0, 0.10, 0), d0 * 1.68 + Vector3(0, 0.10, 0), col)
		k.quad(d0 * 1.95, d1 * 1.95, d1 * 1.95 - Vector3(0, 0.12, 0), d0 * 1.95 - Vector3(0, 0.12, 0), col.darkened(0.2))
		if i % 2 == 1:
			var dm := (d0 + d1).normalized()
			k.tri(d0 * 1.95, d1 * 1.95, dm * 2.45 + Vector3(0, 0.05, 0), BRASS)
	return k


# ---------------------------------------------------------------- places in space

static func rock(seed_value := 1, c := Color("#b9b1a4")) -> PaperKit:
	var k := PaperKit.new(80 + seed_value)
	k.jitter = 0.10
	k.xf = Transform3D(Basis.from_euler(Vector3(seed_value * 1.3, seed_value * 2.1, 0.4)).scaled(Vector3(1.0 + 0.16 * sin(seed_value * 3.0), 0.86, 1.0 + 0.14 * cos(seed_value * 2.0))), Vector3.ZERO)
	k.ball(Vector3.ZERO, 1.0, c, 0.17, 1)
	return k


static func dice_rock() -> PaperKit:
	return PropKit.die()


static func station_hub(accent := Color("#e4573d")) -> PaperKit:
	# a relay: hexagonal hub, habitat ring, two solar sheets and a dish
	var k := PaperKit.new(90)
	var bone := Color("#f3ead6")
	var steel := Color("#8fa3c8")
	var panel := Color("#29478f")
	k.tube_y(Vector3(0, -0.8, 0), 1.6, 0.95, 0.95, 6, bone)
	k.tube_y(Vector3(0, 0.8, 0), 0.28, 0.80, 0.50, 6, accent)
	k.tube_y(Vector3(0, 1.08, 0), 0.9, 0.06, 0.04, 6, steel)
	k.stock = PaperKit.LAMP
	k.ball(Vector3(0, 2.0, 0), 0.10, Color("#ff5a4a"))
	k.stock = PaperKit.PAPER
	var n := 20
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
		var c := bone if i % 5 != 0 else accent
		k.quad(d0 * 3.0 + Vector3(0, 0.28, 0), d1 * 3.0 + Vector3(0, 0.28, 0), d1 * 2.45 + Vector3(0, 0.28, 0), d0 * 2.45 + Vector3(0, 0.28, 0), c)
		k.quad(d0 * 3.0 + Vector3(0, 0.28, 0), d1 * 3.0 + Vector3(0, 0.28, 0), d1 * 3.12 - Vector3(0, 0.1, 0), d0 * 3.12 - Vector3(0, 0.1, 0), c.darkened(0.12))
		k.quad(d0 * 3.12 - Vector3(0, 0.1, 0), d1 * 3.12 - Vector3(0, 0.1, 0), d1 * 2.9 - Vector3(0, 0.4, 0), d0 * 2.9 - Vector3(0, 0.4, 0), steel)
		if i % 2 == 0:
			H._lamp(k, (d0 + d1).normalized() * 2.72 + Vector3(0, 0.295, 0), 0.09, Color("#ffe19c"))
	for i in 3:
		var a := TAU * i / 3 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * 0.16
		k.quad(d * 0.9 + s, d * 2.5 + s, d * 2.5 - s, d * 0.9 - s, steel)
	for sgn in [-1.0, 1.0]:
		var bx: float = sgn * 3.3
		k.quad(Vector3(sgn * 2.9, 0.05, -0.08), Vector3(sgn * 7.4, 0.05, -0.08), Vector3(sgn * 7.4, 0.05, 0.08), Vector3(sgn * 2.9, 0.05, 0.08), steel)
		for i in 4:
			var x: float = bx + sgn * i * 1.02
			for z in [-1.0, 1.0]:
				k.quad(Vector3(x, 0.0, z * 0.16), Vector3(x + sgn * 0.94, 0.0, z * 0.16), Vector3(x + sgn * 0.94, 0.10 * (1 if i % 2 == 0 else -1), z * 1.75), Vector3(x, 0.10 * (-1 if i % 2 == 0 else 1), z * 1.75), panel if i % 2 == 0 else panel.lightened(0.10))
				for j in 3:
					var zz: float = z * (0.45 + j * 0.42)
					k.quad(Vector3(x + sgn * 0.06, 0.07, zz), Vector3(x + sgn * 0.88, 0.07, zz), Vector3(x + sgn * 0.88, 0.07, zz + 0.03), Vector3(x + sgn * 0.06, 0.07, zz + 0.03), Color("#9fd0f5"))
	return k


static func station_yard(accent := Color("#f2a63a")) -> PaperKit:
	# an open repair cradle with gantries and a half-folded hull inside
	var k := PaperKit.new(91)
	var steel := Color("#7f93ba")
	var dark := Color("#3a4a72")
	for sgn in [-1.0, 1.0]:
		k.box(Vector3(sgn * 2.2, 0, 0), Vector3(0.42, 0.42, 7.2), steel, steel.lightened(0.12))
		for i in 6:
			k.box(Vector3(sgn * 2.2, 0.24, -3.0 + i * 1.2), Vector3(0.46, 0.08, 0.42), accent if i % 2 == 0 else dark)
	for i in 4:
		var z := -2.9 + i * 1.95
		k.box(Vector3(0, -0.42, z), Vector3(4.6, 0.20, 0.26), dark)
		k.box(Vector3(0, 0.95, z), Vector3(4.8, 0.14, 0.18), steel)
		for sgn in [-1.0, 1.0]:
			k.box(Vector3(sgn * 2.35, 0.45, z), Vector3(0.14, 1.0, 0.18), dark)
		H._lamp(k, Vector3(0, 1.03, z), 0.10, Color("#ffe19c"))
	H._hull(k, [[-2.6, 0.15, 0.1, -0.2], [-1.6, 0.7, 0.45, -0.4, 0.75], [0.3, 0.85, 0.55, -0.4, 0.75]], [[CREAM, CREAM, accent, dark], [CREAM, accent, CREAM, dark]])
	for i in 4:
		k.box(Vector3(0, 0.05, 0.7 + i * 0.6), Vector3(1.5 - i * 0.12, 0.8 - i * 0.05, 0.06), KRAFT)
	return k


static func station_depot(accent := Color("#2fa39b")) -> PaperKit:
	# stacked cargo boxes round a spine: a floating warehouse
	var k := PaperKit.new(92)
	var cols := [KRAFT, accent, Color("#e4573d"), CREAM, Color("#35519a"), KRAFT.lightened(0.15)]
	k.box(Vector3(0, 0, 0), Vector3(0.5, 0.5, 7.4), HullKit.INKY, HullKit.INKY.lightened(0.15))
	for i in 5:
		for sgn in [-1.0, 1.0]:
			var h := 0.9 + 0.35 * ((i * 7 + int(sgn)) % 3)
			var c: Color = cols[posmod(i * 2 + int(sgn), cols.size())]
			var z := -2.9 + i * 1.42
			k.box(Vector3(sgn * 1.15, h * 0.5 - 0.5, z), Vector3(1.6, h, 1.24), c, c.lightened(0.10))
			k.box(Vector3(sgn * 1.15, h * 0.5 - 0.5, z), Vector3(1.63, h + 0.02, 0.12), CREAM)
	k.tube_y(Vector3(0, 0.2, -3.2), 1.7, 0.34, 0.24, 6, CREAM)
	k.stock = PaperKit.LAMP
	k.ball(Vector3(0, 2.05, -3.2), 0.18, Color("#ffcf5a"))
	k.stock = PaperKit.PAPER
	return k


static func satellite() -> PaperKit:
	var k := PaperKit.new(93)
	k.box(Vector3.ZERO, Vector3(0.6, 0.5, 0.8), BRASS, BRASS.lightened(0.12))
	for sgn in [-1.0, 1.0]:
		for i in 3:
			k.quad(Vector3(sgn * (0.42 + i * 0.44), 0.02, -0.30), Vector3(sgn * (0.82 + i * 0.44), 0.06, -0.30), Vector3(sgn * (0.82 + i * 0.44), 0.06, 0.30), Vector3(sgn * (0.42 + i * 0.44), 0.02, 0.30), Color("#29478f") if i % 2 == 0 else Color("#3f66b8"))
	for i in 10:
		var a0 := TAU * i / 10
		var a1 := TAU * (i + 1) / 10
		k.tri(Vector3(0, 0.30, -0.62), Vector3(cos(a0) * 0.46, 0.42 + sin(a0) * 0.30, -0.86), Vector3(cos(a1) * 0.46, 0.42 + sin(a1) * 0.30, -0.86), CREAM if i % 2 == 0 else Color("#dfe6ee"))
	return k


static func wreck(seed_value := 3) -> PaperKit:
	var k := PaperKit.new(94 + seed_value)
	k.jitter = 0.12
	var c := [Color("#7f7a8c"), Color("#a35a46"), Color("#4a5a7c")][seed_value % 3] as Color
	H._hull(k, [[-1.6, 0.45, 0.30, -0.30, 0.8], [-0.4, 0.62, 0.42, -0.34, 0.8], [0.9, 0.52, 0.36, -0.30, 0.8]], [[c, c.darkened(0.12), CREAM.darkened(0.25), c.darkened(0.4)]])
	for i in 5:
		var a := i * 1.27 + seed_value
		var p := Vector3(cos(a) * 0.5, 0.1 * sin(a * 2.0), 0.95)
		k.tri(p, p + Vector3(0.24, 0.05, 0.05), p + Vector3(cos(a) * 0.2, 0.12, 0.62 + 0.3 * sin(a)), c.lightened(0.12))
	k.quad(Vector3(0.55, 0.05, -0.6), Vector3(1.55, 0.18, 0.1), Vector3(1.20, 0.10, 0.7), Vector3(0.55, 0.05, 0.5), c.lightened(0.08))
	return k


## Folded lucky star that hangs in space on a thread.
static func hung_star(c := Color("#ffd977")) -> PaperKit:
	var k := PaperKit.new(97)
	k.stock = PaperKit.FOIL
	for i in 10:
		var a0 := -PI / 2 + TAU * i / 10
		var a1 := -PI / 2 + TAU * (i + 1) / 10
		var r0 := 0.62 if i % 2 == 0 else 0.30
		var r1 := 0.30 if i % 2 == 0 else 0.62
		var t := c if i % 2 == 0 else c.darkened(0.24)
		k.tri(Vector3(0, 0.22, 0), Vector3(cos(a0) * r0, 0, sin(a0) * r0), Vector3(cos(a1) * r1, 0, sin(a1) * r1), t)
	k.stock = PaperKit.NOCREASE
	k.quad(Vector3(-0.012, 0.2, 0), Vector3(0.012, 0.2, 0), Vector3(0.012, 14.0, 0), Vector3(-0.012, 14.0, 0), Color("#d9d2c0"))
	return k


## Layered sunburst: three zigzag discs, the outer two turn against each other.
static func sun_disc(r: float, teeth: int, c: Color, c2: Color, depth := 0.35) -> PaperKit:
	var k := PaperKit.new(98)
	k.stock = PaperKit.LAMP
	k.jitter = 0.02
	for i in teeth:
		var a0 := TAU * i / teeth
		var am := TAU * (i + 0.5) / teeth
		var a1 := TAU * (i + 1) / teeth
		var p0 := Vector3(cos(a0), 0, sin(a0)) * r * (1.0 - depth)
		var pm := Vector3(cos(am), 0, sin(am)) * r
		var p1 := Vector3(cos(a1), 0, sin(a1)) * r * (1.0 - depth)
		k.tri(Vector3(0, 0.3, 0), p0, pm + Vector3(0, 0.12, 0), c)
		k.tri(Vector3(0, 0.3, 0), pm + Vector3(0, 0.12, 0), p1, c2)
	return k


static func comet() -> PaperKit:
	var k := PaperKit.new(99)
	k.stock = PaperKit.FOIL
	k.ball(Vector3.ZERO, 0.9, Color("#dff6ff"), 0.14, 1)
	k.stock = PaperKit.NOCREASE
	for i in 9:
		var t := (i - 4) / 4.0
		var w := 0.16
		var l := 9.0 - absf(t) * 3.6 + sin(i * 2.7) * 1.0
		var c := [Color("#9fe6ff"), Color("#ffffff"), Color("#c9b8ff")][i % 3] as Color
		var prev := Vector3(t * 0.7, 0.1 * cos(i), 0.4)
		for s in 6:
			var f := (s + 1) / 6.0
			var p := Vector3(t * (0.7 + f * 1.5) + 0.22 * sin(f * 5.0 + i), 0.1 * cos(i + f * 4.0), 0.4 + l * f)
			var w0 := w * (1.0 - (s / 6.0) * 0.7)
			var w1 := w * (1.0 - f * 0.7) if s < 5 else 0.0
			k.quad(prev - Vector3(w0, 0, 0), prev + Vector3(w0, 0, 0), p + Vector3(w1, 0, 0), p - Vector3(w1, 0, 0), c)
			prev = p
	return k
