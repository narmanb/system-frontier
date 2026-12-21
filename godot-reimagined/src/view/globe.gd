class_name Globe
extends RefCounted
## Paper planets. A subdivided icosahedron is cut into raised sheets by a noise field, the same
## way the landscape is, so worlds seen from orbit match the ground you fly over.

const SHEETS := 6


## Pure data, safe on a worker thread. kind: "land", "bands" (gas giant) or "crater" (moon).
static func cut(seed_value: int, radius: float, kind := "land", sub := 5, thick := 0.16, coverage: Array = []) -> Dictionary:
	var ico := _sphere(sub)
	var pts: PackedVector3Array = ico[0]
	var idx: PackedInt32Array = ico[1]
	var val := _field(pts, seed_value, kind)
	_equalise(val, coverage if not coverage.is_empty() else [0.30, 0.18, 0.18, 0.15, 0.11, 0.08])
	# Smooth slope per vertex: average edge gradient.
	var acc := PackedFloat32Array(); acc.resize(pts.size())
	var cnt := PackedFloat32Array(); cnt.resize(pts.size())
	for t in range(0, idx.size(), 3):
		for e in 3:
			var a := idx[t + e]
			var b := idx[t + (e + 1) % 3]
			var g := absf(val[a] - val[b]) / (pts[a].distance_to(pts[b]) * radius)
			acc[a] += g; cnt[a] += 1.0
			acc[b] += g; cnt[b] += 1.0
	for i in acc.size():
		acc[i] = maxf(acc[i] / maxf(cnt[i], 1.0) * 1.35, 0.05)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var sl := PackedVector2Array()
	var hv := [0.0, 0.0, 0.0]
	var pv := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var sv := [0.0, 0.0, 0.0]
	for t in range(0, idx.size(), 3):
		for e in 3:
			var i := idx[t + e]
			hv[e] = val[i]; pv[e] = pts[i]; sv[e] = acc[i]
		var kmin := int(minf(hv[0], minf(hv[1], hv[2])))
		var kmax := int(maxf(hv[0], maxf(hv[1], hv[2])))
		var r0 := radius + kmin * thick
		for e in 3:
			verts.append(pv[e] * r0); norms.append(pv[e]); uvs.append(Vector2(hv[e], kmin)); sl.append(Vector2(sv[e], 0))
		for k in range(kmin + 1, kmax + 1):
			var kk := float(k)
			var r := radius + k * thick
			var poly := PackedVector3Array(); var ph := PackedFloat32Array(); var ps := PackedFloat32Array()
			var leave := Vector3.ZERO; var enter := Vector3.ZERO
			for e in 3:
				var f := (e + 1) % 3
				var ha: float = hv[e]; var hb: float = hv[f]
				if ha >= kk:
					poly.append(pv[e]); ph.append(ha); ps.append(sv[e])
				if (ha >= kk) != (hb >= kk):
					var m: float = (kk - ha) / (hb - ha)
					var q: Vector3 = (pv[e] as Vector3).lerp(pv[f], m).normalized()
					poly.append(q); ph.append(kk); ps.append(lerpf(sv[e], sv[f], m))
					if ha >= kk: leave = q
					else: enter = q
			for i in range(1, poly.size() - 1):
				for j in [0, i, i + 1]:
					verts.append(poly[j] * r); norms.append(poly[j]); uvs.append(Vector2(ph[j], kk)); sl.append(Vector2(ps[j], 0))
			var lo := r - thick
			var n := (leave - enter).cross(leave + enter).normalized()
			var mid := (leave + enter) * 0.5
			var top := Vector2(kk, -kk - 1.0); var bot := Vector2(kk - 1.0, -kk - 1.0)
			var quad := [leave * r, enter * r, enter * lo, leave * lo]
			# Face away from the raised side.
			var inside := poly[0] if poly.size() > 0 else mid
			if n.dot(inside - mid) > 0.0:
				n = -n
			var order := [0, 1, 2, 0, 2, 3]
			if (quad[1] - quad[0]).cross(quad[2] - quad[0]).dot(n) > 0.0:
				order = [0, 2, 1, 0, 3, 2]
			for o in order:
				verts.append(quad[o]); norms.append(n); uvs.append(top if o < 2 else bot); sl.append(Vector2.ONE)
	return {"verts": verts, "norms": norms, "uvs": uvs, "slopes": sl}


static func mesh(data: Dictionary, mat: Material) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data["verts"]
	arrays[Mesh.ARRAY_NORMAL] = data["norms"]
	arrays[Mesh.ARRAY_TEX_UV] = data["uvs"]
	arrays[Mesh.ARRAY_TEX_UV2] = data["slopes"]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, mat)
	return m


static func material(colors: Array, air: Color, air_amount := 0.55, cities := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/globe.gdshader")
	m.set_shader_parameter("grain", Skins.grain())
	var c := PackedColorArray()
	for i in 8:
		c.append(Color(str(colors[mini(i, colors.size() - 1)])))
	m.set_shader_parameter("sheet_color", c)
	m.set_shader_parameter("air_color", air)
	m.set_shader_parameter("air", air_amount)
	m.set_shader_parameter("cities", cities)
	return m


## Flat ring system cut from card: concentric bands with gaps, two-sided.
static func rings(inner: float, outer: float, colors: Array, seed_value: int, mat: Material) -> ArrayMesh:
	var k := PaperKit.new(seed_value)
	k.stock = PaperKit.NOCREASE
	k.jitter = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var r := inner
	var n := 72
	while r < outer:
		var w := rng.randf_range(0.10, 0.55) * (outer - inner) * 0.28
		var y := rng.randf_range(-0.05, 0.05)
		var c := Color(str(colors[rng.randi() % colors.size()]))
		var e := minf(r + w, outer)
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			k.quad(Vector3(cos(a0) * r, y, sin(a0) * r), Vector3(cos(a0) * e, y, sin(a0) * e),
				Vector3(cos(a1) * e, y, sin(a1) * e), Vector3(cos(a1) * r, y, sin(a1) * r), c)
		r = e + rng.randf_range(0.02, 0.10) * (outer - inner) * 0.5
	return k.mesh(mat)


static func _field(pts: PackedVector3Array, seed_value: int, kind: String) -> PackedFloat32Array:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.72
	n.fractal_octaves = 2
	n.fractal_gain = 0.34
	var out := PackedFloat32Array()
	out.resize(pts.size())
	var craters := []
	if kind == "crater":
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		for i in 15:
			craters.append([Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf_range(0.18, 0.46)])
	for i in pts.size():
		var p := pts[i]
		var w := Vector3(n.get_noise_3dv(p * 1.3 + Vector3(7, 0, 0)), n.get_noise_3dv(p * 1.3 + Vector3(0, 9, 0)), n.get_noise_3dv(p * 1.3 + Vector3(0, 0, 5)))
		var v := n.get_noise_3dv(p + w * 0.7)
		if kind == "bands":
			v = sin(p.y * 7.5 + w.x * 1.5 + seed_value) * 0.7 + sin(p.y * 17.0 + w.y * 2.2) * 0.35 + v * 0.35
		elif kind == "crater":
			v *= 0.22
			for c in craters:
				var d: float = acos(clampf(p.dot(c[0]), -1.0, 1.0)) / float(c[1])
				if d < 1.35:
					v += 0.42 * exp(-pow((d - 1.0) * 5.0, 2.0)) - 0.46 * (1.0 - smoothstep(0.55, 0.95, d))
		out[i] = v
	return out


static func _equalise(val: PackedFloat32Array, coverage: Array) -> void:
	var s := val.duplicate()
	s.sort()
	var cuts := [s[0]]
	var acc := 0.0
	for k in SHEETS:
		acc += float(coverage[k])
		cuts.append(s[clampi(int(acc * (s.size() - 1)), 0, s.size() - 1)])
	cuts[SHEETS] = s[s.size() - 1]
	for i in val.size():
		var k := 0
		while k < SHEETS - 1 and val[i] >= cuts[k + 1]:
			k += 1
		val[i] = k + clampf((val[i] - cuts[k]) / maxf(1e-6, cuts[k + 1] - cuts[k]), 0.0, 0.999)


static var _cache := {}

static func _sphere(sub: int) -> Array:
	if _cache.has(sub):
		return _cache[sub]
	var t := (1.0 + sqrt(5.0)) * 0.5
	var pts := PackedVector3Array([Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)])
	for i in pts.size(): pts[i] = pts[i].normalized()
	var idx := PackedInt32Array([0,5,11, 0,1,5, 0,7,1, 0,10,7, 0,11,10, 1,9,5, 5,4,11, 11,2,10, 10,6,7, 7,8,1,
		3,4,9, 3,2,4, 3,6,2, 3,8,6, 3,9,8, 4,5,9, 2,11,4, 6,10,2, 8,7,6, 9,1,8])
	for s in sub:
		var mids := {}
		var next := PackedInt32Array()
		for i in range(0, idx.size(), 3):
			var a := idx[i]; var b := idx[i + 1]; var c := idx[i + 2]
			var m := [0, 0, 0]
			var e := [[a, b], [b, c], [c, a]]
			for q in 3:
				var lo := mini(e[q][0], e[q][1]); var hi := maxi(e[q][0], e[q][1])
				var key := lo * 1000003 + hi
				if not mids.has(key):
					mids[key] = pts.size()
					pts.append(((pts[lo] + pts[hi]) * 0.5).normalized())
				m[q] = mids[key]
			next.append_array(PackedInt32Array([a, m[0], m[2], m[0], b, m[1], m[2], m[1], c, m[0], m[1], m[2]]))
		idx = next
	_cache[sub] = [pts, idx]
	return _cache[sub]
