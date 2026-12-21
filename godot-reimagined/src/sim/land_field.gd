class_name LandField
extends RefCounted
## A seamless height field measured in "sheets" (0..LEVELS). Pure data: the view cuts the
## landscape out of it and the chart (minimap) prints it. Deterministic for a given seed.

const LEVELS := 8

var size := Vector2(3600, 2520)     ## sector size in simulation pixels
var nx := 0
var ny := 0
var h := PackedFloat32Array()       ## (nx + 1) * (ny + 1); last row/column repeat the first


func generate(seed_value: int, sector: Vector2, biome: Dictionary, cell_px := 18.0, clearings: Array = []) -> void:
	size = sector
	nx = maxi(8, roundi(sector.x / cell_px))
	ny = maxi(8, roundi(sector.y / cell_px))
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = float(biome.get("frequency", 0.0013))
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = int(biome.get("octaves", 3))
	noise.fractal_gain = 0.42
	noise.domain_warp_enabled = float(biome.get("warp", 0.0)) > 0.0
	noise.domain_warp_amplitude = float(biome.get("warp", 0.0))
	noise.domain_warp_frequency = noise.frequency * 1.7
	noise.domain_warp_fractal_type = FastNoiseLite.DOMAIN_WARP_FRACTAL_NONE
	var ridge := float(biome.get("ridge", 0.0))
	var raw := PackedFloat32Array()
	raw.resize((nx + 1) * (ny + 1))
	var sx := size.x / nx
	var sy := size.y / ny
	for j in ny:
		for i in nx:
			var v := _seamless(noise, i * sx, j * sy)
			if ridge > 0.0:
				v = lerpf(v, 0.42 - absf(v) * 1.5, ridge)
			raw[j * (nx + 1) + i] = v
	for j in ny:
		raw[j * (nx + 1) + nx] = raw[j * (nx + 1)]
	for i in nx + 1:
		raw[ny * (nx + 1) + i] = raw[i]
	_equalise(raw, biome.get("coverage", []))
	for c in clearings:
		_clear(c["pos"], float(c["r"]), float(c.get("level", -1.0)))


func _seamless(n: FastNoiseLite, x: float, y: float) -> float:
	const BAND := 0.24
	var v := n.get_noise_2d(x, y)
	var fx := smoothstep(0.0, 1.0, (x / size.x - (1.0 - BAND)) / BAND)
	var fy := smoothstep(0.0, 1.0, (y / size.y - (1.0 - BAND)) / BAND)
	if fx > 0.0:
		v = lerpf(v, n.get_noise_2d(x - size.x, y), fx) / sqrt(fx * fx + (1.0 - fx) * (1.0 - fx))
	if fy > 0.0:
		var w := n.get_noise_2d(x, y - size.y)
		if fx > 0.0:
			w = lerpf(w, n.get_noise_2d(x - size.x, y - size.y), fx) / sqrt(fx * fx + (1.0 - fx) * (1.0 - fx))
		v = lerpf(v, w, fy) / sqrt(fy * fy + (1.0 - fy) * (1.0 - fy))
	return v


## Remaps noise so every sheet covers the share of the sector its biome asks for.
func _equalise(raw: PackedFloat32Array, coverage: Array) -> void:
	var sorted := raw.duplicate()
	sorted.sort()
	var cuts := PackedFloat32Array()
	cuts.append(sorted[0])
	var acc := 0.0
	for k in LEVELS:
		acc += float(coverage[k]) if k < coverage.size() else 1.0 / LEVELS
		cuts.append(sorted[clampi(int(acc * (sorted.size() - 1)), 0, sorted.size() - 1)])
	cuts[LEVELS] = sorted[sorted.size() - 1]
	h.resize(raw.size())
	for idx in raw.size():
		var v := raw[idx]
		var k := 0
		while k < LEVELS - 1 and v >= cuts[k + 1]:
			k += 1
		h[idx] = k + clampf((v - cuts[k]) / maxf(1e-6, cuts[k + 1] - cuts[k]), 0.0, 0.999)


## Flattens a disc so landmarks and mission objects sit on calm ground.
func _clear(at: Vector2, r: float, level: float) -> void:
	var target := level if level >= 0.0 else clampf(sample(at), 1.6, 4.6)
	var ci := int(r / size.x * nx) + 2
	var cj := int(r / size.y * ny) + 2
	var bi := int(at.x / size.x * nx)
	var bj := int(at.y / size.y * ny)
	for dj in range(-cj, cj + 1):
		for di in range(-ci, ci + 1):
			var i := posmod(bi + di, nx)
			var j := posmod(bj + dj, ny)
			var p := Vector2((bi + di) * size.x / nx, (bj + dj) * size.y / ny)
			var k := smoothstep(1.0, 0.45, p.distance_to(at) / r)
			if k <= 0.0:
				continue
			var idx := j * (nx + 1) + i
			h[idx] = lerpf(h[idx], floorf(target) + 0.5, k)
			if i == 0: h[j * (nx + 1) + nx] = h[idx]
			if j == 0: h[ny * (nx + 1) + i] = h[idx]
			if i == 0 and j == 0: h[ny * (nx + 1) + nx] = h[idx]


## Continuous sheet value at a simulation position (bilinear, wrapping).
func sample(p: Vector2) -> float:
	var fx := fposmod(p.x, size.x) / size.x * nx
	var fy := fposmod(p.y, size.y) / size.y * ny
	var i := mini(int(fx), nx - 1)
	var j := mini(int(fy), ny - 1)
	var tx := fx - i
	var ty := fy - j
	var a := h[j * (nx + 1) + i]
	var b := h[j * (nx + 1) + i + 1]
	var c := h[(j + 1) * (nx + 1) + i]
	var d := h[(j + 1) * (nx + 1) + i + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)


var _slopes := PackedFloat32Array()

## Per-vertex gradient magnitude in sheets per view unit (cached; smooth across cells).
func slopes() -> PackedFloat32Array:
	if _slopes.size() == h.size():
		return _slopes
	var out := PackedFloat32Array()
	out.resize(h.size())
	var w := nx + 1
	var ix := nx / size.x * Space.PX * 0.5
	var iy := ny / size.y * Space.PX * 0.5
	for j in ny + 1:
		var ju := posmod(j - 1, ny) * w
		var jd := posmod(j + 1, ny) * w
		for i in nx + 1:
			var gx := (h[(j % ny) * w + posmod(i + 1, nx)] - h[(j % ny) * w + posmod(i - 1, nx)]) * ix
			var gy := (h[jd + i % nx] - h[ju + i % nx]) * iy
			out[j * w + i] = sqrt(gx * gx + gy * gy)
	_slopes = out
	return out


func level_at(p: Vector2) -> int:
	return clampi(int(sample(p)), 0, LEVELS - 1)
