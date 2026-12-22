class_name SketchKit
extends RefCounted
## Folds a drawing into a paper ship. The outline of the squares is cut out and trimmed smooth,
## the sheet is creased into a roof that rises from every edge, and the top sheet is glued on
## with a small step. Squares painted as engines and guns grow the real thing.

const N := Sketch.SIDE + 1
const STEP := 0.42                     ## thickness of the glued-on sheet, in squares


## One sheet, still in squares: triangles over the corner points of the grid.
class Leaf:
	var tris := PackedInt32Array()       ## three corner numbers per triangle
	var paint := PackedInt32Array()      ## one per triangle
	var rise := PackedFloat32Array()     ## distance of each corner from the edge
	var spot := PackedVector2Array()     ## corner positions after trimming
	var rim: Array[Vector2i] = []        ## outline pieces, pairs of corners
	var rim_paint := PackedInt32Array()


static func fold(code: String) -> PaperKit:
	var s := Sketch.from_code(code)
	if not s.usable(): s = Sketch.shape("Dart")
	var k := PaperKit.new(31)
	k.jitter = 0.018
	var box := s.bounds()
	var u := clampf(2.75 / maxi(box.size.x, box.size.y), 0.11, 0.22)
	var mid := Vector2(box.get_center()) if box.size.x % 2 == 0 and box.size.y % 2 == 0 else Vector2(box.position) + Vector2(box.size) * 0.5
	var half := box.size.x * 0.5
	var hull := _leaf(s.sheets[Sketch.HULL])
	var ground := PackedFloat32Array()
	ground.resize(N * N)
	var low := PackedFloat32Array()
	low.resize(N * N)
	for i in N * N:
		var body := lerpf(1.45, 0.85, smoothstep(0.1, 0.75, absf(hull.spot[i].x - mid.x) / half))
		ground[i] = _roof(hull.rise[i]) * body
		low[i] = -0.32 - _roof(hull.rise[i]) * body * 0.55
	_emit(k, hull, ground, u, mid, false)
	_emit(k, hull, low, u, mid, true)
	_wall(k, hull, ground, low, u, mid, HullKit.EDGE)
	var top := _leaf(s.sheets[Sketch.TOP])
	if not top.tris.is_empty():
		var deck := PackedFloat32Array()
		deck.resize(N * N)
		var foot := PackedFloat32Array()
		foot.resize(N * N)
		for i in N * N:
			deck[i] = ground[i] + STEP + _roof(top.rise[i]) * 1.25
			foot[i] = ground[i] - 0.3
		_emit(k, top, deck, u, mid, false)
		_wall(k, top, deck, foot, u, mid, Color(0, 0, 0, 0))
	_parts(k, s, hull, ground, u, mid)
	return k


## Height over the edge: a steep first fold, a flatter second one, then level.
static func _roof(d: float) -> float:
	return 0.36 * minf(d, 2.0) + 0.17 * clampf(d - 2.0, 0.0, 3.5)


static func _bend(x: float) -> float:
	return 0.75 * smoothstep(0.35, 1.0, absf(x))


static func _leaf(g: PackedByteArray) -> Leaf:
	var f := Leaf.new()
	var side := Sketch.SIDE
	var get_ := func(x: int, y: int) -> int: return g[y * side + x] if x >= 0 and y >= 0 and x < side and y < side else 0
	# distance from the edge, spread corner by corner in two sweeps
	f.rise.resize(N * N)
	f.spot.resize(N * N)
	for y in N:
		for x in N:
			f.spot[y * N + x] = Vector2(x, y)
			var full: bool = x > 0 and y > 0 and x < side and y < side and g[(y - 1) * side + x - 1] > 0 and g[(y - 1) * side + x] > 0 and g[y * side + x - 1] > 0 and g[y * side + x] > 0
			f.rise[y * N + x] = 99.0 if full else 0.0
	for y in range(1, N - 1):
		for x in range(1, N - 1):
			var i := y * N + x
			f.rise[i] = minf(f.rise[i], minf(minf(f.rise[i - 1], f.rise[i - N]) + 1.0, minf(f.rise[i - N - 1], f.rise[i - N + 1]) + 1.414))
	for y in range(N - 2, 0, -1):
		for x in range(N - 2, 0, -1):
			var i := y * N + x
			f.rise[i] = minf(f.rise[i], minf(minf(f.rise[i + 1], f.rise[i + N]) + 1.0, minf(f.rise[i + N + 1], f.rise[i + N - 1]) + 1.414))
	for y in side:
		for x in side:
			var v: int = g[y * side + x]
			var a := y * N + x
			var b := a + 1
			var c := b + N
			var d := a + N
			if v > 0:
				var ac := absf(f.rise[a] - f.rise[c])
				var bd := absf(f.rise[b] - f.rise[d])
				if ac > bd or is_equal_approx(ac, bd) and x >= side / 2:
					f.tris.append_array([a, b, c, a, c, d])
				else:
					f.tris.append_array([a, b, d, b, c, d])
				f.paint.append_array([v, v])
				continue
			# a stair in the outline becomes a slope; a real inner corner stays one
			var l: int = get_.call(x - 1, y)
			var r: int = get_.call(x + 1, y)
			var t: int = get_.call(x, y - 1)
			var o: int = get_.call(x, y + 1)
			if int(l > 0) + int(r > 0) + int(t > 0) + int(o > 0) != 2: continue
			if l > 0 and t > 0 and not (get_.call(x - 1, y + 1) > 0 and get_.call(x + 1, y - 1) > 0):
				f.tris.append_array([a, b, d]); f.paint.append(t)
			elif r > 0 and t > 0 and not (get_.call(x + 1, y + 1) > 0 and get_.call(x - 1, y - 1) > 0):
				f.tris.append_array([a, b, c]); f.paint.append(t)
			elif r > 0 and o > 0 and not (get_.call(x + 1, y - 1) > 0 and get_.call(x - 1, y + 1) > 0):
				f.tris.append_array([b, c, d]); f.paint.append(o)
			elif l > 0 and o > 0 and not (get_.call(x - 1, y - 1) > 0 and get_.call(x + 1, y + 1) > 0):
				f.tris.append_array([a, c, d]); f.paint.append(o)
	# the outline: edges that belong to one triangle only. Seams: edges between two paints.
	var open := {}
	var seams: Array[Vector2i] = []
	for t in f.paint.size():
		for e in 3:
			var p := f.tris[t * 3 + e]
			var q := f.tris[t * 3 + (e + 1) % 3]
			var key := Vector2i(mini(p, q), maxi(p, q))
			if open.has(key):
				if open[key][1] != f.paint[t]: seams.append(key)
				open[key] = null
			else: open[key] = [Vector2i(p, q), f.paint[t]]
	for key in open:
		if open[key] == null: continue
		f.rim.append(open[key][0])
		f.rim_paint.append(open[key][1])
	var cut := _links(f.rim)
	var seam := _links(seams)
	for i in cut: seam.erase(i)
	_trim(f, cut, 3)
	_trim(f, seam, 3)
	# how far inside each corner lies, measured from the trimmed outline
	for i in N * N:
		if f.rise[i] <= 0.0: continue
		var p := f.spot[i]
		var reach := f.rise[i] + 1.0
		var low := reach * reach
		for e in f.rim:
			var a := f.spot[e.x]
			var ab := f.spot[e.y] - a
			var ap := p - a
			if absf(ap.x) > reach + 2.0 or absf(ap.y) > reach + 2.0: continue
			var on := ap - ab * clampf(ap.dot(ab) / maxf(0.0001, ab.length_squared()), 0.0, 1.0)
			low = minf(low, on.length_squared())
		f.rise[i] = sqrt(low)
	return f


static func _links(edges: Array[Vector2i]) -> Dictionary:
	var out := {}
	for e in edges:
		for w in [[e.x, e.y], [e.y, e.x]]:
			if not out.has(w[0]): out[w[0]] = []
			out[w[0]].append(w[1])
	return out


## Every point of a line moves towards the middle of its neighbours. Sharp tips stay.
static func _trim(f: Leaf, next: Dictionary, times: int) -> void:
	for pass_ in times:
		var from := f.spot.duplicate()
		for i in next:
			if next[i].size() != 2: continue
			var p := from[i]
			var a := from[next[i][0]]
			var b := from[next[i][1]]
			if (a - p).normalized().dot((b - p).normalized()) > 0.35: continue
			var home := Vector2(i % N, i / N)
			f.spot[i] = home + (p.lerp((a + b) * 0.5, 0.55) - home).limit_length(0.62)


static func _emit(k: PaperKit, f: Leaf, h: PackedFloat32Array, u: float, mid: Vector2, under: bool) -> void:
	var n := f.paint.size()
	var pts := PackedVector3Array()
	pts.resize(N * N)
	for i in N * N:
		pts[i] = Vector3((f.spot[i].x - mid.x) * u, h[i] * u, (f.spot[i].y - mid.y) * u)
	var normals := PackedVector3Array()
	normals.resize(n)
	var pairs := {}                      # edge -> triangle that came first
	var crease := PackedFloat32Array()   # one per edge: 1 = plain paper, 0 = fold, cut or change of colour
	crease.resize(n * 3)
	for t in n:
		var a := pts[f.tris[t * 3]]
		normals[t] = (pts[f.tris[t * 3 + 1]] - a).cross(pts[f.tris[t * 3 + 2]] - a).normalized()
		for e in 3:
			var p := f.tris[t * 3 + e]
			var q := f.tris[t * 3 + (e + 1) % 3]
			var key := mini(p, q) * N * N + maxi(p, q)
			if pairs.has(key):
				var o: int = pairs[key]
				if f.paint[o / 3] == f.paint[t] and normals[o / 3].dot(normals[t]) > 0.80:
					crease[o] = 1.0
					crease[t * 3 + e] = 1.0
			else:
				pairs[key] = t * 3 + e
	for t in n:
		var c := Sketch.color(f.paint[t])
		var stock := PaperKit.PAPER
		match f.paint[t]:
			Sketch.GLASS: stock = PaperKit.CELLO
			Sketch.LAMP: stock = PaperKit.LAMP
			Sketch.ENGINE, Sketch.GUN: c = HullKit.INKY
		if under:
			c = c.darkened(0.30)
			stock = PaperKit.PAPER
		# the shader wants, for each corner, the state of the edge opposite to it
		var ra := crease[t * 3 + 1]
		var rb := crease[t * 3 + 2]
		var rc := crease[t * 3]
		for e in 3:
			var p := pts[f.tris[t * 3 + e]]
			k.verts.append(p)
			k.cols.append(Color(c.r, c.g, c.b, _bend(p.x)))
			k.cust.append_array([1.0 if e == 0 else ra, 1.0 if e == 1 else rb, 1.0 if e == 2 else rc, stock])


static func _wall(k: PaperKit, f: Leaf, high: PackedFloat32Array, low: PackedFloat32Array, u: float, mid: Vector2, c: Color) -> void:
	for i in f.rim.size():
		var e := f.rim[i]
		var a := (f.spot[e.x] - mid) * u
		var b := (f.spot[e.y] - mid) * u
		var v := f.rim_paint[i]
		var col := c if c.a > 0.0 else (HullKit.INKY if v in [Sketch.ENGINE, Sketch.GUN] else Sketch.color(v).darkened(0.10))
		var q := [Vector3(a.x, high[e.x] * u, a.y), Vector3(b.x, high[e.y] * u, b.y), Vector3(b.x, low[e.y] * u, b.y), Vector3(a.x, low[e.x] * u, a.y)]
		for t in [[0, 1, 2], [0, 2, 3]]:
			for j in t:
				k.verts.append(q[j])
				k.cols.append(Color(col.r, col.g, col.b, _bend(q[j].x)))
				k.cust.append_array([1.0, 1.0, 1.0, PaperKit.NOCREASE])


# ------------------------------------------------------------------ engines and guns

## Connected squares of one kind, as rectangles.
static func _spots(s: Sketch, what: int) -> Array:
	var out := []
	for sheet in 2:
		var seen := {}
		for y in Sketch.SIDE:
			for x in Sketch.SIDE:
				if s.at(sheet, x, y) != what or seen.has(Vector2i(x, y)): continue
				var r := Rect2i(x, y, 1, 1)
				var queue: Array[Vector2i] = [Vector2i(x, y)]
				seen[Vector2i(x, y)] = true
				while not queue.is_empty():
					var c: Vector2i = queue.pop_back()
					r = r.merge(Rect2i(c, Vector2i.ONE))
					for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
						if s.at(sheet, c.x + d.x, c.y + d.y) == what and not seen.has(c + d):
							seen[c + d] = true
							queue.append(c + d)
				out.append([r, sheet])
	out.sort_custom(func(a, b): return a[0].get_area() > b[0].get_area())
	return out


static func _parts(k: PaperKit, s: Sketch, _hull: Leaf, ground: PackedFloat32Array, u: float, mid: Vector2) -> void:
	var height := func(p: Vector2, sheet: int) -> float:
		return (ground[clampi(roundi(p.y), 0, N - 1) * N + clampi(roundi(p.x), 0, N - 1)] + (STEP + 0.3 if sheet == Sketch.TOP else 0.0)) * u
	var paint := Color(str(s.livery()[1]))
	for spot in _spots(s, Sketch.ENGINE).slice(0, 8):
		var r: Rect2i = spot[0]
		var many := clampi(roundi(r.size.x / maxf(1.0, r.size.y * 1.2)), 1, 3)
		var wide := r.size.x / float(many)
		var rad := clampf(wide * 0.50 * u, 0.06, 0.24)
		for i in many:
			if k.jets.size() >= 8: break
			var x := (r.position.x + wide * (i + 0.5) - mid.x) * u
			var y: float = height.call(Vector2(r.position.x + wide * (i + 0.5), r.position.y + r.size.y * 0.5), spot[1])
			k.flex = _bend(x)
			HullKit._engine(k, x, y + rad * 0.25, (r.end.y - mid.y) * u - rad * 0.5, rad, maxf(0.10, r.size.y * u * 0.85), HullKit.INKY, paint)
	for spot in _spots(s, Sketch.GUN).slice(0, 6):
		var r: Rect2i = spot[0]
		var c := Vector2(r.position) + Vector2(r.size) * 0.5
		var x := (c.x - mid.x) * u
		k.flex = _bend(x)
		HullKit._gun(k, x, height.call(c, spot[1]) + 0.03, (r.end.y - mid.y) * u - 0.14, (r.position.y - mid.y) * u - 0.12, clampf(r.size.x * u * 0.36, 0.035, 0.09))
	# nothing painted: fire comes out of the stern, shots out of the nose
	if k.jets.is_empty():
		var y := s.bounds().end.y - 1
		var x := _middle(s, y)
		k.flex = 0.0
		HullKit._engine(k, (x - mid.x) * u, height.call(Vector2(x, y), 0) + 0.02, (y + 0.6 - mid.y) * u, 0.10, 0.16, HullKit.INKY, paint)
	if k.muzzles.is_empty():
		var y := s.bounds().position.y
		k.mark_gun(Vector3((_middle(s, y) - mid.x) * u, 0.04, (y - mid.y) * u))


## Where row `y` crosses the hull closest to the middle.
static func _middle(s: Sketch, y: int) -> float:
	var best := Sketch.SIDE * 0.5
	var low := INF
	var x := 0
	while x < Sketch.SIDE:
		var from := x
		while x < Sketch.SIDE and s.at(Sketch.HULL, x, y) > 0: x += 1
		if x > from and absf((from + x) * 0.5 - Sketch.SIDE * 0.5) < low:
			best = (from + x) * 0.5
			low = absf(best - Sketch.SIDE * 0.5)
		x += 1
	return best
