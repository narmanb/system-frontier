extends Node
## Captures the star map without any menus.
##   godot --path . --resolution 1600x720 --fixed-fps 30 res://tools/map_shot.tscn -- --drive=SYSTEM --mode=title|map|over --sel=0 --cleared=0 --at=60 --out=/tmp/map

var opt := {"drive": "SYSTEM", "mode": "title", "sel": "0", "cleared": "0", "at": "70", "out": "", "q": "2", "free": "0,0,0,0"}
var map: StarMap
var _n := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2: opt[kv[0]] = kv[1]
	Options.data["quality"] = int(opt["q"])
	Options.apply()
	var c := Campaign.create({"pilot": "Ada", "team": "Menders", "drive": opt["drive"], "seed": 5, "ship": Campaign.ship_spec("red_falcon")})
	for i in int(opt["cleared"]): c["dirs"][i]["cleared"] = true
	map = StarMap.new()
	var t := Time.get_ticks_msec()
	map.compute(opt["drive"], c["dirs"], int(opt["q"]))
	var t1 := Time.get_ticks_msec()
	add_child(map)
	map.raise()
	print("cut %d ms, raise %d ms" % [t1 - t, Time.get_ticks_msec() - t1])
	var f: PackedStringArray = str(opt["free"]).split(",")
	map.free = Vector4(float(f[0]), float(f[1]), float(f[2]), float(f[3]))
	if opt["mode"] == "title":
		map.open_title()
	else:
		map.show_campaign(c, Campaign.livery(c))
		map.on_title = false
		map.select(int(opt["sel"]), true)
		map.overview = opt["mode"] == "over"


func _process(_d: float) -> void:
	_n += 1
	RenderingServer.render_loop_enabled = _n >= int(opt["at"]) - 2      # skip drawing the warm-up frames
	if _n == int(opt["at"]):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(opt["out"] + ".png")
		print("draws %d prims %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		get_tree().quit()
