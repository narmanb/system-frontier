class_name Recorder
extends RefCounted
## Remembers how far a start got, so that the next one can go more carefully and say why.
## Every step is written down before it is tried. If the program finds an unfinished step from
## last time, it moves one level into Safe Mode. On Android 11 and later it also asks the system
## why the program last ended, which names the library and the function that failed.

const PATH := "user://start.json"
const LAST := 3
const LEVELS := ["Normal", "Safe Mode 1: low detail, plain edges", "Safe Mode 2: and no shadows", "Safe Mode 3: and plain colours"]
## ApplicationExitInfo reasons worth telling: signal, low memory, Java crash, native crash, not responding.
const REASONS := {2: "ended by a signal", 3: "Android ran out of memory", 4: "crash in Android code", 5: "crash in native code", 6: "stopped responding"}

static var safe := 0                    ## Safe Mode level in use
static var fell_at := ""                ## step the last start never got past
static var death := {}                  ## what Android says about the last end: reason, detail, trace, stamp
static var path := PATH                 ## tests write elsewhere
static var _step := ""
static var _away := false
static var _seen := 0                   ## time stamp of the newest record already shown
static var _on := false
static var _fall := ""                  ## tests/phone.sh leaves a file here that names a step to fall at
const ASK := "asking Android"
const FALL := "user://fall.txt"


## Reads what the last run left behind. Called once, before anything is drawn in 3D.
static func begin(version: String) -> void:
	fell_at = ""
	safe = 0
	_step = ""
	_seen = 0
	_on = true
	var old: Variant = null
	if FileAccess.file_exists(path):
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string(path)) == OK: old = j.data
	if old is Dictionary:
		_seen = int(old.get("seen", 0))
		if str(old.get("version", "")) == version: safe = clampi(int(old.get("safe", 0)), 0, LAST)
		if str(old.get("step", "")) != "" and not bool(old.get("away", false)):
			fell_at = str(old["step"])
			if str(old.get("version", "")) == version: safe = mini(LAST, safe + 1)
	if OS.is_debug_build() and FileAccess.file_exists(FALL):
		_fall = FileAccess.get_file_as_string(FALL).strip_edges()
		DirAccess.remove_absolute(FALL)
	death = {}
	if OS.has_feature("android") and fell_at != ASK:
		_step = ASK                                  # if even asking goes wrong, the next start does not ask
		_write(version)
		var d := _ask_android()
		_step = ""
		if int(d.get("stamp", 0)) > _seen:
			_seen = int(d["stamp"])
			# A swipe out of the list of recent apps also counts as a signal. Tell only of real trouble.
			if REASONS.has(int(d["reason"])) and (int(d["reason"]) not in [2, 3] or fell_at != ""): death = d
	_write(version)


static func step(what: String) -> void:
	if not _on: return
	_step = what
	print("start: ", what)
	_write()
	if _fall == what: OS.crash("asked to fall at: " + what)


## The start, or the first seconds of a flight, went well.
static func done() -> void:
	if not _on or _step == "": return
	_step = ""
	print("start: done")
	_write()


## Leaving the program during a start is not a crash.
static func away(yes: bool) -> void:
	if not _on or _step == "" or _away == yes: return
	_away = yes
	_write()


static func set_safe(level: int) -> void:
	safe = clampi(level, 0, LAST)
	if _on: _write()


static func trouble() -> bool:
	return fell_at != "" or not death.is_empty()


static var _version := ""

static func _write(version := "") -> void:
	if version != "": _version = version
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"version": _version, "step": _step, "away": _away, "safe": safe, "seen": _seen}))
		f.close()


## The whole story as plain text, for the screen and the clipboard.
static func report() -> String:
	var out := PackedStringArray()
	out.append("System Frontier %s, Godot %s" % [_version, Engine.get_version_info()["string"]])
	out.append("%s, Android %s" % [OS.get_model_name(), OS.get_version()] if OS.has_feature("android") else OS.get_distribution_name())
	out.append("%s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	if fell_at != "": out.append("Last step: %s" % fell_at)
	if not death.is_empty():
		out.append("Android says: %s%s" % [REASONS.get(int(death["reason"]), "reason %d" % int(death["reason"])), (", " + str(death["detail"])) if str(death["detail"]) != "" else ""])
		for l in death["trace"]: out.append(l)
	return "\n".join(out)


# ------------------------------------------------------------------ Android

static func _ask_android() -> Dictionary:
	if not Engine.has_singleton("AndroidRuntime"): return {}
	var ctx: Variant = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	var build: Variant = JavaClassWrapper.wrap("android.os.Build$VERSION")
	if ctx == null or build == null or int(build.SDK_INT) < 30: return {}
	var am: Variant = ctx.getSystemService("activity")
	if am == null: return {}
	var list: Variant = am.getHistoricalProcessExitReasons(ctx.getPackageName(), 0, 1)
	if JavaClassWrapper.get_exception() != null or list == null: return {}
	var rows: Variant = list.toArray()
	if not rows is Array or (rows as Array).is_empty(): return {}
	var info: Variant = rows[0]
	var why := int(info.getReason())
	var said: Variant = info.getDescription()
	var out := {"reason": why, "detail": str(said) if said != null else "", "stamp": int(info.getTimestamp()), "trace": PackedStringArray()}
	if why == 2: out["detail"] = "signal %d" % int(info.getStatus())
	if why == 5 and int(build.SDK_INT) >= 33:
		var stream: Variant = info.getTraceInputStream()
		if JavaClassWrapper.get_exception() == null and stream != null:
			var raw: Variant = stream.readAllBytes()
			if JavaClassWrapper.get_exception() == null and raw is PackedByteArray: out["trace"] = tell(raw)
			stream.close()
	JavaClassWrapper.get_exception()
	return out


## Reads the few parts we need of Android's crash record (a protocol buffer named Tombstone).
static func tell(raw: PackedByteArray) -> PackedStringArray:
	var out := PackedStringArray()
	var tid := -1
	var threads := {}
	for f in fields(raw):
		match int(f[0]):
			6: tid = _num(f[1])
			10:
				var sig := {}
				for g in fields(_raw(f[1])): sig[g[0]] = g[1]
				out.append("%s %s%s" % [_text(sig.get(2)), _text(sig.get(4)), (" at address 0x%x" % _num(sig[9])) if _num(sig.get(8)) == 1 and sig.has(9) else ""])
			14: out.append(_text(f[1]).left(220))
			15:
				for g in fields(_raw(f[1])):
					if g[0] == 1: out.append(_text(g[1]).left(220))
			16:
				var id := 0
				var body := PackedByteArray()
				for g in fields(_raw(f[1])):
					if g[0] == 1: id = _num(g[1])
					elif g[0] == 2: body = _raw(g[1])
				threads[id] = body
	if threads.has(tid):
		var n := 0
		for f in fields(threads[tid]):
			if f[0] == 2: out.append("thread: %s" % _text(f[1]))
			elif f[0] == 4 and n < 14:
				var fr := {}
				for g in fields(_raw(f[1])): fr[g[0]] = g[1]
				out.append("#%d %s %s+0x%x" % [n, _text(fr.get(6)).get_file(), _text(fr.get(4)).left(90), _num(fr.get(1))])
				n += 1
	return out


static func _num(v: Variant) -> int: return v if v is int else 0
static func _raw(v: Variant) -> PackedByteArray: return v if v is PackedByteArray else PackedByteArray()


static func _text(v: Variant) -> String:
	return (v as PackedByteArray).get_string_from_utf8() if v is PackedByteArray else ""


## Splits one protocol buffer message into [number, value]: int for numbers, bytes for the rest.
static func fields(b: PackedByteArray) -> Array:
	var out := []
	var at := 0
	while at < b.size():
		var key := _varint(b, at)
		at = key[1]
		var no: int = key[0] >> 3
		match int(key[0]) & 7:
			0:
				var v := _varint(b, at)
				at = v[1]
				out.append([no, v[0]])
			1:
				if at + 8 > b.size(): return out
				out.append([no, b.decode_s64(at)])
				at += 8
			2:
				var v := _varint(b, at)
				at = v[1]
				if int(v[0]) < 0 or at + int(v[0]) > b.size(): return out
				out.append([no, b.slice(at, at + int(v[0]))])
				at += int(v[0])
			5:
				if at + 4 > b.size(): return out
				out.append([no, b.decode_u32(at)])
				at += 4
			_: return out
	return out


static func _varint(b: PackedByteArray, at: int) -> Array:
	var v := 0
	var shift := 0
	while at < b.size() and shift < 64:
		v |= (b[at] & 0x7f) << shift
		shift += 7
		at += 1
		if b[at - 1] < 128: break
	return [v, at]
