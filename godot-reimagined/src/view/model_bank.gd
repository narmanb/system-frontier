class_name ModelBank
extends RefCounted
## Folds each model once and hands out shared meshes.

static var _meshes := {}
static var _kits := {}


static func _fold(key: String, make: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var k: PaperKit = make.call()
		_kits[key] = {"jets": k.jets, "jet_r": k.jet_r, "muzzles": k.muzzles}
		_meshes[key] = k.mesh(Skins.paper())
	return _meshes[key]


## Player hulls take a livery: main, trim, accent.
static func hull(id: String, main: Color, trim: Color, accent: Color) -> ArrayMesh:
	var key := "hull:%s:%s:%s:%s" % [id, main.to_html(false), trim.to_html(false), accent.to_html(false)]
	return _fold(key, func(): return Callable(HullKit, id).call(main, trim, accent))


static func hull_info(id: String, main: Color, trim: Color, accent: Color) -> Dictionary:
	hull(id, main, trim, accent)
	return _kits["hull:%s:%s:%s:%s" % [id, main.to_html(false), trim.to_html(false), accent.to_html(false)]]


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
