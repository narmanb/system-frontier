extends Node
## Renders the application icon from the game's own paper models.
##   godot --path . res://tools/icon.tscn -- --out=res://art/ui/
## Writes app_icon.png (512), app_icon_192.png, app_icon_back.png and app_icon_front.png (432, Android adaptive).

const LAYERS := ["#1b2c5c", "#23407f", "#2b62a8", "#3a8cc4", "#5cb8cf", "#a5e2d6", "#fff0c4"]

var _vp: SubViewport
var _world: Node3D
var _back: Node3D
var _ship: Node3D


func _ready() -> void:
	var out := "res://art/ui/"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
	_vp = SubViewport.new()
	_vp.size = Vector2i(1024, 1024)
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_8X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_world = Node3D.new()
	_vp.add_child(_world)
	var rig := Stage.light(_world, {"sun_dir": [-0.75, -1.0, -0.62], "sun": "#fff0d8", "sun_energy": 2.0, "haze": "#0b1638", "ambient": "#b4c4e6", "ambient_energy": 1.0})
	(rig["sun"] as DirectionalLight3D).directional_shadow_max_distance = 44.0
	var cam := Camera3D.new()
	cam.fov = 22.0
	_world.add_child(cam)
	_frame(cam, 6.2)
	_back = Node3D.new()
	_world.add_child(_back)
	_paint_back()
	_ship = Node3D.new()
	_world.add_child(_ship)
	_paint_ship()
	await _shot(out + "app_icon.png", 512)
	await _shot(out + "app_icon_192.png", 192)
	_frame(cam, 8.4)                                    # the launcher crops an adaptive icon to its centre
	_ship.visible = false
	await _shot(out + "app_icon_back.png", 432)
	_ship.visible = true
	_back.visible = false
	_vp.transparent_bg = true
	(rig["env"] as Environment).background_mode = Environment.BG_CLEAR_COLOR
	await _shot(out + "app_icon_front.png", 432)
	_drop_shadow(out + "app_icon_front.png")
	get_tree().quit()


func _frame(cam: Camera3D, width: float) -> void:
	cam.position = Vector3(0, 12, 4.4).normalized() * (width / (2.0 * tan(deg_to_rad(11.0))))
	cam.look_at(Vector3.ZERO, Vector3.UP)


func _shot(path: String, side: int) -> void:
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := _vp.get_texture().get_image()
	im.resize(side, side, Image.INTERPOLATE_LANCZOS)
	im.save_png(path)
	print("%s %d" % [path, side])


## The launcher slides the front layer over the back one, so its shadow has to travel with it.
func _drop_shadow(path: String) -> void:
	var im := Image.load_from_file(path)
	im.convert(Image.FORMAT_RGBA8)
	var soft := im.duplicate() as Image
	soft.resize(72, 72, Image.INTERPOLATE_LANCZOS)
	soft.resize(432, 432, Image.INTERPOLATE_CUBIC)
	for y in 432:
		for x in 432:
			var c := im.get_pixel(x, y)
			var sx := x - 13
			var sy := y - 19
			var a := soft.get_pixel(sx, sy).a * 0.5 if sx >= 0 and sy >= 0 else 0.0
			var sum := c.a + a * (1.0 - c.a)
			if sum > 0.0:
				var k := c.a / sum
				im.set_pixel(x, y, Color(lerpf(0.02, c.r, k), lerpf(0.05, c.g, k), lerpf(0.14, c.b, k), sum))
	im.save_png(path)


func _add(parent: Node3D, k: PaperKit) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = k.mesh(Skins.paper())
	parent.add_child(m)
	return m


func _paint_back() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var k := PaperKit.new(11)
	k.jitter = 0.02
	k.stock = PaperKit.NOCREASE
	# sheets with a hole each, darkest on top, so the nebula glows from the bottom of the box
	for i in LAYERS.size():
		var y := -0.30 * i
		var r := 3.55 - 0.52 * i
		var ring := PackedVector3Array()
		var n := 44
		for j in n:
			var a := TAU * j / n
			var wob := 1.0 + 0.10 * sin(a * 3.0 + i * 0.9) + 0.07 * sin(a * 5.0 - i * 1.7) + 0.03 * sin(a * 9.0 + i)
			ring.append(Vector3(cos(a) * r * wob + 0.25 * i * 0.4, y, sin(a) * r * wob - 0.22 * i * 0.4))
		if i + 1 < LAYERS.size():
			for j in n:
				var p := ring[j]
				var q := ring[(j + 1) % n]
				var pf := p.normalized() * 14.0
				var qf := q.normalized() * 14.0
				pf.y = y
				qf.y = y
				k.quad(p, pf, qf, q, Color(LAYERS[i]))
				k.quad(p, q, q - Vector3(0, 0.07, 0), p - Vector3(0, 0.07, 0), Color("#eaf6ff"))
		else:
			k.quad(Vector3(-9, y, -9), Vector3(9, y, -9), Vector3(9, y, 9), Vector3(-9, y, 9), Color(LAYERS[i]))
	_add(_back, k)
	var s := PaperKit.new(12)
	s.stock = PaperKit.LAMP
	for i in 34:
		var a := rng.randf() * TAU
		var d := rng.randf_range(2.6, 5.4)
		var at := Vector3(cos(a) * d, 0.03, sin(a) * d)
		var w := rng.randf_range(0.05, 0.17)
		for j in 4:
			var v := Vector3(cos(j * PI * 0.5), 0, sin(j * PI * 0.5)) * w
			var e := Vector3(-v.z, 0, v.x) * 0.24
			s.tri(at + v, at - e, at + e, Color("#ffe7ae"))
	_add(_back, s)


func _paint_ship() -> void:
	var c: Array = Book.hulls()["red_falcon"]["livery"] if Book.hulls().has("red_falcon") else ["#d8332b", "#fff4dc", "#f2a93b"]
	var m := MeshInstance3D.new()
	m.mesh = ModelBank.hull("red_falcon", Color(str(c[0])), Color(str(c[1])), Color(str(c[2])))
	var box := m.mesh.get_aabb()
	m.scale = Vector3.ONE * (3.7 / maxf(box.size.x, box.size.z))
	m.position = -box.get_center() * m.scale.x
	_ship.add_child(m)
	_ship.position = Vector3(0.05, 1.5, 0.30)
	_ship.rotation = Vector3(0.10, -0.62, -0.20)
	m.set_instance_shader_parameter("motion", Vector4(0.0, 0.45, 0.3, 0))
