class_name Skins
extends RefCounted
## Shared materials. One paper material serves every folded model. A thing that needs a state of
## its own (torn, folded, flashed, veiled) gets its own copy through tune().

static var _paper: ShaderMaterial
static var _grain: Texture2D


static func grain() -> Texture2D:
	if _grain == null:
		_grain = load("res://art/textures/paper_grain.png")
	return _grain


## Sets a shader value for this one mesh. Do not use instance uniforms for this: Godot 4.7's
## Compatibility renderer declares room for 16 such objects in its shaders and lets every
## further one read past the end, which a phone's graphics driver need not survive.
static func tune(mi: MeshInstance3D, key: StringName, value: Vector4) -> void:
	if mi.mesh == null: return
	var base := mi.mesh.surface_get_material(0) as ShaderMaterial
	if base == null: return
	var set_: Dictionary = mi.get_meta(&"tuned", {})
	var own := mi.get_surface_override_material(0) as ShaderMaterial
	if own == null or set_.get(&"of") != base:       # first time, or the mesh was swapped for another kind
		own = base.duplicate() as ShaderMaterial
		for k in set_:
			if k not in [&"of", &"own"]: own.set_shader_parameter(k, set_[k])
		set_[&"of"] = base
		set_[&"own"] = own                           # keeps it alive until the renderer has let go of the mesh
		mi.set_surface_override_material(0, own)
		mi.set_meta(&"tuned", set_)
	if set_.get(key) != value:
		set_[key] = value
		own.set_shader_parameter(key, value)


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
