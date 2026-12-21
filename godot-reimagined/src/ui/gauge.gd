class_name Gauge
extends Control
## A chunky segmented progress bar in a sunken field.

var value := 1.0: set = set_value
var ghost := 0.0                     ## previous value, drains slowly to show a loss
var fill := Color("#1f3d94")
var fill_low := Color(0, 0, 0, 0)    ## colour used below `low`
var low := 0.0
var back := Color("#fbf7ec")
var block := 13.0
var gap := 3.0
var pulse := false
var _t := 0.0


static func make(w: float, h: float, color: Color) -> Gauge:
	var g := Gauge.new()
	g.custom_minimum_size = Vector2(w, h)
	g.fill = color
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


func set_value(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if absf(v - value) > 0.0005:
		value = v
		queue_redraw()


func _process(dt: float) -> void:
	_t += dt
	if ghost > value:
		ghost = maxf(value, ghost - dt * 0.35)
		queue_redraw()
	else:
		ghost = value
	if pulse:
		queue_redraw()


func _draw() -> void:
	var ci := get_canvas_item()
	var b := BevelBox.make(BevelBox.WELL, back)
	b.draw(ci, Rect2(Vector2.ZERO, size))
	var inner := Rect2(Vector2(6, 6), size - Vector2(12, 12))
	var n := maxi(1, int((inner.size.x + gap) / (block + gap)))
	var bw := (inner.size.x + gap) / n - gap
	var c := fill
	if low > 0.0 and value < low and fill_low.a > 0.0:
		c = fill_low
	if pulse and fposmod(_t, 0.5) < 0.22:
		c = c.lightened(0.45)
	for i in n:
		var a := float(i) / n
		var x := inner.position.x + i * (bw + gap)
		var lit := clampf((value - a) * n, 0.0, 1.0)
		var was := clampf((ghost - a) * n, 0.0, 1.0)
		if was > 0.02:
			draw_rect(Rect2(x, inner.position.y, bw * was, inner.size.y), Color("#ffb52e"))
		if lit > 0.02:
			var r := Rect2(x, inner.position.y, bw * lit, inner.size.y)
			draw_rect(r, c)
			draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.32)), Color(1, 1, 1, 0.24))
