class_name Vault
extends RefCounted
## Everything the game keeps on this device: three campaign slots, workshop ships and
## Recycle Bin records. Files are written to a temporary name first, the previous version is
## kept as a backup, and anything unreadable falls back to that backup.

const SLOTS := 3
const HANGAR := 8

static var folder := "user://"           ## tests point this somewhere else
static var note := ""                    ## what happened to a damaged file, for the player


static func _path(name_: String) -> String:
	return folder.path_join(name_ + ".json")


static func write(name_: String, data: Dictionary) -> bool:
	var path := _path(name_)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if f.get_error() != OK and f.get_error() != ERR_FILE_EOF:
		return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


static func _parse(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var j := JSON.new()                                # quiet on bad input, unlike parse_string
	if j.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	return j.data


## Reads a file and runs `check` over it; falls back to the backup when that returns {}.
static func read(name_: String, check: Callable) -> Dictionary:
	note = ""
	var path := _path(name_)
	var good: Dictionary = check.call(_parse(path))
	if not good.is_empty():
		return good
	var had := FileAccess.file_exists(path)
	good = check.call(_parse(path + ".bak"))
	if not good.is_empty():
		note = "The save was damaged. An earlier copy was restored."
		if had: DirAccess.copy_absolute(path, path + ".damaged")
		return good
	if had:
		note = "This save cannot be read."
	return {}


# ------------------------------------------------------------------ campaigns

static func save_slot(slot: int, c: Dictionary) -> bool:
	return write("save_%d" % slot, c)


static func load_slot(slot: int) -> Dictionary:
	return read("save_%d" % slot, Campaign.validate)


static func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(_path("save_%d" % slot)) or FileAccess.file_exists(_path("save_%d" % slot) + ".bak")


static func erase_slot(slot: int) -> void:
	for tail in ["", ".bak", ".damaged", ".tmp"]:
		var p: String = _path("save_%d" % slot) + tail
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)


# ------------------------------------------------------------------ workshop ships

static func hangar() -> Array:
	var d := read("hangar", func(raw):
		if not raw is Dictionary or not raw.get("ships") is Array: return {}
		var out := []
		for s in raw["ships"]:
			if s is Dictionary and s.has("base") and out.size() < HANGAR: out.append(Campaign.clean_ship(s))
		return {"ships": out})
	return d.get("ships", [])


static func save_hangar(ships: Array) -> bool:
	return write("hangar", {"v": 1, "ships": ships})


# ------------------------------------------------------------------ records

const NO_RECORDS := {"v": 1, "runs": 0, "kills": 0, "top": []}

static func records() -> Dictionary:
	var d := read("records", func(raw):
		if not raw is Dictionary or not raw.get("top") is Array: return {}
		var out := {"v": 1, "runs": maxi(0, int(Campaign._num(raw.get("runs"), 0))), "kills": maxi(0, int(Campaign._num(raw.get("kills"), 0))), "top": []}
		for r in raw["top"]:
			if r is Dictionary:
				out["top"].append({"score": maxi(0, int(Campaign._num(r.get("score"), 0))), "wave": maxi(0, int(Campaign._num(r.get("wave"), 0))), "ship": str(r.get("ship", "?")).left(18), "difficulty": str(r.get("difficulty", "standard"))})
		return out)
	return d if not d.is_empty() else NO_RECORDS.duplicate(true)


## Adds a run and returns its place in the table (1 = best), or 0 when it missed the top five.
static func add_record(score: int, wave: int, kills: int, ship: String, diff: String) -> int:
	var d := records()
	d["runs"] = int(d["runs"]) + 1
	d["kills"] = int(d["kills"]) + kills
	var e := {"score": score, "wave": wave, "ship": ship, "difficulty": diff}
	var top: Array = d["top"]
	var at := 0
	while at < top.size() and int(top[at]["score"]) >= score: at += 1
	top.insert(at, e)
	d["top"] = top.slice(0, 5)
	write("records", d)
	return at + 1 if at < 5 and score > 0 else 0
