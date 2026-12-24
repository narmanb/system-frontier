extends Node
## Autoload "Options": player settings in user://options.json, applied live.

signal changed

const PATH := "user://options.json"
const DEFAULTS := {
	"quality": -1,              # 0 low, 1 medium, 2 high, -1 not chosen yet
	"fullscreen": true, "fps": 0, "steady": true, "camera": 1.0, "shake": 1.0, "flash": true, "rumble": true,
	"master": 0.9, "music": 0.65, "effects": 0.85, "mute": false,
	"touch_scale": 1.0, "touch_alpha": 0.80, "lefty": false, "stick": "float", "flying": "thrusters", "bar": "stay",
	"assist": 1.0, "autofire": false, "names": true, "hints": true, "difficulty": "standard",
	"last_slot": -1, "tips_seen": {}}

const SCALES := [0.70, 0.90, 1.0]        ## 3D resolution of each preset
const PHONE_SCALES := [0.70, 1.0, 1.0]
var data := DEFAULTS.duplicate(true)
var _save_t := -1.0
var _view := 1.0                       ## see Pace


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Recorder.begin(str(ProjectSettings.get_setting("application/config/version")))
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
	if key == "quality" and Recorder.safe > 0: Recorder.set_safe(0)        # the player's choice ends Safe Mode
	elif data.get(key) == value:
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
	if Recorder.safe > 0: return 0
	var q := int(data["quality"])
	if q < 0:
		return 1 if OS.has_feature("mobile") else 2
	return clampi(q, 0, 2)


func apply() -> void:
	var on := not bool(data["mute"])
	Sound.volumes(float(data["master"]) if on else 0.0, float(data["music"]), float(data["effects"]))
	Engine.max_fps = int(data["fps"])
	var q := quality()
	_picture()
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


## 3D resolution of the preset in use.
func scale() -> float:
	return (PHONE_SCALES if OS.has_feature("mobile") else SCALES)[quality()]


## Edge smoothing of the preset in use. Phones smooth only on High: see _picture.
func edges() -> Viewport.MSAA:
	if OS.has_feature("mobile"): return [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X][quality()]
	return [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality()]


## On Android, Godot 4.7 loses graphics memory in every frame that is both smoothed and drawn
## smaller than the screen (godotengine/godot issues 124258 and 126228), so never both there.
func _picture() -> void:
	var root := get_tree().root
	var k := scale() * _view
	root.msaa_3d = Viewport.MSAA_DISABLED if OS.has_feature("mobile") and k < 1.0 else edges()
	root.scaling_3d_scale = k


## Set by Pace: draws the 3D picture smaller than the preset asks for.
func view_scale(k: float) -> void:
	_view = k
	_picture()
