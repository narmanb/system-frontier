class_name ShotField
extends Node3D
## All projectiles and engine flames, one MultiMesh per look.

const CAP := 110
var _kinds := {}
var _count := {}
var flames: MultiMesh
var _flame_n := 0


func setup() -> void:
	flames = MultiMesh.new()
	flames.transform_format = MultiMesh.TRANSFORM_3D
	flames.use_colors = true
	flames.use_custom_data = true
	flames.mesh = _flame().mesh(null)
	flames.instance_count = 120
	flames.visible_instance_count = 0
	flames.custom_aabb = AABB(Vector3(-90000, -60, -90000), Vector3(180000, 120, 180000))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/flame.gdshader")
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = flames
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Three nested tongues, a flat one and an upright one, pointing backwards.
static func _flame() -> PaperKit:
	var k := PaperKit.new(9)
	k.stock = PaperKit.NOCREASE
	k.jitter = 0.0
	for q in [[1.0, 1.0, 0.0, 0.82], [0.62, 0.70, 0.02, 0.93], [0.32, 0.42, 0.04, 1.0]]:
		var w: float = q[0]
		var l: float = q[1]
		var c := Color(q[3], q[3], q[3])
		if q[0] < 0.4:
			c = Color(1.6, 1.6, 1.6)
		k.poly(PackedVector3Array([Vector3(-0.5 * w, q[2], 0), Vector3(0.5 * w, q[2], 0), Vector3(0.62 * w, q[2], 0.34 * l), Vector3(0, q[2], l), Vector3(-0.62 * w, q[2], 0.34 * l)]), c)
	k.poly(PackedVector3Array([Vector3(0, -0.4, 0), Vector3(0, 0.4, 0), Vector3(0, 0.42, 0.3), Vector3(0, 0, 0.85), Vector3(0, -0.42, 0.3)]), Color(0.9, 0.9, 0.9))
	return k


static var _shot_mesh := {}

static func warm(kind: String) -> Mesh:
	if not _shot_mesh.has(kind):
		_shot_mesh[kind] = (ThingKit.paper_missile() if kind == "dart" else GearKit.shot(kind)).mesh(Skins.paper())
	return _shot_mesh[kind]


func _of(kind: String) -> MultiMesh:
	if not _kinds.has(kind):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = warm(kind)
		mm.instance_count = CAP
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-90000, -60, -90000), Vector3(180000, 120, 180000))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_kinds[kind] = mm
	return _kinds[kind]


func begin() -> void:
	for k in _kinds:
		_count[k] = 0
	_flame_n = 0


func shot(kind: String, at: Vector3, heading: float, size := 1.0, spin := 0.0) -> void:
	var mm := _of(kind)
	var n: int = _count.get(kind, 0)
	if n >= CAP:
		return
	mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, Space.yaw(heading) + spin).scaled(Vector3.ONE * size), at))
	_count[kind] = n + 1


func flame(xf: Transform3D, width: float, length: float, color: Color, power: float, seed_: float) -> void:
	if _flame_n >= flames.instance_count or power < 0.03:
		return
	flames.set_instance_transform(_flame_n, xf * Transform3D(Basis.from_scale(Vector3(width, width, length))))
	flames.set_instance_color(_flame_n, color)
	flames.set_instance_custom_data(_flame_n, Color(seed_, power, 0, 0))
	_flame_n += 1


func finish() -> void:
	for k in _kinds:
		(_kinds[k] as MultiMesh).visible_instance_count = _count.get(k, 0)
	flames.visible_instance_count = _flame_n
