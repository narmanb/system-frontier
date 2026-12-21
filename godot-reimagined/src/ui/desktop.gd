class_name Desktop
extends Control
## The desktop: shortcut icons down the left and a Welcome window with the next thing to do.

signal asked(what: String)

const TIPS := [
	"Space has no friction. Point the other way and burn to stop.",
	"A fold passes straight through shots. It also passes through your problems, briefly.",
	"Shoot the ink off an infected file before you touch it. It thanks you by not exploding.",
	"Friends hand over files they find. Send a gift from the Crews window and see who warms up.",
	"The Tinker comes when called. He charges more when you look desperate, so he always charges more.",
	"Four Master Disks open the Inkwell. Races, duels and black holes hold one each, and there are two holes.",
	"Carriers fold home with your files if you dawdle. Watch for the hourglass over their heads.",
	"Hold still near a Registry ship and it will settle for a fine. Run, and it will settle for you.",
	"The radar never runs out of paper. Fly off one edge and you arrive on the other.",
	"Rest the guns at three quarters heat. A locked gun is a very expensive paperweight.",
	"The big paper bird is not evil. It has been folding itself for a very long time.",
	"The Navigator can fly for you. It is careful, polite, and slower than you are."]

var welcome: Win
var icons: Array = []
var _tip: Label
var _at := 0
var _mark: Label
var _last := {}


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## `last` is the campaign "Continue" would open, or {}.
func setup(last: Dictionary) -> void:
	_last = last
	theme = Look.theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for it in [["Campaigns", "drive", "slots"], ["Recycle Bin", "bin", "bin"], ["Workshop", "ship", "workshop"], ["Options", "gear", "options"], ["Help", "help", "help"]]:
		var b := DeskIcon.new(it[0], it[1])
		b.pressed.connect(_ask.bind(it[2]))
		add_child(b)
		icons.append(b)
	_mark = Look.label("System Frontier: Reimagined\nVersion %s" % ProjectSettings.get_setting("application/config/version"), 18, Color(1, 1, 1, 0.72))
	_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mark.add_theme_color_override("font_shadow_color", Color(0, 0, 0.1, 0.8))
	add_child(_mark)
	_build_welcome()


func _ask(what: String) -> void:
	Sound.ui("ui_click")
	asked.emit(what)


func _build_welcome() -> void:
	welcome = Win.make("Welcome", "info", false, 12)
	welcome.can_drag = false
	var row := Look.hbox(14)
	welcome.body.add_child(row)
	# the tip card
	_at = randi() % TIPS.size()
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Look.box(BevelBox.TIP, Look.TIP, Vector4(16, 12, 16, 12)))
	card.custom_minimum_size = Vector2(326, 0)
	var col := Look.vbox(6)
	card.add_child(col)
	var head := Look.hbox(10)
	head.add_child(Look.pic("info", 40))
	var h := Look.label("Did you know...", 24, Look.INK, true)
	h.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(h)
	col.add_child(head)
	_tip = Look.para(TIPS[_at], 22)
	_tip.custom_minimum_size = Vector2(290, 116)
	_tip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_tip)
	var next := Look.button("Next tip", func():
		_at = (_at + 1) % TIPS.size()
		_tip.text = TIPS[_at], "", Vector2(140, 52))
	next.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(next)
	row.add_child(card)
	# what to do next
	var acts := Look.vbox(8)
	row.add_child(acts)
	if not _last.is_empty():
		var info := Campaign.drive_info(_last)
		acts.add_child(big(Look.face(str(_last["team"])), "Continue", "%s on %s %s, %d of %d sectors clean" % [_last["pilot"], info["letter"], info["star"], Campaign.cleared(_last), Campaign.SECTORS], _ask.bind("continue")))
	acts.add_child(big(Look.icon("network"), "New campaign", "Pick a crew, a ship and a star system.", _ask.bind("new")))
	acts.add_child(big(Look.icon("bin"), "Recycle Bin", "Endless waves, a table of records, no way out.", _ask.bind("bin")))
	if _last.is_empty():
		acts.add_child(big(Look.icon("help"), "How to fly", "Five minutes of reading. Or thirty seconds.", _ask.bind("help")))
	add_child(welcome)


## A wide button with a picture and two lines.
static func big(tex: Texture2D, title: String, detail: String, act: Callable, size_ := Vector2(500, 84)) -> Button:
	var b := Look.offer("info", title, detail, 0, act, size_)
	((b.get_child(0) as Control).get_child(0) as TextureRect).texture = tex
	((b.get_child(0) as Control).get_child(0) as TextureRect).custom_minimum_size = Vector2(60, 60)
	return b


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()
	_layout.call_deferred()


func _exit_tree() -> void:
	if get_viewport().size_changed.is_connected(_layout): get_viewport().size_changed.disconnect(_layout)


func _layout() -> void:
	if welcome == null: return
	var safe := Look.safe_rect(get_viewport())
	var floor_y := safe.end.y - Taskbar.H
	for i in icons.size():
		icons[i].position = Vector2(safe.position.x + 12, safe.position.y + 12 + i * minf(126.0, (floor_y - safe.position.y - 18.0) / icons.size()))
	welcome.reset_size()
	var left := safe.position.x + 148.0
	welcome.position = Vector2(left + (safe.end.x - left - welcome.size.x) * 0.5, floor_y - welcome.size.y - 16.0).round()
	_mark.reset_size()
	_mark.position = Vector2(safe.end.x - _mark.size.x - 14, floor_y - _mark.size.y - 8)
	_mark.visible = welcome.position.x + welcome.size.x < _mark.position.x - 8


## A shortcut: picture with a caption that turns solid navy when pointed at.
class DeskIcon extends Button:
	var caption := ""
	var tex: Texture2D

	func _init(text_: String, icon_name: String) -> void:
		caption = text_
		tex = Look.icon(icon_name)
		custom_minimum_size = Vector2(128, 116)
		size = custom_minimum_size
		for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		for sig in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
			(sig as Signal).connect(queue_redraw)
		focus_entered.connect(func(): Sound.play("ui_move", 0.35))

	func _draw() -> void:
		var lit := is_hovered() or has_focus() or button_pressed
		var c := Color(0.62, 0.70, 1.0) if lit else Color.WHITE
		draw_texture_rect(tex, Rect2((size.x - 74.0) * 0.5 + 3, 5, 74, 74), false, Color(0, 0, 0.08, 0.45))
		draw_texture_rect(tex, Rect2((size.x - 74.0) * 0.5, 1, 74, 74), false, c)
		Look._fonts()
		var w := Look.regular.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 12.0
		var r := Rect2((size.x - w) * 0.5, 80, w, 30).abs()
		if lit:
			draw_rect(r, Look.PICK)
			var x := r.position.x
			while x < r.end.x:
				draw_rect(Rect2(x, r.position.y, 2, 2), Color("#ffd98a"))
				draw_rect(Rect2(x, r.end.y - 2, 2, 2), Color("#ffd98a"))
				x += 5.0
		Look.write(self, caption, Vector2(size.x * 0.5, 95), 22, Color.WHITE, false, 1, Color(0, 0, 0.1, 0.0 if lit else 0.85))
