class_name PaperKit
extends RefCounted
## Folds meshes out of coloured paper facets.
##
## Every facet knows which of its edges are real folds or cuts (CUSTOM0 carries masked
## barycentrics), so the paper shader can ink a constant-width pale crease on them at any
## zoom. CUSTOM0.w selects the stock: matte paper, cellophane, foil, lamp or wet ink.
## Models are built facing -Z with +Y up, in view units.

const PAPER := 0.0
const CELLO := 1.0
const FOIL := 2.0
const LAMP := 3.0
const INK := 4.0
const NOCREASE := 5.0

var verts := PackedVector3Array()
var cols := PackedColorArray()
var cust := PackedFloat32Array()
var xf := Transform3D.IDENTITY
var stock := PAPER
var jitter := 0.035                 ## per-facet tint variation, so sheets look hand cut
var flex := 1.0                     ## COLOR.a: how much the facet bends with wing motion
var jets: Array[Vector3] = []       ## exhaust positions (x, y, z), filled in by engine helpers
var jet_r: Array[float] = []
var muzzles: Array[Vector3] = []    ## gun mouths
var _flip := false
var _rng := RandomNumberGenerator.new()


func _init(seed_value := 7) -> void:
	_rng.seed = seed_value


func _tint(c: Color) -> Color:
	var k := 1.0 + _rng.randf_range(-jitter, jitter)
	return Color(c.r * k, c.g * k, c.b * k, flex)


func _raw(a: Vector3, b: Vector3, c: Vector3, col: Color, ra: float, rb: float, rc: float) -> void:
	# ra/rb/rc = 1 where the edge opposite that corner is NOT a real edge.
	if _flip:
		a.x = -a.x; b.x = -b.x; c.x = -c.x
		var t := b; b = c; c = t
		var r := rb; rb = rc; rc = r
	verts.append(xf * a); verts.append(xf * b); verts.append(xf * c)
	cols.append(col); cols.append(col); cols.append(col)
	cust.append(1.0); cust.append(rb); cust.append(rc); cust.append(stock)
	cust.append(ra); cust.append(1.0); cust.append(rc); cust.append(stock)
	cust.append(ra); cust.append(rb); cust.append(1.0); cust.append(stock)


func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	_raw(a, b, c, _tint(col), 0, 0, 0)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var t := _tint(col)
	_raw(a, b, c, t, 0, 1, 0)
	_raw(a, c, d, t, 0, 0, 1)


## Convex flat polygon, creased only along its outline.
func poly(pts: PackedVector3Array, col: Color) -> void:
	var t := _tint(col)
	var n := pts.size()
	for i in range(1, n - 1):
		_raw(pts[0], pts[i], pts[i + 1], t, 0.0, 0.0 if i == n - 2 else 1.0, 0.0 if i == 1 else 1.0)


## Card with a visible thickness: top, underside and pale cut edges.
func card(pts: PackedVector3Array, thick: float, col: Color, edge := Color("#fbf3e0")) -> void:
	var low := PackedVector3Array()
	for p in pts:
		low.append(p - Vector3(0, thick, 0))
	poly(pts, col)
	var rev := low.duplicate()
	rev.reverse()
	poly(rev, col.darkened(0.18))
	for i in pts.size():
		var j := (i + 1) % pts.size()
		quad(pts[i], low[i], low[j], pts[j], edge)


## Marks an exhaust or a gun mouth, respecting mirroring.
func mark_jet(p: Vector3, r: float) -> void:
	jets.append(xf * Vector3(-p.x if _flip else p.x, p.y, p.z))
	jet_r.append(r)


func mark_gun(p: Vector3) -> void:
	muzzles.append(xf * Vector3(-p.x if _flip else p.x, p.y, p.z))


## Runs `f` twice: once as authored (right side) and once mirrored to the left.
func both(f: Callable) -> void:
	_flip = false
	f.call()
	_flip = true
	f.call()
	_flip = false


## Skins consecutive rings of points (each ring the same length) with quads.
func loft(rings: Array, cols_by_band: Array, closed := true) -> void:
	for r in rings.size() - 1:
		var a: PackedVector3Array = rings[r]
		var b: PackedVector3Array = rings[r + 1]
		var n := a.size()
		for i in (n if closed else n - 1):
			var j := (i + 1) % n
			var c: Color = cols_by_band[(r * n + i) % cols_by_band.size()] if cols_by_band.size() > 1 else cols_by_band[0]
			if a[i].is_equal_approx(a[j]):
				tri(a[i], b[j], b[i], c)
			elif b[i].is_equal_approx(b[j]):
				tri(a[i], a[j], b[i], c)
			else:
				quad(a[i], a[j], b[j], b[i], c)


static func ring(centre: Vector3, rx: float, ry: float, n: int, axis := Vector3.AXIS_Z, phase := 0.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n:
		var t := phase + TAU * i / n
		var u := cos(t) * rx
		var v := sin(t) * ry
		match axis:
			Vector3.AXIS_Z: out.append(centre + Vector3(u, v, 0))
			Vector3.AXIS_X: out.append(centre + Vector3(0, v, u))
			_: out.append(centre + Vector3(u, 0, v))
	return out


## Tapered tube along Z from z0 to z1.
func tube(centre: Vector2, z0: float, z1: float, r0: float, r1: float, n: int, bands: Array, cap := Color(0, 0, 0, 0), phase := 0.0) -> void:
	var a := ring(Vector3(centre.x, centre.y, z0), r0, r0, n, Vector3.AXIS_Z, phase)
	var b := ring(Vector3(centre.x, centre.y, z1), r1, r1, n, Vector3.AXIS_Z, phase)
	loft([a, b], bands)
	if cap.a > 0.0:
		poly(b, cap)


## Tapered tube standing on `base`.
func tube_y(base: Vector3, height: float, r0: float, r1: float, n: int, col: Color) -> void:
	var a := ring(base, r0, r0, n, Vector3.AXIS_Y)
	var b := ring(base + Vector3(0, height, 0), r1, r1, n, Vector3.AXIS_Y)
	loft([a, b], [col, col.darkened(0.07)] if n % 2 == 0 else [col])
	poly(b, col.lightened(0.05))


## Faceted ball (subdivided icosahedron); `rough` dents it like a crushed sheet.
func ball(centre: Vector3, r: float, col: Color, rough := 0.0, sub := 0) -> void:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var p := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces := [[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],
		[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]]
	var tris := []
	for f in faces:
		tris.append([p[f[0]].normalized(), p[f[2]].normalized(), p[f[1]].normalized()])
	for s in sub:
		var next := []
		for q in tris:
			var ab: Vector3 = ((q[0] + q[1]) * 0.5).normalized()
			var bc: Vector3 = ((q[1] + q[2]) * 0.5).normalized()
			var ca: Vector3 = ((q[2] + q[0]) * 0.5).normalized()
			next.append_array([[q[0], ab, ca], [ab, q[1], bc], [ca, bc, q[2]], [ab, bc, ca]])
		tris = next
	for q in tris:
		var out := []
		for v: Vector3 in q:
			var k := 1.0
			if rough > 0.0:
				var cell := (v * 7.0).round()
				k = 1.0 - rough * fposmod(sin(cell.dot(Vector3(12.9, 78.2, 37.7))) * 43758.5, 1.0) * 1.6
			out.append(centre + v * r * k)
		tri(out[0], out[1], out[2], col)


## Copies another kit in, transformed by the current `xf` and tinted.
func append_kit(o: PaperKit, tint := Color.WHITE) -> void:
	for i in o.verts.size():
		verts.append(xf * o.verts[i])
		var c := o.cols[i]
		cols.append(Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a))
	cust.append_array(o.cust)


func box(centre: Vector3, size: Vector3, col: Color, top := Color(0, 0, 0, 0)) -> void:
	var h := size * 0.5
	var p := [Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z),
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)]
	for i in 8: p[i] += centre
	quad(p[0], p[1], p[2], p[3], top if top.a > 0.0 else col)
	quad(p[3], p[2], p[6], p[7], col)
	quad(p[1], p[0], p[4], p[5], col)
	quad(p[0], p[3], p[7], p[4], col)
	quad(p[2], p[1], p[5], p[6], col)
	quad(p[7], p[6], p[5], p[4], col.darkened(0.25))


## A folded blade: two facets meeting along a raised midrib (feathers, fins, sails).
func blade(root_front: Vector3, root_back: Vector3, tip: Vector3, rib: float, c1: Color, c2: Color, shoulder := 0.62) -> void:
	var mid_root := (root_front + root_back) * 0.5 + Vector3(0, rib, 0)
	var sf := root_front.lerp(tip, shoulder)
	var sb := root_back.lerp(tip, shoulder * 0.9)
	var sm := mid_root.lerp(tip, shoulder) + Vector3(0, rib * 0.6, 0)
	quad(root_front, sf, sm, mid_root, c1)
	tri(sf, tip, sm, c1)
	quad(mid_root, sm, sb, root_back, c2)
	tri(sm, tip, sb, c2)


func mesh(mat: Material) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_CUSTOM0] = cust
	var m := ArrayMesh.new()
	var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	m.surface_set_material(0, mat)
	return m
