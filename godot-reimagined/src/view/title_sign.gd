class_name TitleSign
extends Node3D
## The game's name in thick card letters, hung on threads in front of the star system.

const GAP := 0.24
const BORDER := 0.115

var letters: Array = []                 ## [Node3D, home, seed]
var age := 0.0
var leaving := 0.0


static func make() -> TitleSign:
	var t := TitleSign.new()
	t._line("SYSTEM", Vector3(0, 2.02, 0), 2.75, ["#fffaf0", "#e4f2f4", "#a9dbe6", "#5fb4d2"], "#2b4a86", 0)
	t._line("FRONTIER", Vector3(0, -0.86, 0.25), 2.75, ["#ffe07a", "#ffbf38", "#ff8f2e", "#ef5532"], "#8c1f2c", 6)
	return t


func _line(text: String, centre: Vector3, height: float, tones: Array, side: String, from: int) -> void:
	var font: FontFile = load("res://art/fonts/scissor.ttf")
	const FS := 96
	var px := height / FS / 0.72
	var total := -GAP
	var adv := []
	for ch in text:
		var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x * px
		adv.append(w)
		total += w + GAP
	var x := -total * 0.5
	for i in text.length():
		var hold := Node3D.new()
		for back in [true, false]:
			var mesh := TextMesh.new()
			mesh.font = font
			mesh.font_size = FS
			mesh.pixel_size = px
			mesh.depth = 0.44 if back else 0.26
			mesh.curve_step = 1.0
			mesh.text = text[i]
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/letter.gdshader")
			m.set_shader_parameter("grain", Skins.grain())
			for q in 4: m.set_shader_parameter("tone_" + "abcd"[q], Color("#fff8ea") if back else Color(str(tones[q])))
			m.set_shader_parameter("side_color", Color(side) if back else Color(str(tones[3])).darkened(0.25))
			m.set_shader_parameter("tall", height * 0.5)
			m.set_shader_parameter("seed", float(from + i))
			m.set_shader_parameter("plain", 1.0 if back else 0.0)
			var mi := MeshInstance3D.new()
			mi.mesh = _outlined(mesh) if back else mesh
			mi.material_override = m
			mi.position.z = -0.16 if back else 0.17
			hold.add_child(mi)
		add_child(hold)
		var home := centre + Vector3(x + float(adv[i]) * 0.5, 0.10 * sin(i * 2.3 + from), 0.0)
		hold.position = home
		letters.append([hold, home, float(from + i)])
		x += float(adv[i]) + GAP


## The same letter stamped around a small circle: a die-cut border without an outline font.
func _outlined(mesh: TextMesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	for k in 10:
		var a := TAU * k / 10.0
		st.append_from(mesh, 0, Transform3D(Basis.IDENTITY, Vector3(cos(a) * BORDER, sin(a) * BORDER, 0.0)))
	return st.commit()


func refresh(dt: float, now: float) -> void:
	age += dt
	leaving = move_toward(leaving, 1.0 if leaving > 0.0 else 0.0, dt * 1.6)
	for l in letters:
		var n: Node3D = l[0]
		var s: float = l[2]
		var t := clampf((age - 0.15 - s * 0.055) * 1.7, 0.0, 1.0)
		var u := t - 1.0
		var e := 1.0 + 2.2 * u * u * u + 1.2 * u * u           # overshoot, then rest
		var away := smoothstep(0.0, 1.0, clampf(leaving * 1.9 - s * 0.06, 0.0, 1.0))
		n.position = (l[1] as Vector3) + Vector3(0, (1.0 - e) * 9.0 + away * 13.0, 0.10 * sin(now * 0.8 + s * 1.7))
		n.rotation = Vector3(0.20 + 0.05 * sin(now * 0.9 + s), 0.13 * sin(now * 0.6 + s * 0.9) + (1.0 - e) * 1.2, 0.035 * sin(now * 0.7 + s * 2.1))
		n.visible = t > 0.0 and away < 0.99
