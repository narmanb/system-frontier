class_name Terrain
extends Node3D
## Cuts a LandField into stacked paper sheets. Each chunk is one mesh; every frame chunks
## hop to whichever wrapped copy is closest to the camera, so the sector never shows a seam.
## Deep sheets are seen from so far away that the view can be wider than the sector itself:
## twins then draw the next copies as well.

var field: LandField
var material: ShaderMaterial
var chunks: Array[Node3D] = []
var _twins: Array = []                 # per chunk: the copies one sector over in x, in y and in both
var _centres: PackedVector2Array = []
var _extent := Vector2.ONE


## Builds mesh arrays only, so it is safe to call from a worker thread.
static func cut(f: LandField, chunk_px := 760.0, base := Space.LAND_BASE, sheet := Space.SHEET) -> Array:
	var cx := maxi(1, roundi(f.size.x / chunk_px))
	var cy := maxi(1, roundi(f.size.y / chunk_px))
	var out := []
	for j in cy:
		for i in cx:
			var i0 := f.nx * i / cx
			var i1 := f.nx * (i + 1) / cx
			var j0 := f.ny * j / cy
			var j1 := f.ny * (j + 1) / cy
			out.append(_cut_chunk(f, i0, i1, j0, j1, base, sheet))
	return out


static func _cut_chunk(f: LandField, i0: int, i1: int, j0: int, j1: int, base: float, sheet: float) -> Dictionary:
	var sx := f.size.x / f.nx / Space.PX
	var sz := f.size.y / f.ny / Space.PX
	var centre := Vector2((i0 + i1) * 0.5 * sx, (j0 + j1) * 0.5 * sz)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()       # x: continuous sheet value, y: sheet index (tops) or -(index + 1) (walls)
	var slopes := PackedVector2Array()    # x: smoothed |gradient| in sheets per view unit
	var up := Vector3.UP
	var sl := f.slopes()
	var px := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var hv := [0.0, 0.0, 0.0, 0.0]
	var sv := [0.0, 0.0, 0.0, 0.0]
	var w := f.nx + 1
	for j in range(j0, j1):
		var z0 := j * sz - centre.y
		var z1 := (j + 1) * sz - centre.y
		for i in range(i0, i1):
			var a := f.h[j * w + i]
			var b := f.h[j * w + i + 1]
			var c := f.h[(j + 1) * w + i + 1]
			var d := f.h[(j + 1) * w + i]
			var x0 := i * sx - centre.x
			var x1 := (i + 1) * sx - centre.x
			var kmin := int(minf(minf(a, b), minf(c, d)))
			var kmax := int(maxf(maxf(a, b), maxf(c, d)))
			var y := base + kmin * sheet
			var kf := float(kmin)
			var va := Vector3(x0, y, z0)
			var vb := Vector3(x1, y, z0)
			var vc := Vector3(x1, y, z1)
			var vd := Vector3(x0, y, z1)
			verts.append(va); verts.append(vb); verts.append(vc)
			verts.append(va); verts.append(vc); verts.append(vd)
			uvs.append(Vector2(a, kf)); uvs.append(Vector2(b, kf)); uvs.append(Vector2(c, kf))
			uvs.append(Vector2(a, kf)); uvs.append(Vector2(c, kf)); uvs.append(Vector2(d, kf))
			var sa := Vector2(sl[j * w + i], 0)
			var sb := Vector2(sl[j * w + i + 1], 0)
			var sc := Vector2(sl[(j + 1) * w + i + 1], 0)
			var sd := Vector2(sl[(j + 1) * w + i], 0)
			slopes.append(sa); slopes.append(sb); slopes.append(sc)
			slopes.append(sa); slopes.append(sc); slopes.append(sd)
			for n in 6: norms.append(up)
			if kmax == kmin:
				continue
			px[0] = Vector2(x0, z0); px[1] = Vector2(x1, z0); px[2] = Vector2(x1, z1); px[3] = Vector2(x0, z1)
			hv[0] = a; hv[1] = b; hv[2] = c; hv[3] = d
			sv[0] = sa.x; sv[1] = sb.x; sv[2] = sc.x; sv[3] = sd.x
			for k in range(kmin + 1, kmax + 1):
				var ky := base + k * sheet
				var kk := float(k)
				var poly := PackedVector3Array()
				var ph := PackedFloat32Array()
				var ps := PackedVector2Array()
				var leave := Vector2.ZERO
				var has_leave := false
				var first_enter := Vector2.ZERO
				var has_first := false
				for e in 4:
					var p0: Vector2 = px[e]
					var p1: Vector2 = px[(e + 1) & 3]
					var h0: float = hv[e]
					var h1: float = hv[(e + 1) & 3]
					if h0 >= kk:
						poly.append(Vector3(p0.x, ky, p0.y)); ph.append(h0); ps.append(Vector2(sv[e], 0))
					if (h0 >= kk) != (h1 >= kk):
						var q := p0.lerp(p1, (kk - h0) / (h1 - h0))
						poly.append(Vector3(q.x, ky, q.y)); ph.append(kk)
						ps.append(Vector2(lerpf(sv[e], sv[(e + 1) & 3], (kk - h0) / (h1 - h0)), 0))
						if h0 >= kk:
							leave = q; has_leave = true
						elif has_leave:
							_wall(verts, norms, uvs, leave, q, ky, kk, sheet)
							has_leave = false
						else:
							first_enter = q; has_first = true
				if has_leave and has_first:
					_wall(verts, norms, uvs, leave, first_enter, ky, kk, sheet)
				while slopes.size() < verts.size():
					slopes.append(Vector2.ONE)
				for t in range(1, poly.size() - 1):
					verts.append(poly[0]); verts.append(poly[t]); verts.append(poly[t + 1])
					uvs.append(Vector2(ph[0], kk)); uvs.append(Vector2(ph[t], kk)); uvs.append(Vector2(ph[t + 1], kk))
					norms.append(up); norms.append(up); norms.append(up)
					slopes.append(ps[0]); slopes.append(ps[t]); slopes.append(ps[t + 1])
	return {"centre": centre, "verts": verts, "norms": norms, "uvs": uvs, "slopes": slopes,
		"extent": Vector2((i1 - i0) * sx, (j1 - j0) * sz)}


static func _wall(verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, p: Vector2, q: Vector2, y: float, k: float, sheet: float) -> void:
	var dir := (q - p).normalized()
	var n := Vector3(dir.y, 0, -dir.x)      # the sheet lies to the right of p -> q
	var y0 := y - sheet
	var a := Vector3(p.x, y, p.y)
	var b := Vector3(q.x, y, q.y)
	var c := Vector3(q.x, y0, q.y)
	var d := Vector3(p.x, y0, p.y)
	verts.append(a); verts.append(c); verts.append(b)
	verts.append(a); verts.append(d); verts.append(c)
	var t := Vector2(k, -k - 1.0)
	var u := Vector2(k - 1.0, -k - 1.0)
	uvs.append(t); uvs.append(u); uvs.append(t)
	uvs.append(t); uvs.append(u); uvs.append(u)
	for i in 6: norms.append(n)


func build(f: LandField, cut_chunks: Array, mat: ShaderMaterial) -> void:
	field = f
	material = mat
	_extent = f.size / Space.PX
	for c in cut_chunks:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = c["verts"]
		arrays[Mesh.ARRAY_NORMAL] = c["norms"]
		arrays[Mesh.ARRAY_TEX_UV] = c["uvs"]
		arrays[Mesh.ARRAY_TEX_UV2] = c["slopes"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, mat)
		var holder := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		holder.add_child(mi)
		add_child(holder)
		chunks.append(holder)
		_centres.append(c["centre"])
		holder.position = Vector3(c["centre"].x, 0, c["centre"].y)


## Draws the second-nearest copies too. Call it once everything has been planted on the chunks.
func add_twins() -> void:
	for n in chunks:
		var set_ := []
		for i in 3:
			var twin := n.duplicate() as Node3D
			add_child(twin)
			set_.append(twin)
		_twins.append(set_)


## Moves every chunk to the wrapped copy nearest `focus` (view units on the ground plane).
func recentre(focus: Vector3) -> void:
	for i in chunks.size():
		var c := _centres[i]
		var x := c.x + roundf((focus.x - c.x) / _extent.x) * _extent.x
		var z := c.y + roundf((focus.z - c.y) / _extent.y) * _extent.y
		var n := chunks[i]
		if absf(n.position.x - x) > 0.01 or absf(n.position.z - z) > 0.01:
			n.position = Vector3(x, 0, z)
		if i >= _twins.size():
			continue
		var x2 := x + (_extent.x if focus.x > x else -_extent.x)
		var z2 := z + (_extent.y if focus.z > z else -_extent.y)
		for k in 3:
			var twin: Node3D = _twins[i][k]
			var to := Vector3(x if k == 1 else x2, 0, z if k == 0 else z2)
			if not twin.position.is_equal_approx(to):
				twin.position = to
