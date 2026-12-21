class_name Taskbar
extends PanelContainer
## The bar along the bottom of the desktop and the map: Launch, open tasks, wallet, tray.

const H := 64.0

var launch: Button
var _box: BevelBox
var _tasks: HBoxContainer
var _wallet: PanelContainer
var _purse: HBoxContainer
var _mute: Button
var _clock: Label
var _t := 0.0
var _shown := {}


static func make(on_launch: Callable) -> Taskbar:
	var b := Taskbar.new()
	b._box = Look.box(BevelBox.RAISED, Look.FACE, Vector4(6, 6, 6, 6))
	b.add_theme_stylebox_override("panel", b._box)
	var row := Look.hbox(8)
	b.add_child(row)
	b.launch = Look.tool("Launch", "menu", on_launch, 24)
	b.launch.custom_minimum_size = Vector2(150, 50)
	row.add_child(b.launch)
	var line := VSeparator.new()
	line.add_theme_stylebox_override("separator", Look.box(BevelBox.FLAT, BevelBox.SHADE, Vector4(1, 0, 1, 0)))
	row.add_child(line)
	b._tasks = Look.hbox(6)
	b._tasks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b._tasks)
	b._wallet = PanelContainer.new()
	b._wallet.add_theme_stylebox_override("panel", Look.box(BevelBox.WELL, Color("#ece7da"), Vector4(10, 2, 12, 2)))
	b._purse = Look.hbox(14)
	b._wallet.add_child(b._purse)
	row.add_child(b._wallet)
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel", Look.box(BevelBox.WELL, Color("#c1bcb0"), Vector4(6, 2, 10, 2)))
	var tr := Look.hbox(6)
	tray.add_child(tr)
	b._mute = Look.tray_button("sound", func(): Options.set_v("mute", not Options.get_v("mute")))
	tr.add_child(b._mute)
	b._clock = Look.label("", 22)
	b._clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b._clock.custom_minimum_size.x = 92
	b._clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(b._clock)
	row.add_child(tray)
	b._tick()
	b._options()
	return b


func _ready() -> void:
	Options.changed.connect(_options)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _exit_tree() -> void:
	if Options.changed.is_connected(_options): Options.changed.disconnect(_options)
	if get_viewport().size_changed.is_connected(_fit): get_viewport().size_changed.disconnect(_fit)


func _options() -> void:
	_mute.icon = Look.icon("mute" if Options.get_v("mute") else "sound")


func _fit() -> void:
	var full := get_viewport().get_visible_rect().size
	var safe := Look.safe_rect(get_viewport())
	_box.content_margin_left = safe.position.x + 9
	_box.content_margin_right = full.x - safe.end.x + 9
	_box.content_margin_bottom = full.y - safe.end.y + 9
	position = Vector2(-3, safe.end.y - H)
	size = Vector2(full.x + 6, H + full.y - safe.end.y + 3)


func _process(dt: float) -> void:
	_t += dt
	if _t > 5.0:
		_t = 0.0
		_tick()


func _tick() -> void:
	var now := Time.get_time_dict_from_system()
	var h := int(now["hour"])
	_clock.text = "%d:%02d %s" % [12 if h % 12 == 0 else h % 12, int(now["minute"]), "AM" if h < 12 else "PM"]


## items: [[text, icon, Callable]...]
func show_tasks(items: Array) -> void:
	for c in _tasks.get_children(): c.queue_free()
	for it in items:
		var b := Look.tool(it[0], it[1], it[2])
		b.custom_minimum_size = Vector2(132, 50)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_tasks.add_child(b)


## Credits, salvage and Master Disks of a campaign; {} hides them.
func show_wallet(c: Dictionary) -> void:
	_wallet.visible = not c.is_empty()
	for q in _purse.get_children(): q.queue_free()
	if c.is_empty(): return
	var w: Dictionary = c["wallet"]
	_purse.add_child(Look.count("star", Look.money(int(w["credits"]))))
	for k in ["alloy", "circuits", "data"]:
		_purse.add_child(Look.count(k, str(int(w["salvage"][k]))))
	_purse.add_child(Look.count("disk", "%d/%d" % [Campaign.disks(c), Campaign.DISKS_NEEDED]))
	if int(w["warrant"]) > 0:
		_purse.add_child(Look.count("law", str(int(w["warrant"]))))
