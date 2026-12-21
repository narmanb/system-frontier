class_name Book
extends RefCounted
## Read-only game data, loaded once.

static var _cache := {}


static func _json(name: String) -> Variant:
	if not _cache.has(name):
		var text := FileAccess.get_file_as_string("res://data/%s.json" % name)
		var parsed: Variant = JSON.parse_string(text)
		assert(parsed != null, "data/%s.json did not parse" % name)
		_cache[name] = parsed
	return _cache[name]


static func factions() -> Dictionary: return _json("factions")
static func archetypes() -> Dictionary: return _json("archetypes")
static func engineering() -> Dictionary: return _json("engineering")
static func hulls() -> Dictionary: return _json("hulls")
static func campaign() -> Dictionary: return _json("campaign")


static func faction_color(team: String) -> Color:
	var f: Dictionary = factions()
	return Color(str(f[team]["color"])) if f.has(team) else Color("#dfe6ee")


static func hull(id: String) -> Dictionary:
	var h: Dictionary = hulls()["hulls"]
	return h.get(id, h["red_falcon"])


static func mission(kind: String) -> Dictionary:
	return campaign()["missions"].get(kind, campaign()["missions"]["normal"])


static func stat_ids() -> Array:
	return engineering()["stats"].map(func(s): return s[0])
