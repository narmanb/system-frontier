class_name Warmup
extends Node3D
## Draws one speck with every material the fight will need, so shaders compile behind the
## loading window instead of at the first explosion.

static func make(at: Vector3) -> Warmup:
	var w := Warmup.new()
	w.position = at
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.05, 0.05)
	for s in ["beam", "range", "bubble"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % s)
		w._speck(quad, m)
	w._speck(ThingView.made("lampred", func(): return GearKit.lamp_ball(Color("#ff5a4a"), 0.17)), null)
	w._speck(CraftView.boss_mesh("warm", func(): return BossKit.splat(3, 0.2, 5, 0.3, Color("#2a0a2e")), true), null)
	for q in [[ShotField.warm("staple"), null], [ShotField._flame().mesh(null), "flame"]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = q[1] != null
		mm.use_custom_data = q[1] != null
		mm.mesh = q[0]
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.05), Vector3.ZERO))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if q[1] != null:
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/flame.gdshader")
			mi.material_override = m
		w.add_child(mi)
	var l := Label3D.new()
	l.text = "1"
	l.font = load("res://art/fonts/scissor.ttf")
	l.pixel_size = 0.0005
	w.add_child(l)
	return w


func _speck(mesh: Mesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mat:
		mi.material_override = mat
	mi.scale = Vector3.ONE * 0.08
	add_child(mi)
