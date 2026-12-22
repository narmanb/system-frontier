class_name ShipStand
extends SubViewportContainer
## A little printed turntable with a ship hovering over it. Drag to spin it.

const LIGHTS := {"sun_dir": [-0.55, -1.0, -0.42], "sun": "#fff0d8", "sun_energy": 2.0, "haze": "#22345c", "ambient": "#a9b8d0", "ambient_energy": 1.0}

var vp: SubViewport
var ship: Node3D
var _mesh: MeshInstance3D
var _dial: MeshInstance3D
var _key := ""
var _spin := 0.55
var _pop := 0.0
var _t := 0.0
var _grab := false
var _jets: Array = []
var _fx: PaperFx

var lens := 26.0                       ## field of view: smaller is closer

static var _dial_mesh: ArrayMesh


static func make(size_: Vector2) -> ShipStand:
	var s := ShipStand.new()
	s.custom_minimum_size = size_
	s.stretch = true
	s.mouse_default_cursor_shape = Control.CURSOR_DRAG
	s.vp = SubViewport.new()
	s.vp.own_world_3d = true
	s.vp.msaa_3d = Options.edges()
	s.vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	s.add_child(s.vp)
	return s


static func _dial_kit() -> PaperKit:
	var k := PaperKit.new(5)
	k.jitter = 0.05
	for q in [[14.0, 28, -1.10, "#40557f"], [3.6, 40, -0.30, "#2f7f76"], [3.05, 36, -0.20, "#f4ead2"], [2.90, 36, -0.12, "#43978a"], [1.75, 28, -0.04, "#f4ead2"], [1.64, 28, 0.02, "#38877c"]]:
		var pts := PackedVector3Array()
		for i in int(q[1]):
			var a := TAU * i / float(q[1])
			pts.append(Vector3(cos(a) * float(q[0]), q[2], sin(a) * float(q[0])))
		k.card(pts, 0.08, Color(q[3]), Color("#fbf3e0"))
	k.stock = PaperKit.LAMP
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 70:                                       # stars printed on the table
		var a := rng.randf() * TAU
		var at := Vector3(cos(a), 0, sin(a)) * rng.randf_range(4.0, 11.0) + Vector3(0, -1.08, 0)
		var s := rng.randf_range(0.05, 0.22)
		for j in 4:
			var d := Vector3(cos(j * PI * 0.5), 0, sin(j * PI * 0.5)) * s
			var e := Vector3(-d.z, 0, d.x) * 0.22
			k.tri(at + d, at - e, at + e, Color("#ffe9b8"))
	for i in 36:                                       # degree marks round the rim
		var a := TAU * i / 36.0
		var r0 := 2.30 if i % 3 == 0 else 2.52
		var w := 0.022 if i % 3 else 0.034
		var d := Vector3(cos(a), 0, sin(a))
		var n := Vector3(-d.z, 0, d.x) * w
		k.quad(d * r0 - n + Vector3(0, -0.11, 0), d * 2.74 - n + Vector3(0, -0.11, 0), d * 2.74 + n + Vector3(0, -0.11, 0), d * r0 + n + Vector3(0, -0.11, 0), Color("#e8fff4"))
	return k


func _ready() -> void:
	var world := Node3D.new()
	vp.add_child(world)
	var rig := Stage.light(world, LIGHTS)
	(rig["sun"] as DirectionalLight3D).directional_shadow_max_distance = 26.0
	var cam := Camera3D.new()
	cam.fov = lens
	world.add_child(cam)
	cam.position = Vector3(0, 8.6, 9.4)
	cam.look_at(Vector3(0, 0.25, 0.15), Vector3.UP)
	if _dial_mesh == null:
		_dial_mesh = _dial_kit().mesh(Skins.paper())
	_dial = MeshInstance3D.new()
	_dial.mesh = _dial_mesh
	_dial.position.y = -1.0
	world.add_child(_dial)
	_fx = PaperFx.new()
	world.add_child(_fx)
	_fx.setup(0)
	ship = Node3D.new()
	world.add_child(ship)
	ship.rotation.y = 0.7
	_mesh = MeshInstance3D.new()
	ship.add_child(_mesh)


## Puts a ship spec with three livery colours on the dial.
func show_ship(spec: Dictionary, livery: Array) -> void:
	if not is_node_ready(): await ready
	var key := "%s%s" % [spec["kit"], livery]
	if key == _key: return
	var other := _key.get_slice("[", 0) != key.get_slice("[", 0) and not (_key.contains(ModelBank.DRAWN) and key.contains(ModelBank.DRAWN))
	_key = key
	var bits := str(spec["kit"]).split(":")
	var info := {}
	if bits[0] == "hull":
		var c := [Color(str(livery[0])), Color(str(livery[1])), Color(str(livery[2]))]
		_mesh.mesh = ModelBank.hull(bits[1], c[0], c[1], c[2])
		info = ModelBank.hull_info(bits[1], c[0], c[1], c[2])
	else:
		_mesh.mesh = ModelBank.fleet(bits[1], false)
		info = ModelBank.fleet_info(bits[1], false)
	_jets = info["jets"]
	var box := _mesh.mesh.get_aabb()
	_mesh.scale = Vector3.ONE * (3.5 / maxf(box.size.x, box.size.z))
	_mesh.position = -box.get_center() * _mesh.scale.x
	if other: _pop = 0.0


func _process(dt: float) -> void:
	if ship == null or not is_visible_in_tree(): return
	_t += dt
	_pop = minf(1.0, _pop + dt * 3.2)
	if not _grab: _spin = lerpf(_spin, 0.55, 1.0 - exp(-dt * 1.5))
	ship.rotation.y += _spin * dt
	ship.rotation.z = 0.06 * sin(_t * 0.9)
	ship.position.y = 0.42 + 0.07 * sin(_t * 1.6)
	ship.scale = Vector3.ONE * ThingView._ease(_pop)
	_dial.rotation.y -= dt * 0.08
	Skins.tune(_mesh, "motion", Vector4(0.05 * sin(_t), 0.45, 0.3, 0))
	_fx.tick(dt)
	if fposmod(_t, 0.07) < dt:
		for j in _jets:
			var p: Vector3 = _mesh.global_transform * (j as Vector3)
			var back := ship.global_basis.z.normalized()
			_fx.emit(PaperFx.DASH, p + back * 0.1, back * 2.2, Vector2(0.30, 0.13), 0.22, Color("#ffb060"), 0.8, 1.0, 0.0, 0.0, atan2(-back.x, -back.z))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_grab = e.pressed
	elif e is InputEventMouseMotion and _grab:
		ship.rotation.y += e.relative.x * 0.011
		_spin = clampf(e.velocity.x * 0.009, -9.0, 9.0)


## Five labelled bars that sum up how a ship flies.
class Ratings extends VBoxContainer:
	var bars := {}

	func _init(width := 170.0) -> void:
		add_theme_constant_override("separation", 3)
		for r in [["Speed", "#2f86d8"], ["Handling", "#1f8f92"], ["Armour", "#2f9a55"], ["Firepower", "#d6402f"], ["Endurance", "#e8861c"]]:
			var h := Look.hbox(8)
			var l := Look.label(r[0], 20)
			l.custom_minimum_size.x = 104
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			h.add_child(l)
			var g := Gauge.make(width, 27, Color(r[1]))
			g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g.value = 0.0
			h.add_child(g)
			add_child(h)
			bars[r[0]] = g

	func show_perf(p: Dictionary) -> void:
		var r := Blueprint.rating(p)
		for k in bars:
			(bars[k] as Gauge).value = r[k]
