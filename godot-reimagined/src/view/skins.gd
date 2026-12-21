class_name Skins
extends RefCounted
## Shared materials. One paper material serves every folded model; per-ship state travels in
## instance uniforms, so ships never duplicate materials.

static var _paper: ShaderMaterial
static var _grain: Texture2D


static func grain() -> Texture2D:
	if _grain == null:
		_grain = load("res://art/textures/paper_grain.png")
	return _grain


static func paper() -> ShaderMaterial:
	if _paper == null:
		_paper = ShaderMaterial.new()
		_paper.shader = load("res://shaders/paper.gdshader")
		_paper.set_shader_parameter("grain", grain())
	return _paper


static func land(biome: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/land.gdshader")
	m.set_shader_parameter("grain", grain())
	var c := PackedColorArray()
	for s in biome["levels"]:
		c.append(Color(str(s)))
	m.set_shader_parameter("sheet_color", c)
	m.set_shader_parameter("edge_color", Color(str(biome["edge"])))
	m.set_shader_parameter("print_color", Color(str(biome["print"])))
	m.set_shader_parameter("haze_color", Color(str(biome["haze"])))
	m.set_shader_parameter("haze_amount", float(biome["haze_amount"]))
	m.set_shader_parameter("print_kind", int(biome["print_kind"]))
	m.set_shader_parameter("water_sheets", float(biome.get("water", 0)))
	m.set_shader_parameter("glow_color", Color(str(biome["accent"])))
	m.set_shader_parameter("base_y", Space.LAND_BASE)
	m.set_shader_parameter("sheet_h", Space.SHEET)
	return m


static func sky(biome: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sky.gdshader")
	m.set_shader_parameter("grain", grain())
	var c := PackedColorArray()
	for s in biome["levels"]:
		c.append(Color(str(s)))
	m.set_shader_parameter("sheet_color", c)
	m.set_shader_parameter("star_warm", Color(str(biome.get("star_warm", "#ffe19c"))))
	m.set_shader_parameter("star_cool", Color(str(biome.get("star_cool", "#c9ecff"))))
	m.set_shader_parameter("chart_color", Color(str(biome["print"])))
	m.set_shader_parameter("star_from", float(biome.get("star_from", 3)))
	m.set_shader_parameter("swirl", float(biome.get("swirl", 0.0)))
	m.set_shader_parameter("base_y", Space.SKY_BASE)
	return m
