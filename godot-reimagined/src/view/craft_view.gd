class_name CraftView
extends Node3D
## Draws one ship: hull, banking, damage, fold, shield bubble, and the moving parts of bosses.

const SHIELD_TINT := Color("#8fe6ff")

var craft: Craft
var body: Node3D                    ## banks and pitches
var meshes: Array[MeshInstance3D] = []
var jets: Array = []                ## [Vector3 local, radius]
var muzzles: Array = []
var size := 1.0
var seed_ := 0.0
var fold := 0.0                     ## 0 open, 1 folded for a dash
var birth := 0.0                    ## 0..1 unfold on arrival
var flash := 0.0
var bubble: MeshInstance3D
var bubble_t := 0.0
var _roll := 0.0
var _pitch := 0.0
var _parts := {}
var _state := Vector4.ZERO
var _motion := Vector4.ZERO

static var _bubble_mesh: ArrayMesh
static var _ink: ShaderMaterial


func setup(c: Craft, livery: Array = []) -> void:
	craft = c
	seed_ = fposmod(c.id * 0.377, 1.0)
	body = Node3D.new()
	add_child(body)
	var bits := c.kit.split(":")
	size = c.scale
	match bits[0]:
		"hull":
			var m := Color(str(livery[0])); var t := Color(str(livery[1])); var a := Color(str(livery[2]))
			_add(ModelBank.hull(bits[1], m, t, a))
			_info(ModelBank.hull_info(bits[1], m, t, a))
		"fleet":
			_add(ModelBank.fleet(bits[1], c.heavy))
			_info(ModelBank.fleet_info(bits[1], c.heavy))
			if bits[1] == "silverfish":
				meshes[0].set_instance_shader_parameter("rig", Vector4(0.13, 7.0, 0, 0))
		"boss":
			_boss(bits[1])
	scale = Vector3.ONE * size


func _add(mesh: Mesh, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	(parent if parent else body).add_child(mi)
	meshes.append(mi)
	return mi


func _info(d: Dictionary) -> void:
	for i in d["jets"].size():
		jets.append([d["jets"][i], d["jet_r"][i]])
	muzzles = d["muzzles"]


# ------------------------------------------------------------------ bosses

static func ink_material() -> ShaderMaterial:
	if _ink == null:
		_ink = ShaderMaterial.new()
		_ink.shader = load("res://shaders/ink.gdshader")
		_ink.set_shader_parameter("grain", Skins.grain())
	return _ink


static var _boss_mesh := {}

static func boss_mesh(key: String, make: Callable, ink := false) -> ArrayMesh:
	if not _boss_mesh.has(key):
		_boss_mesh[key] = (make.call() as PaperKit).mesh(ink_material() if ink else Skins.paper())
	return _boss_mesh[key]


func _boss(id: String) -> void:
	match id:
		"blot", "splotch":
			var sheets: Array = BossKit.BLOT_SHEETS if id == "blot" else BossKit.SPLOTCH_SHEETS
			var layers := []
			for s in sheets:
				var mi := _add(boss_mesh("splat%d" % s[0], func(): return BossKit.splat(s[0], s[1], s[2], s[3], Color(str(s[4]))), true))
				mi.position.y = s[5]
				layers.append(mi)
			_parts["sheets"] = layers
			var face := Node3D.new()
			body.add_child(face)
			_parts["face"] = face
			var eyes := []
			if id == "blot":
				face.position = Vector3(0, 1.0, -0.15)
				for e in [[-0.46, -0.12, 0.36], [0.44, -0.06, 0.29], [0.02, -0.56, 0.17]]:
					eyes.append(_eye(face, Vector3(e[0], 0, e[1]), e[2], Color("#8c1440")))
				var maw := _add(boss_mesh("maw", func(): return BossKit.maw(), true), face)
				maw.position = Vector3(0, 0, 0.38)
				_parts["maw"] = maw
			else:
				face.position = Vector3(0, 0.44, 0)
				eyes.append(_eye(face, Vector3.ZERO, 0.21, Color("#5a1a80")))
			_parts["eyes"] = eyes
		"crane":
			_add(ModelBank.fleet("crane_body"))
			muzzles = ModelBank.fleet_info("crane_body")["muzzles"]
			for s in [1, -1]:
				var hinge := Node3D.new()
				hinge.position = Vector3(0.24 * s, 0.40, 0.05)
				body.add_child(hinge)
				var w := _add(ModelBank.fleet("crane_wing"), hinge)
				w.scale.x = s
				_parts["wing%d" % s] = hinge
		"chick":
			var tint := craft.color
			_add(boss_mesh("chick" + tint.to_html(false), func(): return BossKit.chick(tint)))
		"shredder":
			_add(boss_mesh("shredder", BossKit.shredder_body))
			for j in 2:
				var r := _add(boss_mesh("roller", BossKit.shredder_roller))
				r.position = Vector3(0.0 if j == 0 else 0.10, 0.16 - j * 0.26, -0.62 - j * 0.12)
				_parts["roll%d" % j] = r
			muzzles = [Vector3(0, 0.1, -1.0)]


func _eye(face: Node3D, at: Vector3, r: float, lid: Color) -> Array:
	var white := _add(boss_mesh("eye%.2f" % r, func(): return BossKit.eye(r, lid), true), face)
	white.position = at
	var p := _add(boss_mesh("pupil%.2f" % r, func(): return BossKit.pupil(r * 0.46), true), face)
	p.position = at + Vector3(0, 0.03, 0)
	return [white, p, at, r]


# ------------------------------------------------------------------ frame

func hit() -> void:
	flash = 1.0


func shield_hit(broke := false) -> void:
	if bubble == null:
		if _bubble_mesh == null:
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/bubble.gdshader")
			_bubble_mesh = _dome().mesh(mat)
		bubble = MeshInstance3D.new()
		bubble.mesh = _bubble_mesh
		bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bubble)
	bubble_t = 0.6 if broke else 1.0


static func _dome() -> PaperKit:
	var k := PaperKit.new(77)
	k.stock = PaperKit.CELLO
	k.ball(Vector3.ZERO, 1.0, SHIELD_TINT, 0.0, 1)
	return k


## `alpha` is the fraction of a tick to look back; `at` is the view position.
func refresh(at: Vector3, heading: float, dt: float, now: float, look: Vector2 = Vector2.ZERO) -> void:
	var c := craft
	birth = minf(1.0, birth + dt * 2.6)
	var open := 1.0 - pow(1.0 - birth, 3.0)
	position = at
	rotation.y = Space.yaw(heading)
	var bank := clampf(c.bank, -1.0, 1.0)
	_roll = lerpf(_roll, -bank * 0.62, 1.0 - exp(-dt * 9.0))
	_pitch = lerpf(_pitch, -0.10 * c.thrust + 0.05, 1.0 - exp(-dt * 6.0))
	var stunned := c.stun > 0.0
	body.rotation = Vector3(_pitch, sin(now * 22.0) * 0.14 if stunned else 0.0, _roll + (sin(now * 27.0) * 0.30 if stunned else 0.0))
	body.position.y = 0.05 * sin(now * 1.9 + seed_ * TAU)
	flash = maxf(0.0, flash - dt * 6.5)
	fold = move_toward(fold, 1.0 if c.fold_t > 0.0 else 0.0, dt * (14.0 if c.fold_t > 0.0 else 5.0))
	var torn := clampf(1.0 - c.health() - 0.18, 0.0, 1.0) * 0.62 if c.boss == "" else 0.0
	_state = Vector4(maxf(fold, (1.0 - open) * 0.9), torn, 1.0 - open, flash)
	_motion = Vector4(-_roll * 0.9, 0.35 + c.thrust * 0.9, seed_, c.veil)
	match c.boss:
		"blot", "splotch": _ink_frame(dt, now, look)
		"crane": _crane_frame(dt, now)
		"chick":
			_motion.y = 5.0
			_state.x = 0.35 + 0.35 * sin(now * 17.0 + seed_ * 9.0)
		"shredder":
			var sp := 14.0 if c.phase == "suck" else 5.0
			for j in 2:
				(_parts["roll%d" % j] as Node3D).rotate_x(dt * sp * (1 if j == 0 else -1))
	for m in meshes:
		m.set_instance_shader_parameter("state", _state)
		m.set_instance_shader_parameter("motion", _motion)
	if bubble:
		bubble_t = maxf(0.0, bubble_t - dt * 2.6)
		bubble.visible = bubble_t > 0.02
		var r := (c.r * 1.75 + 10.0) / Space.PX / size
		bubble.scale = Vector3.ONE * r * (1.0 + 0.10 * (1.0 - bubble_t))
		bubble.rotation = Vector3(now * 0.7, now * 0.9, 0)
		bubble.set_instance_shader_parameter("look", Vector4(smoothstep(0.0, 0.55, bubble_t), maxf(0.0, bubble_t * 2.0 - 1.0), 0, 0))
		if craft.boss != "":
			bubble.set_instance_shader_parameter("tint", Vector4(0.86, 0.5, 1.0, 1.0))


func _ink_frame(dt: float, now: float, look: Vector2) -> void:
	var c := craft
	body.rotation = Vector3.ZERO
	rotation.y = 0.0
	var mad := 0.0 if c.boss == "splotch" else c.stage * 0.5
	_motion.x = mad
	_state.y = 0.0
	if c.boss == "blot" and c.stage == 2:
		_state.y = 0.24 + 0.05 * sin(now * 6.0)
	var i := 0
	for s: Node3D in _parts["sheets"]:
		s.rotation.y += dt * (0.10 + 0.07 * i) * (1.0 if i % 2 == 0 else -1.0) * (1.0 + mad * 2.0)
		var beat := 1.0 + 0.045 * sin(now * (2.4 + mad * 3.0) - i * 0.7)
		s.scale = Vector3(beat, 1.0, beat)
		i += 1
	var dir := Vector3(look.x, 0, look.y)
	for e: Array in _parts["eyes"]:
		var pupil: Node3D = e[1]
		var want: Vector3 = e[2] + dir * float(e[3]) * 0.42 + Vector3(0, 0.03, float(e[3]) * 0.10)
		pupil.position = pupil.position.lerp(want, 1.0 - exp(-dt * 8.0))
		var blink := 0.12 if fposmod(now + seed_ * 5.0, 4.3) < 0.11 else 1.0
		(e[0] as Node3D).scale.z = blink
		pupil.scale.z = blink
	if _parts.has("maw"):
		(_parts["maw"] as Node3D).scale = Vector3(1.0 + mad * 0.3, 1, 1.0 + 0.35 * maxf(0.0, sin(now * 3.0)) + mad * 0.5)


func _crane_frame(dt: float, now: float) -> void:
	var c := craft
	var beat: float
	match c.phase:
		"poise": beat = 0.95
		"dive": beat = -0.55
		_: beat = sin(now * 5.2) * 0.55 + 0.12
	for s in [1, -1]:
		var h: Node3D = _parts["wing%d" % s]
		h.rotation.z = lerpf(h.rotation.z, beat * s, 1.0 - exp(-dt * 12.0))
		h.rotation.y = lerpf(h.rotation.y, (-0.75 if c.phase == "dive" else 0.0) * s, 1.0 - exp(-dt * 8.0))
	if c.phase != "dive" and c.phase != "poise":
		body.position.y += -0.12 * sin(now * 5.2)


## World position of jet or muzzle `p` after banking.
func world(p: Vector3) -> Vector3:
	return body.global_transform * p
