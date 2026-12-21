class_name PaperFx
extends Node3D
## Effects made of cut paper. Every pool is one MultiMesh ring buffer animated by a shader,
## so an explosion costs a handful of buffer writes and one draw call per pool.

const SHARD := 0
const PUFF := 1
const BURST := 2
const RING := 3
const DASH := 4
const STRIP := 5
const SPARK := 6

var clock := 0.0
var detail := 2
var _pools: Array[MultiMesh] = []
var _next: PackedInt32Array = []
var _mats: Array[ShaderMaterial] = []
var _rng := RandomNumberGenerator.new()


func setup(quality: int) -> void:
	detail = quality
	var k: float = [0.4, 0.7, 1.0][quality]
	_pool(_shard(), int(520 * k), {})
	_pool(_puff(), int(200 * k), {})
	_pool(_star(), int(48 * k) + 8, {"quantise": 24.0})
	_pool(_hoop(), 40, {"pop": 1.0, "ring_mode": 1.0})
	_pool(_dash(), int(420 * k), {})
	_pool(_strip(), int(160 * k), {})
	_pool(_spark(), int(320 * k), {})


func _pool(kit: PaperKit, n: int, params: Dictionary) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = kit.mesh(null)
	mm.instance_count = n
	mm.custom_aabb = AABB(Vector3(-90000, -60, -90000), Vector3(180000, 120, 180000))
	for i in n:
		mm.set_instance_custom_data(i, Color(-100, 0.001, 0, 0))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fx.gdshader")
	mat.set_shader_parameter("grain", Skins.grain())
	for p in params:
		mat.set_shader_parameter(p, params[p])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_pools.append(mm)
	_mats.append(mat)
	_next.append(0)


func tick(dt: float) -> void:
	clock += dt
	for m in _mats:
		m.set_shader_parameter("clock", clock)


# ------------------------------------------------------------------ meshes

static func _shard() -> PaperKit:
	var k := PaperKit.new(1)
	k.stock = PaperKit.NOCREASE
	k.tri(Vector3(-0.5, 0, 0.3), Vector3(0.45, 0.10, 0.36), Vector3(0.08, 0, -0.55), Color.WHITE)
	k.tri(Vector3(0.45, 0.10, 0.36), Vector3(0.40, 0, -0.30), Vector3(0.08, 0, -0.55), Color("#e6e6e6"))
	return k


static func _puff() -> PaperKit:
	var k := PaperKit.new(2)
	k.stock = PaperKit.NOCREASE
	k.jitter = 0.0
	for layer in 2:
		var n := 20
		var rim := PackedVector3Array()
		for i in n:
			var a := TAU * i / n
			var r := (1.0 - layer * 0.36) * (0.86 + 0.14 * absf(sin(a * 3.5)))
			rim.append(Vector3(cos(a) * r - layer * 0.10, layer * 0.20, sin(a) * r - layer * 0.14))
		k.poly(rim, Color.WHITE if layer == 1 else Color("#d2d2d2"))
		for i in n:
			k.quad(rim[(i + 1) % n], rim[i], rim[i] - Vector3(0, 0.12, 0), rim[(i + 1) % n] - Vector3(0, 0.12, 0), Color("#b8b8b8"))
	return k


static func _star() -> PaperKit:
	var k := PaperKit.new(3)
	k.stock = PaperKit.NOCREASE
	k.jitter = 0.0
	for layer in 3:
		var n := 22
		var pts := PackedVector3Array()
		var s: float = [1.0, 0.70, 0.40][layer]
		for i in n:
			var a := TAU * i / n + layer * 0.14
			var r := s * (1.0 if i % 2 == 0 else 0.58) * (1.0 + 0.16 * sin(i * 2.7 + layer))
			pts.append(Vector3(cos(a) * r, layer * 0.10, sin(a) * r))
		for i in n:
			k.tri(Vector3(0, layer * 0.10 + 0.03, 0), pts[(i + 1) % n], pts[i], [Color("#ffb0a0"), Color("#ffe6a8"), Color.WHITE][layer])
	return k


static func _hoop() -> PaperKit:
	var k := PaperKit.new(4)
	k.stock = PaperKit.NOCREASE
	k.jitter = 0.0
	var n := 40
	for i in n:
		var d0 := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
		var d1 := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
		k.quad(d0, d1, d1 * 0.5, d0 * 0.5, Color.WHITE)
	return k


static func _dash() -> PaperKit:
	var k := PaperKit.new(5)
	k.stock = PaperKit.NOCREASE
	k.quad(Vector3(-0.22, 0, -0.5), Vector3(0.22, 0, -0.5), Vector3(0.22, 0, 0.5), Vector3(-0.22, 0, 0.5), Color.WHITE)
	return k


static func _strip() -> PaperKit:
	var k := PaperKit.new(6)
	k.stock = PaperKit.NOCREASE
	for i in 5:
		var z0 := -0.9 + i * 0.36
		var y0 := 0.14 * sin(i * 1.4)
		var y1 := 0.14 * sin((i + 1) * 1.4)
		k.quad(Vector3(-0.09, y0, z0), Vector3(0.09, y0, z0), Vector3(0.09, y1, z0 + 0.36), Vector3(-0.09, y1, z0 + 0.36), Color.WHITE if i % 2 == 0 else Color("#dcdcdc"))
	return k


static func _spark() -> PaperKit:
	var k := PaperKit.new(7)
	k.stock = PaperKit.NOCREASE
	k.jitter = 0.0
	k.quad(Vector3(0, 0, -1), Vector3(0.14, 0.02, 0.1), Vector3(0, 0, 0.5), Vector3(-0.14, 0.02, 0.1), Color.WHITE)
	return k


# ------------------------------------------------------------------ spawning

func emit(pool: int, at: Vector3, vel: Vector3, size: Vector2, life: float, color: Color, glow := 0.0, drag := 0.0, rise := 0.0, spin := 0.0, yaw := 0.0, tumble := 0.0) -> void:
	var mm := _pools[pool]
	var i := _next[pool]
	_next[pool] = (i + 1) % mm.instance_count
	mm.set_instance_transform(i, Transform3D(Basis(vel, Vector3(size.x, size.y, drag), Vector3(spin, rise, yaw)), at))
	mm.set_instance_color(i, Color(color.r, color.g, color.b, glow))
	mm.set_instance_custom_data(i, Color(clock, life, _rng.randf(), tumble))


func rnd(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


func _spray(speed: float, up := 0.5) -> Vector3:
	var a := _rng.randf() * TAU
	var v := speed * sqrt(_rng.randf_range(0.08, 1.0))
	return Vector3(cos(a) * v, _rng.randf_range(-0.15, up) * speed, sin(a) * v)


func confetti(at: Vector3, n: int, colors: Array, speed := 5.0, size := 0.26, base := Vector3.ZERO, life := 1.0) -> void:
	for i in int(n * [0.5, 0.75, 1.0][detail]):
		var c: Color = colors[_rng.randi() % colors.size()]
		emit(SHARD, at, base + _spray(speed, 0.7), Vector2(size * rnd(0.5, 1.3), size * 0.5), life * rnd(0.6, 1.3), c, 0.06, 2.0, -3.4, rnd(-6, 6), rnd(0, TAU), rnd(-12, 12))


func smoke(at: Vector3, n: int, c: Color, speed := 1.2, size := 0.5, life := 1.0, glow := 0.0) -> void:
	for i in n:
		emit(PUFF, at + Vector3(rnd(-0.2, 0.2), rnd(-0.25, 0.0), rnd(-0.2, 0.2)), _spray(speed, 0.3), Vector2(size * rnd(0.35, 0.6), size * rnd(0.9, 1.4)), life * rnd(0.7, 1.2), c.lightened(rnd(0.0, 0.12)), glow, 1.6, 0.5, rnd(-0.8, 0.8), rnd(0, TAU))


func star(at: Vector3, size: float, life: float, c: Color, glow := 0.7) -> void:
	emit(BURST, at, Vector3.ZERO, Vector2(size * 0.35, size), life, c, glow, 0.0, 0.0, rnd(-1.5, 1.5), rnd(0, TAU))


func ring(at: Vector3, r0: float, r1: float, life: float, c: Color, glow := 0.5) -> void:
	emit(RING, at, Vector3.ZERO, Vector2(r0, r1), life, c, glow)


func sparks(at: Vector3, n: int, c: Color, speed := 7.0, size := 0.30, base := Vector3.ZERO, life := 0.32) -> void:
	for i in int(n * [0.6, 0.8, 1.0][detail]):
		var v := base + _spray(speed, 0.35)
		emit(SPARK, at, v, Vector2(size, size * 0.4), life * rnd(0.6, 1.3), c, 0.9, 3.0, 0.0, 0.0, atan2(-v.x, -v.z))


func ribbons(at: Vector3, n: int, colors: Array, speed := 5.0, size := 0.6, base := Vector3.ZERO) -> void:
	for i in n:
		emit(STRIP, at, base + _spray(speed, 0.8), Vector2(size * rnd(0.6, 1.2), size * 0.6), rnd(0.9, 1.7), colors[_rng.randi() % colors.size()], 0.05, 1.8, -2.6, rnd(-3, 3), rnd(0, TAU), rnd(-8, 8))


## A ship torn apart: flash, ring, scraps in its own colours, singed puffs.
func wreck(at: Vector3, colors: Array, size: float, base := Vector3.ZERO) -> void:
	star(at + Vector3(0, 0.5, 0), 1.9 * size, 0.26, Color("#ff9a4a"), 0.9)
	star(at + Vector3(0, 0.6, 0), 1.2 * size, 0.20, Color("#fff0c0"), 1.0)
	ring(at, 0.4 * size, 2.7 * size, 0.42, Color("#ffe2b0"), 0.55)
	confetti(at, int(26 * size), colors, 6.6 * sqrt(size), 0.34 * sqrt(size), base * 0.6, 1.25)
	ribbons(at, int(5 * size), colors, 5.0, 0.6, base * 0.6)
	smoke(at, int(5 * size), Color("#5a4a5e"), 2.0 * size, 0.85 * size, 1.1)
	smoke(at, int(4 * size), Color("#ff8a4a"), 1.3 * size, 0.65 * size, 0.42, 0.7)
	sparks(at, int(14 * size), Color("#ffd98a"), 10.0, 0.42, base * 0.4, 0.42)
