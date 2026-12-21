class_name Scenery
extends RefCounted
## Scatters pop-up props over a landscape. One MultiMesh per prop kind per terrain chunk,
## parented to the chunk so it wraps and culls with the land under it.

static var _meshes := {}


static func prop_mesh(kit: String) -> ArrayMesh:
	if not _meshes.has(kit):
		var k: PaperKit = Callable(PropKit, kit).call()
		_meshes[kit] = k.mesh(null)
	return _meshes[kit]


static func material(biome: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/prop.gdshader")
	m.set_shader_parameter("grain", Skins.grain())
	m.set_shader_parameter("haze_color", Color(str(biome["haze"])))
	m.set_shader_parameter("haze_amount", float(biome["haze_amount"]) * 0.35)
	return m


## Pure placement (thread safe): [{kit, chunk, xforms, tints}]
static func scatter(f: LandField, biome: Dictionary, seed_value: int, cut_chunks: Array, density := 1.0, keep_clear: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 13
	var grove := FastNoiseLite.new()
	grove.seed = seed_value + 101
	grove.frequency = 0.0042
	var out := {}
	var used := {}
	for def in biome.get("props", []):
		var n := int(float(def["n"]) * density * f.size.x * f.size.y / (3600.0 * 2520.0))
		var lv: Array = def["lv"]
		var sc: Array = def["s"]
		var tints: Array = def.get("tint", ["#ffffff"])
		var cluster := float(def.get("cluster", 0.0))
		var sink := float(def.get("sink", 0.0))
		var tries := n * 7
		while n > 0 and tries > 0:
			tries -= 1
			var p := Vector2(rng.randf() * f.size.x, rng.randf() * f.size.y)
			var v := f.sample(p)
			var k := int(v)
			if k < int(lv[0]) or k > int(lv[1]):
				continue
			var fr := v - k
			if fr < 0.16 or fr > 0.86:
				continue
			if cluster > 0.0 and grove.get_noise_2d(p.x, p.y) < cluster - 0.55 + rng.randf() * 0.35:
				continue
			var big := bool(def.get("big", false))
			var cell := Vector2i(p / (150.0 if big else 34.0))
			var key := [cell, big]
			if used.has(key):
				continue
			var blocked := false
			for c in keep_clear:
				if p.distance_to(c["pos"]) < float(c["r"]) * 0.75:
					blocked = true
			if blocked:
				continue
			used[key] = true
			var s := rng.randf_range(sc[0], sc[1])
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
			var pos := Space.v3(p, Space.sheet_y(k) - sink)
			var ci := _chunk_of(pos, cut_chunks)
			var g := [def["kit"], ci]
			if not out.has(g):
				out[g] = {"kit": def["kit"], "chunk": ci, "xforms": [], "tints": []}
			var c: Vector2 = cut_chunks[ci]["centre"]
			out[g]["xforms"].append(Transform3D(basis, pos - Vector3(c.x, 0, c.y)))
			out[g]["tints"].append(Color(str(tints[rng.randi() % tints.size()])))
			n -= 1
	return out.values()


static func _chunk_of(pos: Vector3, cut_chunks: Array) -> int:
	var best := 0
	var bd := INF
	for i in cut_chunks.size():
		var c: Vector2 = cut_chunks[i]["centre"]
		var e: Vector2 = cut_chunks[i]["extent"]
		var d := maxf(absf(pos.x - c.x) / e.x, absf(pos.z - c.y) / e.y)
		if d < bd:
			bd = d
			best = i
	return best


static func plant(groups: Array, land: Terrain, mat: ShaderMaterial, shadows := true) -> void:
	for g in groups:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = prop_mesh(g["kit"])
		mm.instance_count = g["xforms"].size()
		for i in g["xforms"].size():
			mm.set_instance_transform(i, g["xforms"][i])
			mm.set_instance_color(i, g["tints"][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		land.chunks[g["chunk"]].add_child(mi)
