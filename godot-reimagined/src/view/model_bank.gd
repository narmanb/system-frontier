class_name ModelBank
extends RefCounted
## Folds each model once and hands out shared meshes.

static var _meshes := {}
static var _kits := {}
static var _drawn: Array[String] = []

const DRAWN := "drawn_"                 ## a hull id that starts like this carries a Sketch


static func _fold(key: String, make: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var k: PaperKit = make.call()
		_kits[key] = {"jets": k.jets, "jet_r": k.jet_r, "muzzles": k.muzzles}
		_meshes[key] = k.mesh(Skins.paper())
	return _meshes[key]


## Player hulls take a livery: main, trim, accent.
static func _hull_key(id: String, main: Color, trim: Color, accent: Color) -> String:
	if id.begins_with(DRAWN): return "hull:" + id          # a drawing brings its own colours
	return "hull:%s:%s:%s:%s" % [id, main.to_html(false), trim.to_html(false), accent.to_html(false)]


static func hull(id: String, main: Color, trim: Color, accent: Color) -> ArrayMesh:
	var key := _hull_key(id, main, trim, accent)
	if id.begins_with(DRAWN):
		if not _meshes.has(key):
			_drawn.append(key)
			if _drawn.size() > 12:                          # the drawing board asks for a new one with every stroke
				var old: String = _drawn.pop_front()
				_meshes.erase(old)
				_kits.erase(old)
		return _fold(key, SketchKit.fold.bind(id.trim_prefix(DRAWN)))
	return _fold(key, func(): return Callable(HullKit, id).call(main, trim, accent))


static func hull_info(id: String, main: Color, trim: Color, accent: Color) -> Dictionary:
	hull(id, main, trim, accent)
	return _kits[_hull_key(id, main, trim, accent)]


static func fleet(id: String, heavy := false) -> ArrayMesh:
	return _fold("fleet:%s:%s" % [id, heavy], func():
		if id in ["burnglass", "clip_drone", "sentry_base", "sentry_gun", "crane_body", "crane_wing", "tinker"]:
			return Callable(FleetKit, id).call()
		return Callable(FleetKit, id).call(heavy))


static func fleet_info(id: String, heavy := false) -> Dictionary:
	fleet(id, heavy)
	return _kits["fleet:%s:%s" % [id, heavy]]


const SCENERY := ["die", "pawn", "nib", "book_stack", "gear_stack", "card_house"]
const TINTED := ["station_hub", "station_yard", "station_depot", "beacon", "hoop", "race_ring", "hung_star"]

static func thing(id: String, tint := Color(0, 0, 0, 0)) -> ArrayMesh:
	if id in TINTED and tint.a > 0.0:
		return _fold("thing:%s:%s" % [id, tint.to_html(false)], func(): return Callable(ThingKit, id).call(tint))
	if id == "wreck" or id == "rock":
		return _fold("thing:" + id, func(): return Callable(ThingKit, id).call(2))
	if id in SCENERY:
		return _fold("prop:" + id, func(): return Callable(PropKit, id).call())
	return _fold("thing:" + id, func(): return Callable(ThingKit, id).call())


## Everything a sector may need, as [name, Callable] jobs the loading screen works through.
## Nothing gets folded in the middle of a fight.
static func shopping_list(cfg: Dictionary, livery: Array, biome_id: String) -> Array:
	var out := []
	var kind := str(cfg.get("kind", "normal"))
	var kit := str(cfg.get("kit", "")).split(":")
	if kit[0] == "hull":
		out.append([("drawing" if kit[1].begins_with(DRAWN) else kit[1]) + ".ship", hull.bind(kit[1], Color(str(livery[0])), Color(str(livery[1])), Color(str(livery[2])))])
	for team in Book.factions():
		var k := str(Book.factions()[team]["kit"])
		if team == "Registry":
			out.append([k + ".ship", fleet.bind(k, true)])
			continue
		for heavy in [false, true]:
			out.append([k + (".big" if heavy else ".ship"), fleet.bind(k, heavy)])
	for k in ["burnglass", "clip_drone", "sentry_base", "sentry_gun", "tinker"]:
		out.append([k + ".fold", fleet.bind(k)])
	for f in ThingKit.FILES:
		out.append([str(f) + ".fold", thing.bind(f)])
	out.append(["hoop.fold", thing.bind("hoop", Color("#ffe19c"))])
	for p in ["star", "fuel", "tape", "darts", "alloy", "circuits", "data"] + (["disk"] if cfg.get("disk", false) else []):
		var c := SimThings.Pickup.new()
		c.kind = p
		out.append([p + ".fold", _try.bind(func(v: ThingView): v.make_pickup(c))])
	var space := bool(cfg.get("is_space", true))
	var tints: Array = SectorStage.biomes()[biome_id].get("cosmos", {}).get("rock", ["#b7ab9c", "#a79aa6", "#d0c3a8"])
	var hazards := ["cloud", "bumper"] if not space else ["cloud", "bumper", "rock"]
	if not space: hazards.append("mine")
	for h in hazards:
		for i in (12 if h == "rock" else 1):
			var z := SimThings.Hazard.new()
			z.kind = h
			z.id = i
			var tint := Color(str(tints[i % tints.size()])).lightened(0.12)
			out.append([h + ".fold", _try.bind(func(v: ThingView): v.make_hazard(z, tint))])
	var marks: Array = {"rescue": ["pod"], "repair": ["relay"], "courier": ["terminal"], "scan": ["satellite", "wreck", "fossil", "decoy"], "defrag": ["block", "block", "block", "block", "block"], "race": ["ring"], "blackhole": ["hole"]}.get(kind, [])
	if kind not in ["boss", "endless"]:
		marks = marks + ["cache", "lost", "vendor", "quarantine"]
	for i in marks.size():
		var m := SimThings.Marker.new()
		m.kind = marks[i]
		m.index = i
		if kind == "scan" and i < 4:
			m.kind = "signal"
			m.label = marks[i]
		out.append([str(marks[i]) + ".fold", _try.bind(func(v: ThingView): v.make_marker(m))])
	var bosses: Array = {"boss": ["blot", "splotch"], "endless": ["shredder"]}.get(kind, [])
	if kind == "blackhole":
		bosses = ["crane"]
		for i in Crane.BROOD.size(): bosses.append("chick")
	for i in bosses.size():
		var b: String = bosses[i]
		var c := Craft.new()
		c.kit = "boss:" + b
		c.color = Color(str(Crane.BROOD[i - 1])) if b == "chick" else Color.WHITE
		out.append([b + ".fold", func():
			var v := CraftView.new()
			v.setup(c, livery)
			v.free()])
	for s in ["staple", "punch", "press", "stitch", "scrap", "needle", "kite", "lantern", "feather", "stamp"]:
		out.append([s + ".shot", ShotField.warm.bind(s)])
	return out


static func _try(make: Callable) -> void:
	var v := ThingView.new()
	make.call(v)
	v.free()
