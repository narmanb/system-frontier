extends Node
## Autoload "Options": player settings in user://options.json, applied live.

signal changed

const PATH := "user://options.json"
const DEFAULTS := {
	"quality": -1,              # 0 low, 1 medium, 2 high, -1 not chosen yet
	"fullscreen": true, "fps": 0, "steady": true, "camera": 1.0, "shake": 1.0, "flash": true, "rumble": true,
	"master": 0.9, "music": 0.65, "effects": 0.85, "mute": false,
	"touch_scale": 1.0, "touch_alpha": 0.80, "lefty": false, "stick": "float", "steer": "point",
	"assist": 1.0, "autofire": false, "names": true, "hints": true, "difficulty": "standard",
	"last_slot": -1, "tips_seen": {}}

const SCALES := [0.70, 0.90, 1.0]        ## 3D resolution of each preset
var data := DEFAULTS.duplicate(true)
var _save_t := -1.0
var _view := 1.0                       ## see Pace


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_file()
	apply()


func load_file() -> void:
	data = DEFAULTS.duplicate(true)
	if not FileAccess.file_exists(PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		for k in DEFAULTS:
			if parsed.has(k) and (typeof(parsed[k]) == typeof(DEFAULTS[k]) or (parsed[k] is float and DEFAULTS[k] is int)):
				data[k] = int(parsed[k]) if DEFAULTS[k] is int else parsed[k]


func get_v(key: String) -> Variant:
	return data.get(key, DEFAULTS.get(key))


func set_v(key: String, value: Variant) -> void:
	if data.get(key) == value:
		return
	data[key] = value
	_save_t = 0.6
	apply()
	changed.emit()


func _process(dt: float) -> void:
	if _save_t > 0.0:
		_save_t -= dt
		if _save_t <= 0.0:
			save_file()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE] and _save_t > 0.0:
		save_file()


func save_file() -> void:
	_save_t = -1.0
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


## Quality actually in use. Until the player chooses, phones start on medium.
func quality() -> int:
	var q := int(data["quality"])
	if q < 0:
		return 1 if OS.has_feature("mobile") else 2
	return clampi(q, 0, 2)


func apply() -> void:
	var on := not bool(data["mute"])
	Sound.volumes(float(data["master"]) if on else 0.0, float(data["music"]), float(data["effects"]))
	Engine.max_fps = int(data["fps"])
	var q := quality()
	var root := get_tree().root
	root.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	root.scaling_3d_scale = SCALES[q] * _view
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 3072][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW][q])
	if OS.has_feature("android"):
		# Off brings back the status and navigation bars; the engine fits the picture between them.
		if (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != bool(data["fullscreen"]):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if data["fullscreen"] else DisplayServer.WINDOW_MODE_MAXIMIZED)
	elif not OS.has_feature("mobile") and DisplayServer.get_name() != "headless" and not OS.get_cmdline_args().has("--resolution"):
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if data["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want and (data["fullscreen"] or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(want)


## Set by Pace: draws the 3D picture smaller than the preset asks for.
func view_scale(k: float) -> void:
	_view = k
	get_tree().root.scaling_3d_scale = SCALES[quality()] * k
