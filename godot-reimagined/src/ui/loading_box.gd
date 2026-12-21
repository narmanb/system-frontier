class_name LoadingBox
extends RefCounted
## "Copying files": sheets fly from the drive to the ship while the sector is being cut.

var win: Win
var gauge: Gauge
var file: Label
var _papers: Papers


static func make(title: String, icon: String, from: String, head: String, text: String) -> LoadingBox:
	var b := LoadingBox.new()
	var w := Win.make(title, icon, false, 18)
	w.can_drag = false
	b.win = w
	var top := Look.hbox(18)
	w.body.add_child(top)
	b._papers = Papers.new()
	b._papers.custom_minimum_size = Vector2(300, 132)
	top.add_child(b._papers)
	var col := Look.vbox(4)
	col.custom_minimum_size.x = 420
	top.add_child(col)
	col.add_child(Look.label(head, 30, Look.NAVY, true))
	var p := Look.para(text, 22)
	p.custom_minimum_size = Vector2(420, 90)
	col.add_child(p)
	b.file = Look.label("Copying...", 22)
	b.file.clip_text = true
	w.body.add_child(b.file)
	b.gauge = Gauge.make(738, 40, Look.PICK)
	b.gauge.block = 20.0
	b.gauge.value = 0.0
	w.body.add_child(b.gauge)
	var l := Look.label("From %s to this ship" % from, Look.SMALL, Look.DIM)
	w.body.add_child(l)
	return b


func refresh(progress: float, name_: String) -> void:
	gauge.value = maxf(gauge.value, progress)
	gauge.ghost = 0.0
	file.text = "Copying %s" % name_


class Papers extends Control:
	var _t := 0.0

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var mid := size.y * 0.60
		draw_texture_rect(Look.icon("folder_open"), Rect2(0, mid - 42, 84, 84), false)
		draw_texture_rect(Look.icon("ship"), Rect2(size.x - 88, mid - 44, 88, 88), false)
		for i in 3:
			var u := fposmod(_t * 0.62 + i / 3.0, 1.0)
			var p := Vector2(lerpf(52, size.x - 62, u), mid - 12 - sin(u * PI) * 58.0)
			var s := 40.0 * smoothstep(0.0, 0.12, u) * smoothstep(1.0, 0.88, u)
			draw_set_transform(p, sin(u * 9.0 + i) * 0.5 + u * 1.2, Vector2.ONE)
			draw_texture_rect(Look.icon(["file", "note", "mail"][i]), Rect2(-s * 0.5, -s * 0.5, s, s), false)
		draw_set_transform(Vector2.ZERO, 0.0)
