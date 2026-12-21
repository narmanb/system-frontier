extends Node3D
## Contact sheet for models: --kits=HullKit:red_falcon,HullKit:nova_sting --cols=3 --cell=3.4 --out=x.png [--spin=0.6]

var opt := {"kits": "HullKit:red_falcon", "cols": "3", "cell": "3.4", "out": "", "spin": "0.5", "bg": "#16264a", "heavy": "0", "frames": "4", "shadow": "1", "bias": ""}

const LIBS := {"HullKit": "res://src/view/hull_kit.gd", "FleetKit": "res://src/view/fleet_kit.gd", "PropKit": "res://src/view/prop_kit.gd", "ThingKit": "res://src/view/thing_kit.gd", "GearKit": "res://src/view/gear_kit.gd", "BossKit": "res://src/view/boss_kit.gd"}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2: opt[kv[0]] = kv[1]
	var list: PackedStringArray = str(opt["kits"]).split(",")
	var cols := int(opt["cols"])
	var cell := float(opt["cell"])
	var rows := ceili(list.size() / float(cols))
	var env := {"sun_dir": [-0.55, -1.0, -0.42], "sun": "#fff0d8", "sun_energy": 2.3, "haze": opt["bg"], "ambient": "#7f9ad8", "ambient_energy": 1.1}
	var lit := Stage.light(self, env)
	(lit["sun"] as DirectionalLight3D).shadow_enabled = opt["shadow"] == "1"
	if opt["bias"] != "": (lit["sun"] as DirectionalLight3D).shadow_bias = float(opt["bias"])
	for i in list.size():
		var bits := list[i].split(":")
		var lib: GDScript = load(LIBS[bits[0]])
		var kit: PaperKit = lib.call(bits[1], bits[2] == "1") if bits.size() > 2 else lib.call(bits[1])
		var mi := MeshInstance3D.new()
		mi.mesh = kit.mesh(Skins.paper())
		add_child(mi)
		mi.position = Vector3((i % cols - (cols - 1) * 0.5) * cell, 0, (i / cols - (rows - 1) * 0.5) * cell * 0.92)
		mi.rotation.y = float(opt["spin"])
		mi.set_instance_shader_parameter("motion", Vector4(0, 0, i * 0.31, 0))
	var cam := Camera3D.new()
	add_child(cam)
	Stage.frame(cam, Vector3.ZERO, maxf(rows * cell * 0.92, cols * cell * 9.0 / 16.0) / Stage.VIEW_H)


var _n := 0
func _process(_d: float) -> void:
	_n += 1
	if _n == int(opt["frames"]) and opt["out"] != "":
		get_viewport().get_texture().get_image().save_png(opt["out"])
		get_tree().quit()
