class_name HullKit
extends RefCounted
## Original spacecraft, authored as folded paper. Every design is built from a few folding
## moves (faceted hull, creased wing plate, fin, canopy, engine), then dressed with cut trim.
## Each function returns a PaperKit whose `jets` and `muzzles` say where fire comes out.

const CREAM := Color("#fbf0d8")
const INKY := Color("#232b45")
const COAL := Color("#1b1d2b")
const BRASS := Color("#eaa93a")
const GLASS := Color("#8fd8ea")
const EDGE := Color("#fff8e8")
const FIRE := Color("#ffb347")
const ION := Color("#6fe8f6")


# ---------------------------------------------------------------- folding moves

## Faceted fuselage. secs: [z, half_width, top, bottom, shoulder(0..1)]. bands: one colour set
## [top, shoulder, flank, belly] per gap between sections; the last set repeats.
static func _hull(k: PaperKit, secs: Array, bands: Array) -> void:
	for r in secs.size() - 1:
		var set_: Array = bands[mini(r, bands.size() - 1)]
		var a := _section(secs[r])
		var b := _section(secs[r + 1])
		k.both(func():
			for i in 4:
				k.quad(a[i], a[i + 1], b[i + 1], b[i], set_[i]))
	var last := _section(secs[secs.size() - 1])
	k.both(func():
		k.poly(PackedVector3Array([last[0], last[1], last[2], last[3], last[4]]), (bands[bands.size() - 1][3] as Color).darkened(0.25)))


static func _section(s: Array) -> Array:
	var z: float = s[0]
	var w: float = s[1]
	var t: float = s[2]
	var b: float = s[3]
	var sh: float = s[4] if s.size() > 4 else 0.55
	var mid := lerpf(b, t, 0.42)
	return [Vector3(0, t, z), Vector3(w * sh, lerpf(mid, t, 0.80), z), Vector3(w, mid, z), Vector3(w * 0.62, lerpf(mid, b, 0.86), z), Vector3(0, b, z)]


## Creased plate: two facets meeting on a raised fold, an underside and pale cut edges.
static func _plate(k: PaperKit, rf: Vector3, tf: Vector3, tb: Vector3, rb: Vector3, c1: Color, c2: Color, under: Color, thick := 0.045, fold := 0.45, camber := 0.045) -> void:
	var up := Vector3(0, camber, 0)
	var d := Vector3(0, thick, 0)
	var mr := rf.lerp(rb, fold) + up
	var mt := tf.lerp(tb, fold) + up * 0.7
	k.quad(rf, tf, mt, mr, c1)
	k.quad(mr, mt, tb, rb, c2)
	k.quad(rf - d, tf - d, tb - d, rb - d, under)
	var s := k.stock
	k.stock = PaperKit.NOCREASE
	k.quad(rf, tf, tf - d, rf - d, EDGE)
	k.quad(tf, tb, tb - d, tf - d, EDGE)
	k.quad(tb, rb, rb - d, tb - d, EDGE.darkened(0.12))
	k.stock = s


## Upright (or canted) fin.
static func _fin(k: PaperKit, bf: Vector3, bb: Vector3, tb: Vector3, tf: Vector3, c: Color, out := 0.02) -> void:
	var d := Vector3(out, 0, 0)
	k.quad(bf + d, tf + d * 0.4, tb + d * 0.4, bb + d, c)
	k.quad(bf - d, tf - d * 0.4, tb - d * 0.4, bb - d, c.darkened(0.10))
	k.quad(tf + d * 0.4, tf - d * 0.4, tb - d * 0.4, tb + d * 0.4, EDGE)
	k.quad(bf + d, bf - d, tf - d * 0.4, tf + d * 0.4, EDGE)


static func _canopy(k: PaperKit, z0: float, z1: float, w: float, y: float, h: float, c := GLASS, frame := CREAM) -> void:
	var zp := lerpf(z0, z1, 0.42)
	var za := lerpf(z0, z1, 0.75)
	k.stock = PaperKit.CELLO
	k.both(func():
		k.tri(Vector3(0, y, z0), Vector3(w * 0.75, y - 0.01, lerpf(z0, zp, 0.7)), Vector3(0, y + h, zp), c.lightened(0.25))
		k.quad(Vector3(0, y + h, zp), Vector3(w * 0.75, y - 0.01, lerpf(z0, zp, 0.7)), Vector3(w, y - 0.02, za), Vector3(0, y + h * 0.92, za), c)
		k.tri(Vector3(0, y + h * 0.92, za), Vector3(w, y - 0.02, za), Vector3(0, y + 0.02, z1), c.darkened(0.22)))
	k.stock = PaperKit.PAPER
	k.both(func():
		k.quad(Vector3(0, y + h + 0.012, zp - 0.02), Vector3(w * 0.82, y, lerpf(z0, zp, 0.74)), Vector3(w * 0.86, y, lerpf(z0, zp, 0.74) + 0.06), Vector3(0, y + h + 0.012, zp + 0.045), frame))


## Engine nacelle ending in a flared bell with a lit throat. `z` is where the bell starts.
static func _engine(k: PaperKit, x: float, y: float, z: float, r: float, l: float, body: Color, ring: Color, lamp := FIRE) -> void:
	var c := Vector2(x, y)
	k.tube(c, z - l - r * 1.1, z - l, r * 0.28, r * 0.86, 8, [ring, ring.darkened(0.10)], Color(0, 0, 0, 0), PI / 8)
	k.tube(c, z - l, z, r * 0.86, r, 8, [body, body.lightened(0.10)], Color(0, 0, 0, 0), PI / 8)
	k.tube(c, z - l * 0.42, z - l * 0.20, r * 1.10, r * 1.13, 8, [ring, ring.lightened(0.12)], Color(0, 0, 0, 0), PI / 8)
	k.tube(c, z, z + r * 0.75, r * 0.74, r * 1.06, 8, [COAL, COAL.lightened(0.14)], Color(0, 0, 0, 0), PI / 8)
	k.stock = PaperKit.LAMP
	k.poly(PaperKit.ring(Vector3(x, y, z + r * 0.42), r * 0.80, r * 0.80, 8, Vector3.AXIS_Z, PI / 8), lamp)
	k.stock = PaperKit.PAPER
	k.mark_jet(Vector3(x, y, z + r * 0.55), r)


static func _gun(k: PaperKit, x: float, y: float, z0: float, z1: float, r: float, body := INKY, tip := BRASS) -> void:
	k.box(Vector3(x, y, z0 - 0.02), Vector3(r * 2.4, r * 2.2, 0.26), body, body.lightened(0.2))
	k.tube(Vector2(x, y), z1, z0, r * 0.62, r * 0.7, 6, [body.lightened(0.12), body])
	k.tube(Vector2(x, y), z1 - 0.05, z1 + 0.05, r * 1.0, r * 1.0, 6, [tip])
	k.mark_gun(Vector3(x, y, z1 - 0.06))


static func _lamp(k: PaperKit, p: Vector3, r: float, c: Color) -> void:
	k.stock = PaperKit.LAMP
	k.poly(PaperKit.ring(p, r, r, 6, Vector3.AXIS_Y), c)
	k.stock = PaperKit.PAPER


## Flat cut shape glued on: a pale outline card with the coloured shape above it.
static func _decal(k: PaperKit, pts: PackedVector3Array, c: Color) -> void:
	k.poly(pts, c)


# ---------------------------------------------------------------- player ships

static func red_falcon(main := Color("#dc3b2c"), trim := CREAM, accent := BRASS) -> PaperKit:
	var k := PaperKit.new(11)
	k.flex = 0.0
	var lite := main.lightened(0.12)
	var deep := main.darkened(0.20)
	_hull(k, [[-1.42, 0.025, 0.0, -0.04], [-1.10, 0.10, 0.07, -0.08], [-0.66, 0.20, 0.17, -0.13], [-0.10, 0.27, 0.25, -0.16, 0.6], [0.42, 0.26, 0.25, -0.15, 0.6], [0.86, 0.16, 0.17, -0.08]],
		[[accent, accent, accent.darkened(0.2), accent.darkened(0.3)], [lite, main, trim, deep], [lite, main, trim, deep], [main, main, trim, deep], [main, deep, deep, deep]])
	_canopy(k, -0.86, 0.02, 0.135, 0.165, 0.15)
	k.flex = 0.6
	k.both(func():
		# strake, inner wing, cream band, swept outer panel
		_plate(k, Vector3(0.12, 0.03, -0.86), Vector3(0.46, 0.03, -0.22), Vector3(0.40, 0.03, 0.16), Vector3(0.18, 0.05, 0.10), lite, main, deep, 0.035, 0.5, 0.03)
		_plate(k, Vector3(0.24, 0.05, -0.30), Vector3(0.80, 0.05, 0.02), Vector3(0.76, 0.03, 0.62), Vector3(0.24, 0.04, 0.60), lite, main, deep, 0.06, 0.40, 0.06)
		_plate(k, Vector3(0.80, 0.055, 0.02), Vector3(0.90, 0.055, 0.08), Vector3(0.86, 0.035, 0.66), Vector3(0.76, 0.035, 0.62), trim, trim.darkened(0.04), trim, 0.06, 0.40, 0.055)
		_plate(k, Vector3(0.90, 0.05, 0.08), Vector3(1.42, 0.02, 0.52), Vector3(1.38, 0.0, 0.86), Vector3(0.86, 0.03, 0.66), lite, main, deep, 0.05, 0.42, 0.045)
		# three stepped flaps: the falcon's cut primaries, now control surfaces
		_plate(k, Vector3(0.30, 0.0, 0.52), Vector3(0.56, 0.0, 0.54), Vector3(0.52, -0.02, 0.88), Vector3(0.32, -0.02, 0.80), trim, trim.darkened(0.08), trim, 0.03, 0.5, 0.02)
		_plate(k, Vector3(0.58, 0.0, 0.54), Vector3(0.84, 0.0, 0.58), Vector3(0.80, -0.02, 0.96), Vector3(0.58, -0.02, 0.86), trim, trim.darkened(0.08), trim, 0.03, 0.5, 0.02)
		_plate(k, Vector3(0.88, 0.0, 0.60), Vector3(1.16, 0.0, 0.70), Vector3(1.10, -0.02, 1.04), Vector3(0.86, -0.02, 0.94), trim, trim.darkened(0.08), trim, 0.03, 0.5, 0.02)
		_fin(k, Vector3(1.36, 0.0, 0.48), Vector3(1.36, 0.0, 0.94), Vector3(1.48, 0.30, 1.08), Vector3(1.45, 0.28, 0.78), accent))
	k.flex = 0.0
	k.both(func():
		_engine(k, 0.34, 0.09, 0.74, 0.135, 0.62, INKY, accent)
		_gun(k, 0.70, 0.07, -0.02, -0.56, 0.042)
		_fin(k, Vector3(0.15, 0.20, 0.36), Vector3(0.13, 0.17, 0.86), Vector3(0.25, 0.46, 1.04), Vector3(0.23, 0.45, 0.74), main))
	# spine stripe
	k.quad(Vector3(-0.035, 0.262, 0.04), Vector3(0.035, 0.262, 0.04), Vector3(0.03, 0.182, 0.84), Vector3(-0.03, 0.182, 0.84), trim)
	return k


static func nova_sting(main := Color("#f7bb2c"), trim := Color("#2b2836"), accent := Color("#ff6b3d")) -> PaperKit:
	var k := PaperKit.new(12)
	k.flex = 0.0
	var lite := main.lightened(0.18)
	# thorax, then a banded abdomen that is one big engine
	_hull(k, [[-1.30, 0.02, 0.02, -0.02], [-0.92, 0.055, 0.05, -0.05], [-0.72, 0.17, 0.15, -0.10], [-0.30, 0.25, 0.24, -0.16], [0.02, 0.17, 0.17, -0.12]],
		[[accent, accent, accent, trim], [trim, trim, trim, trim], [lite, main, trim, trim], [main, main, trim, trim]])
	var z := 0.02
	var widths := [0.17, 0.27, 0.30, 0.27, 0.20]
	for i in 4:
		var c: Color = main if i % 2 == 0 else trim
		_hull(k, [[z, widths[i], widths[i] * 0.95, -widths[i] * 0.7, 0.7], [z + 0.20, widths[i + 1], widths[i + 1] * 0.95, -widths[i + 1] * 0.7, 0.7]], [[c.lightened(0.08), c, c, c.darkened(0.2)]])
		z += 0.20
	_canopy(k, -0.80, -0.08, 0.15, 0.15, 0.14, Color("#ffb27a"), trim)
	k.flex = 1.0
	k.both(func():
		k.stock = PaperKit.CELLO
		var film := Color("#fff1c4")
		k.quad(Vector3(0.20, 0.12, -0.36), Vector3(1.22, 0.24, -0.78), Vector3(1.34, 0.22, -0.52), Vector3(0.22, 0.12, -0.06), film)
		k.quad(Vector3(0.20, 0.05, 0.04), Vector3(1.12, 0.02, 0.86), Vector3(0.92, 0.0, 1.06), Vector3(0.18, 0.05, 0.30), film)
		k.stock = PaperKit.PAPER
		_plate(k, Vector3(0.18, 0.14, -0.42), Vector3(1.24, 0.26, -0.84), Vector3(1.26, 0.25, -0.75), Vector3(0.19, 0.13, -0.30), trim, trim.lightened(0.1), trim, 0.035, 0.5, 0.02)
		_plate(k, Vector3(0.20, 0.07, 0.0), Vector3(1.14, 0.03, 0.80), Vector3(1.08, 0.02, 0.88), Vector3(0.20, 0.06, 0.11), trim, trim.lightened(0.1), trim, 0.035, 0.5, 0.02)
		k.quad(Vector3(1.22, 0.262, -0.84), Vector3(1.38, 0.23, -0.56), Vector3(1.30, 0.225, -0.50), Vector3(1.14, 0.25, -0.76), accent)
		k.quad(Vector3(1.12, 0.035, 0.78), Vector3(1.16, 0.03, 0.88), Vector3(0.92, 0.01, 1.10), Vector3(0.88, 0.01, 1.02), accent))
	k.flex = 0.0
	k.both(func():
		_gun(k, 0.21, -0.04, -0.52, -1.06, 0.045, trim, accent)
		_engine(k, 0.40, 0.0, 0.34, 0.085, 0.30, trim, main))
	_engine(k, 0.0, 0.02, 0.86, 0.17, 0.10, trim, accent)
	return k


static func wisp_needle(main := Color("#eef7f4"), trim := Color("#1fa6a0"), accent := Color("#ff7d8e")) -> PaperKit:
	var k := PaperKit.new(13)
	k.flex = 0.0
	var deep := trim.darkened(0.25)
	_hull(k, [[-1.82, 0.012, 0.01, -0.01], [-1.30, 0.055, 0.055, -0.045], [-0.70, 0.12, 0.13, -0.09], [-0.10, 0.155, 0.16, -0.11], [0.46, 0.12, 0.12, -0.09], [0.96, 0.10, 0.10, -0.08]],
		[[accent, accent, accent, accent], [main, main, trim, deep], [main, main, trim, deep], [trim, main, trim, deep], [main, main, trim, deep]])
	_canopy(k, -0.72, -0.02, 0.095, 0.115, 0.12, Color("#a8f0ea"), trim)
	# the needle's eye: a flat hoop round the drive
	var n := 14
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var c := main if i % 2 == 0 else trim
		var o0 := Vector3(sin(a0) * 0.60, 0.03, 0.60 + cos(a0) * 0.54)
		var o1 := Vector3(sin(a1) * 0.60, 0.03, 0.60 + cos(a1) * 0.54)
		var i0 := Vector3(sin(a0) * 0.46, 0.06, 0.60 + cos(a0) * 0.40)
		var i1 := Vector3(sin(a1) * 0.46, 0.06, 0.60 + cos(a1) * 0.40)
		k.quad(o0, o1, i1, i0, c)
		k.quad(o0 - Vector3(0, 0.07, 0), o1 - Vector3(0, 0.07, 0), i1 - Vector3(0, 0.10, 0), i0 - Vector3(0, 0.10, 0), deep)
		k.quad(o0, o1, o1 - Vector3(0, 0.07, 0), o0 - Vector3(0, 0.07, 0), EDGE)
	k.flex = 1.0
	k.both(func():
		k.stock = PaperKit.CELLO
		var film := Color("#bff5ee")
		k.quad(Vector3(0.10, 0.08, -0.34), Vector3(1.02, 0.22, -0.10), Vector3(0.94, 0.20, 0.10), Vector3(0.12, 0.08, -0.02), film)
		k.quad(Vector3(0.12, 0.05, 0.02), Vector3(0.90, 0.04, 0.34), Vector3(0.78, 0.03, 0.48), Vector3(0.12, 0.05, 0.22), film.darkened(0.06))
		k.stock = PaperKit.PAPER
		_plate(k, Vector3(0.10, 0.09, -0.40), Vector3(1.05, 0.24, -0.14), Vector3(1.03, 0.23, -0.07), Vector3(0.10, 0.09, -0.29), trim, trim.lightened(0.12), deep, 0.03, 0.5, 0.015)
		_plate(k, Vector3(0.12, 0.06, -0.02), Vector3(0.93, 0.05, 0.30), Vector3(0.90, 0.045, 0.37), Vector3(0.12, 0.055, 0.07), trim, trim.lightened(0.12), deep, 0.03, 0.5, 0.015))
	k.flex = 0.0
	k.both(func():
		_gun(k, 0.13, -0.05, -0.62, -1.10, 0.03, trim, accent))
	_engine(k, 0.0, 0.0, 0.98, 0.125, 0.26, trim, accent, ION)
	return k


static func blockade_ram(main := Color("#c98d4d"), trim := Color("#3a3f5c"), accent := Color("#ff7a2e")) -> PaperKit:
	var k := PaperKit.new(14)
	k.flex = 0.0
	var lite := main.lightened(0.16)
	var deep := main.darkened(0.24)
	_hull(k, [[-0.78, 0.30, 0.16, -0.16, 0.8], [-0.40, 0.42, 0.27, -0.20, 0.8], [0.30, 0.44, 0.30, -0.20, 0.8], [0.82, 0.34, 0.24, -0.16, 0.8]],
		[[lite, main, trim, deep], [lite, main, trim, deep], [main, main, trim, deep]])
	# the prow: a thick corrugated plate, hazard striped
	var pts := []
	for i in 9:
		var t := (i - 4) / 4.0
		pts.append(Vector3(t * 1.02, 0.0, -1.16 + t * t * 0.46))
	for i in 8:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var back := Vector3(0, 0, 0.30)
		var c := accent if i % 2 == 0 else CREAM
		k.quad(a + Vector3(0, 0.13, 0), b + Vector3(0, 0.13, 0), b * Vector3(0.94, 1, 1) + back + Vector3(0, 0.20, 0), a * Vector3(0.94, 1, 1) + back + Vector3(0, 0.20, 0), c)
		k.quad(a + Vector3(0, -0.13, 0), b + Vector3(0, -0.13, 0), b + back + Vector3(0, -0.16, 0), a + back + Vector3(0, -0.16, 0), deep)
		k.quad(a + Vector3(0, 0.13, 0), b + Vector3(0, 0.13, 0), b + Vector3(0, -0.13, 0), a + Vector3(0, -0.13, 0), lite)
		k.quad(a * Vector3(0.94, 1, 1) + back + Vector3(0, 0.20, 0), b * Vector3(0.94, 1, 1) + back + Vector3(0, 0.20, 0), b + back + Vector3(0, -0.16, 0), a + back + Vector3(0, -0.16, 0), main)
		for j in 3:                                      # corrugation flutes on the cut face
			var p0 := a.lerp(b, j / 3.0)
			var p1 := a.lerp(b, (j + 0.5) / 3.0)
			var p2 := a.lerp(b, (j + 1) / 3.0)
			k.tri(p0 + Vector3(0, -0.12, -0.012), p1 + Vector3(0, 0.12, -0.012), p2 + Vector3(0, -0.12, -0.012), deep)
	k.both(func():
		k.quad(Vector3(0.22, 0.10, -0.92), Vector3(0.62, 0.08, -0.80), Vector3(0.50, 0.12, -0.34), Vector3(0.24, 0.22, -0.44), trim)
		# slab armour, layered like glued board
		_plate(k, Vector3(0.40, 0.17, -0.46), Vector3(0.94, 0.12, -0.28), Vector3(0.96, 0.12, 0.42), Vector3(0.42, 0.19, 0.58), lite, main, deep, 0.10, 0.5, 0.05)
		_plate(k, Vector3(0.46, 0.27, -0.30), Vector3(0.82, 0.22, -0.18), Vector3(0.83, 0.22, 0.28), Vector3(0.47, 0.28, 0.40), CREAM, CREAM.darkened(0.08), deep, 0.07, 0.5, 0.03)
		k.quad(Vector3(0.52, 0.318, -0.10), Vector3(0.76, 0.275, -0.06), Vector3(0.76, 0.275, 0.06), Vector3(0.52, 0.318, 0.06), accent)
		_engine(k, 0.62, 0.02, 0.62, 0.15, 0.42, trim, accent)
		_gun(k, 0.82, 0.18, -0.24, -0.74, 0.055, trim, accent))
	_engine(k, 0.0, 0.05, 0.86, 0.20, 0.22, trim, accent)
	_canopy(k, -0.52, 0.12, 0.17, 0.25, 0.15, Color("#ffd28a"), trim)
	return k


static func cargo_warden(main := Color("#f4efe2"), trim := Color("#2f8f6b"), accent := Color("#f08a3c")) -> PaperKit:
	var k := PaperKit.new(15)
	k.flex = 0.0
	var kraft := Color("#c79a63")
	var deep := trim.darkened(0.25)
	# cab
	_hull(k, [[-1.32, 0.10, 0.05, -0.08, 0.7], [-1.08, 0.26, 0.19, -0.15, 0.75], [-0.62, 0.32, 0.29, -0.18, 0.75], [-0.44, 0.24, 0.20, -0.15, 0.75]],
		[[main, main, trim, deep], [main, main, trim, deep], [trim, trim, trim, deep]])
	_canopy(k, -1.12, -0.58, 0.20, 0.19, 0.14, GLASS, trim)
	# spine truss
	k.box(Vector3(0, 0.08, 0.22), Vector3(0.16, 0.14, 1.36), trim, trim.lightened(0.15))
	# four lashed parcels
	k.both(func():
		for j in 2:
			var z := -0.10 + j * 0.62
			var c := kraft if j == 0 else kraft.lightened(0.12)
			k.box(Vector3(0.40, 0.08, z), Vector3(0.56, 0.38, 0.54), c, c.lightened(0.10))
			k.box(Vector3(0.40, 0.085, z), Vector3(0.575, 0.39, 0.055), accent)
			k.box(Vector3(0.40, 0.085, z), Vector3(0.055, 0.392, 0.55), accent)
			k.tri(Vector3(0.40, 0.285, z), Vector3(0.30, 0.34, z - 0.10), Vector3(0.36, 0.30, z - 0.14), accent.lightened(0.15))
			k.tri(Vector3(0.40, 0.285, z), Vector3(0.50, 0.34, z - 0.10), Vector3(0.44, 0.30, z - 0.14), accent.lightened(0.15))
		# stub fins and engines outboard
		_plate(k, Vector3(0.66, 0.06, 0.18), Vector3(1.04, 0.03, 0.44), Vector3(1.02, 0.03, 0.80), Vector3(0.66, 0.06, 0.76), main, main.darkened(0.06), deep, 0.05, 0.5, 0.04)
		k.quad(Vector3(0.86, 0.085, 0.34), Vector3(0.95, 0.075, 0.40), Vector3(0.94, 0.068, 0.79), Vector3(0.85, 0.075, 0.78), trim)
		_engine(k, 0.40, 0.04, 1.00, 0.15, 0.10, trim, accent)
		_gun(k, 0.30, 0.0, -0.92, -1.34, 0.04, trim, accent))
	k.box(Vector3(0, 0.05, 0.96), Vector3(1.10, 0.22, 0.14), trim, trim.lightened(0.12))
	return k
