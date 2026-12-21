extends Node3D
## Art-direction bench: real stage, player scale and gameplay framing, no simulation.
##   godot --path . res://tools/art_scene.tscn -- --biome=cobalt_deep --seed=5 --out=/tmp/x.png [--zoom=1] [--at=1500,1200]

var opt := {"biome": "cobalt_deep", "seed": "5", "out": "", "zoom": "1", "ship": "red_falcon", "at": "1500,1200", "reveal": "1", "frames": "4", "chart": "", "q": "2"}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	var stage := SectorStage.new()
	add_child(stage)
	var t0 := Time.get_ticks_msec()
	stage.compute(opt["biome"], int(opt["seed"]), Vector2(3600, 2520), [], int(opt["q"]))
	var t1 := Time.get_ticks_msec()
	stage.raise()
	print("compute %d ms, raise %d ms" % [t1 - t0, Time.get_ticks_msec() - t1])
	var at: PackedStringArray = str(opt["at"]).split(",")
	var focus := Space.v3(Vector2(float(at[0]), float(at[1])))
	stage.follow(focus, 0.0)
	stage.reveal(float(opt["reveal"]), focus)
	var cam := Camera3D.new()
	add_child(cam)
	Stage.frame(cam, focus, float(opt["zoom"]))
	if opt["chart"] != "":
		stage.chart().get_image().save_png(opt["chart"])
	if opt["ship"] == "":
		return
	var cast := [ModelBank.hull("red_falcon", Color("#dc3b2c"), HullKit.CREAM, HullKit.BRASS), ModelBank.fleet("tatterjack"), ModelBank.fleet("pulpkin"), ModelBank.fleet("comet_post"), ModelBank.fleet("silverfish", true), ModelBank.thing("file_ledger"), ModelBank.thing("file_letter"), ModelBank.thing("credit_star")]
	var spots := [Vector3.ZERO, Vector3(-6, 0, -3.2), Vector3(6.5, 0, 2.6), Vector3(4.0, 0, -4.0), Vector3(-7.4, 0, 3.4), Vector3(-2.6, 0, 1.8), Vector3(2.4, 0, 4.0), Vector3(2.4, 0, 0.4)]
	for i in cast.size():
		var s := MeshInstance3D.new()
		s.mesh = cast[i]
		add_child(s)
		s.position = focus + spots[i]
		s.rotation = Vector3(0, [-0.5, 0.9, -2.2, 1.9, -1.2, 0.4, -0.3, 0.2][i], 0)
		s.set_instance_shader_parameter("motion", Vector4(0, 0, i * 0.37, 0))
		if i == 4:
			s.set_instance_shader_parameter("rig", Vector4(0.13, 7.0, 0, 0))


var _n := 0
func _process(_d: float) -> void:
	_n += 1
	if _n == int(opt["frames"]) and opt["out"] != "":
		get_viewport().get_texture().get_image().save_png(opt["out"])
		get_tree().quit()
