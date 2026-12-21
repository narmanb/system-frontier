class_name BevelBox
extends StyleBox
## The chiselled edges of a mid-nineties desktop, cut from warm card stock instead of grey
## plastic: hard two-step bevels, a faint paper grain, and a soft shadow under windows.

enum { RAISED, PRESSED, SUNKEN, WINDOW, FLAT, TITLE, GROUP, WELL, FOCUS, TIP, TAB, TAB_OFF, LINE }

const LIGHT := Color("#fffdf6")
const SOFT := Color("#e2ddd1")
const SHADE := Color("#8d877c")
const DARK := Color("#26252d")

var kind := RAISED
var face := Color("#cbc6ba")
var face2 := Color(0, 0, 0, 0)       ## right-hand colour of a title gradient
var w := 2.0
var grain := 1.0
var shadow := 0.0
var alpha := 1.0

static var _grain: Texture2D
static var _shadow: Texture2D


static func make(k: int, face_ := Color("#cbc6ba"), pad := Vector4(10, 8, 10, 8)) -> BevelBox:
	var b := BevelBox.new()
	b.kind = k
	b.face = face_
	b.content_margin_left = pad.x
	b.content_margin_top = pad.y
	b.content_margin_right = pad.z
	b.content_margin_bottom = pad.w
	return b


static func _load() -> void:
	if _grain == null:
		_grain = load("res://art/ui/grain.png")
		_shadow = load("res://art/ui/shadow.png")


func _fill(ci: RID, r: Rect2, c: Color) -> void:
	c.a *= alpha
	RenderingServer.canvas_item_add_rect(ci, r, c)


## One step of a bevel: top/left in `a`, bottom/right in `b`.
func _edge(ci: RID, r: Rect2, a: Color, b: Color) -> void:
	_fill(ci, Rect2(r.position.x, r.position.y, r.size.x - w, w), a)
	_fill(ci, Rect2(r.position.x, r.position.y + w, w, r.size.y - w * 2.0), a)
	_fill(ci, Rect2(r.position.x, r.end.y - w, r.size.x, w), b)
	_fill(ci, Rect2(r.end.x - w, r.position.y, w, r.size.y - w), b)


func _paper(ci: RID, r: Rect2, amount := 1.0) -> void:
	if grain > 0.0 and r.size.x > 4.0 and r.size.y > 4.0:
		RenderingServer.canvas_item_add_texture_rect(ci, r, _grain.get_rid(), true, Color(1, 1, 1, grain * amount * alpha))


func _draw(ci: RID, r: Rect2) -> void:
	_load()
	match kind:
		RAISED, TAB:
			_fill(ci, r.grow(-w), face)
			_fill(ci, Rect2(r.position + Vector2(w, w) * 2.0, Vector2(r.size.x - w * 4.0, minf(r.size.y * 0.42, 26.0))), Color(1, 1, 1, 0.13))
			_paper(ci, r.grow(-w))
			_edge(ci, r, LIGHT, DARK if kind == RAISED else SHADE)
			_edge(ci, r.grow(-w), SOFT, SHADE)
			if kind == TAB:
				_fill(ci, Rect2(r.position.x + w, r.end.y - w * 2.0, r.size.x - w * 2.0, w * 3.0), face)
		TAB_OFF:
			var q := Rect2(r.position + Vector2(0, w * 3.0), r.size - Vector2(0, w * 3.0))
			_fill(ci, q, face.darkened(0.07))
			_paper(ci, q)
			_edge(ci, q, SOFT, SHADE)
			_fill(ci, Rect2(q.position.x, q.end.y - w, q.size.x, w), LIGHT)
		PRESSED:
			_fill(ci, r, face.darkened(0.05))
			_paper(ci, r.grow(-w))
			_edge(ci, r, DARK, LIGHT)
			_edge(ci, r.grow(-w), SHADE, SOFT)
		SUNKEN, WELL:
			_fill(ci, r, face)
			if kind == SUNKEN:
				_paper(ci, r.grow(-w * 2.0), 0.6)
			_edge(ci, r, SHADE, LIGHT)
			_edge(ci, r.grow(-w), DARK, SOFT)
		WINDOW:
			if shadow > 0.0:
				var s := r.grow(26.0)
				s.position += Vector2(5, 9)
				RenderingServer.canvas_item_add_nine_patch(ci, s, Rect2(0, 0, 96, 96), _shadow.get_rid(), Vector2(44, 44), Vector2(44, 44), RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, Color(1, 1, 1, shadow * alpha))
			_fill(ci, r, face)
			_paper(ci, r.grow(-w * 2.0))
			_edge(ci, r, SOFT, DARK)
			_edge(ci, r.grow(-w), LIGHT, SHADE)
		TITLE:
			var b := face2 if face2.a > 0.0 else face
			var c1 := Color(face, face.a * alpha)
			var c2 := Color(b, b.a * alpha)
			RenderingServer.canvas_item_add_polygon(ci, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([c1, c2, c2, c1]))
			_fill(ci, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.46)), Color(1, 1, 1, 0.07))
			_paper(ci, r, 0.7)
		GROUP:
			var q := Rect2(r.position + Vector2(0, 12), r.size - Vector2(0, 12))
			_edge(ci, q, SHADE, LIGHT)
			_edge(ci, q.grow(-w), LIGHT, SHADE)
		FOCUS:
			var q := r.grow(3.0)
			for side in [Rect2(q.position.x, q.position.y, q.size.x, 3), Rect2(q.position.x, q.end.y - 3, q.size.x, 3), Rect2(q.position.x, q.position.y, 3, q.size.y), Rect2(q.end.x - 3, q.position.y, 3, q.size.y)]:
				_fill(ci, side, Color("#ffb52e"))
			var d := r.grow(-7.0)
			var x := d.position.x
			while x < d.end.x:
				_fill(ci, Rect2(x, d.position.y, 2, 2), DARK)
				_fill(ci, Rect2(x, d.end.y - 2, 2, 2), DARK)
				x += 5.0
			var y := d.position.y
			while y < d.end.y:
				_fill(ci, Rect2(d.position.x, y, 2, 2), DARK)
				_fill(ci, Rect2(d.end.x - 2, y, 2, 2), DARK)
				y += 5.0
		TIP:
			_fill(ci, Rect2(r.position + Vector2(5, 6), r.size), Color(0.04, 0.03, 0.10, 0.30))
			_fill(ci, r, DARK)
			_fill(ci, r.grow(-w), face)
			_paper(ci, r.grow(-w), 0.7)
		LINE:
			_fill(ci, Rect2(r.position.x, r.get_center().y - w, r.size.x, w), SHADE)
			_fill(ci, Rect2(r.position.x, r.get_center().y, r.size.x, w), LIGHT)
		_:
			_fill(ci, r, face)
