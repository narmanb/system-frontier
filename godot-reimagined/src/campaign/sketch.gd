class_name Sketch
extends RefCounted
## A ship the player drew: two sheets of squares seen from above, nose up. The top sheet is
## glued onto the hull. Travels as a short text, so it fits into saves and into a ship's kit.

const SIDE := 25                       ## squares per side; the odd number leaves a middle column
const LEAST := 12                      ## fewer hull squares than this do not make a ship
const PAINTS := ["#dc3b2c", "#ff7a3c", "#f7bb2c", "#8fcf4f", "#2f9a55", "#1fa6a0", "#19cfe0", "#2f86d8", "#3f4fc4", "#8a4fd0", "#ff4fb0", "#ffb9c4", "#fbf0d8", "#d3dde6", "#8c94a4", "#5a4a3c", "#2b2836", "#c98d4d"]
const GLASS := 19                      ## these four come after the eighteen paints
const LAMP := 20
const ENGINE := 21
const GUN := 22
const LAST := 22
const HULL := 0
const TOP := 1

var sheets: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray()]


func _init() -> void:
	for i in 2: sheets[i].resize(SIDE * SIDE)


static func color(v: int) -> Color:
	match v:
		GLASS: return Color("#8fd8ea")
		LAMP: return Color("#fff0a8")
		ENGINE: return Color("#ff9b45")
		GUN: return Color("#3a4468")
	return Color(PAINTS[clampi(v, 1, PAINTS.size()) - 1])


func at(sheet: int, x: int, y: int) -> int:
	return sheets[sheet][y * SIDE + x] if x >= 0 and y >= 0 and x < SIDE and y < SIDE else 0


## Paints one square. The top sheet only holds where there is hull under it. True if it changed.
func put(sheet: int, x: int, y: int, v: int) -> bool:
	if x < 0 or y < 0 or x >= SIDE or y >= SIDE or at(sheet, x, y) == v: return false
	if sheet == TOP and v > 0 and at(HULL, x, y) == 0: return false
	sheets[sheet][y * SIDE + x] = v
	if sheet == HULL and v == 0: sheets[TOP][y * SIDE + x] = 0
	return true


## Pours paint into an area of one colour. Empty space has to be closed in, or nothing happens.
func pour(sheet: int, x: int, y: int, v: int) -> bool:
	var old := at(sheet, x, y)
	if old == v or sheet == TOP and at(HULL, x, y) == 0: return false
	var seen := {Vector2i(x, y): true}
	var queue: Array[Vector2i] = [Vector2i(x, y)]
	var i := 0
	while i < queue.size():
		var c := queue[i]
		i += 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if n.x < 0 or n.y < 0 or n.x >= SIDE or n.y >= SIDE:
				if old == 0 and sheet == HULL: return false
				continue
			if seen.has(n) or at(sheet, n.x, n.y) != old or sheet == TOP and at(HULL, n.x, n.y) == 0: continue
			seen[n] = true
			queue.append(n)
	for c in queue: put(sheet, c.x, c.y, v)
	return true


func count() -> int:
	return SIDE * SIDE - sheets[HULL].count(0)


func usable() -> bool:
	return count() >= LEAST


## Occupied squares of the hull.
func bounds() -> Rect2i:
	var r := Rect2i()
	for i in sheets[HULL].size():
		if sheets[HULL][i] > 0:
			var c := Rect2i(i % SIDE, i / SIDE, 1, 1)
			r = c if r.size == Vector2i.ZERO else r.merge(c)
	return r


## The three paints seen most, for sparks, scraps and the title bar.
func livery() -> Array:
	var n := {}
	for y in SIDE:
		for x in SIDE:
			var v := at(TOP, x, y)
			if v == 0: v = at(HULL, x, y)
			if v > 0 and v <= PAINTS.size(): n[v] = int(n.get(v, 0)) + 1
	var order := n.keys()
	order.sort_custom(func(a, b): return n[a] > n[b] or n[a] == n[b] and a < b)
	var out := []
	for v in order.slice(0, 3): out.append(PAINTS[v - 1])
	while out.size() < 3: out.append(["#dfe6ee", "#8c94a4", "#ffb347"][out.size()])
	return out


# ------------------------------------------------------------------ text

## Each run of equal squares is a letter ("." is empty) and, if longer than one, its length.
func code() -> String:
	var parts := PackedStringArray()
	for s in sheets:
		var t := ""
		var i := 0
		while i < s.size():
			var j := i
			while j < s.size() and s[j] == s[i]: j += 1
			if j < s.size() or s[i] > 0:
				t += ("." if s[i] == 0 else char(96 + s[i])) + (str(j - i) if j - i > 1 else "")
			i = j
		parts.append(t)
	return "-".join(parts)


## Reads a drawing. Damaged text gives whatever can be read and never more than fits.
static func from_code(text: String) -> Sketch:
	var out := Sketch.new()
	var parts := text.left(6000).split("-")
	for k in mini(2, parts.size()):
		var t := parts[k]
		var i := 0
		var n := 0
		while i < t.length() and n < SIDE * SIDE:
			var c := t.unicode_at(i)
			i += 1
			var v := 0 if c == 46 else c - 96
			var run := ""
			while i < t.length() and t.unicode_at(i) >= 48 and t.unicode_at(i) <= 57:
				if run.length() < 4: run += t[i]
				i += 1
			if v < 0 or v > LAST: continue
			for q in (maxi(1, int(run)) if run != "" else 1):
				if n >= SIDE * SIDE: break
				out.put(k, n % SIDE, n / SIDE, v)
				n += 1
	return out


# ------------------------------------------------------------------ shapes to start from

const SHAPES := ["Dart", "Ray", "Hauler", "Claw", "Saucer", "Empty"]

## Left half and middle column of each row. R, T and A are three paints, G glass, L lamp,
## E engine, U gun.
const ROWS := {
	"Dart": [[1, 13, 3], [
		"............A", "............A", "...........RR", "...........RR", "...........RR", "..........RRR", "..........RRR", "..........RRR",
		".....U....RRR", ".....U...RRRR", ".....U..RRRRR", ".....TRRRRRRR", "....RTRRRRRRR", "...RRTRRRRRRR", "..RRRTRRRRRRR", ".RRRRTRRRRRRR",
		"RRRRRTRRRRRRR", "AARRRTRRRRRRR", "AA..RTRRRRRRR", "A....T..RRRRR", "........EE.RR", "........EE.RR", "...........AA"], [
		"", "", "", "", "............T", "............G", "...........GG", "...........GG", "...........GG", "...........GG", "...........TT", "..........RRT",
		"..........RRT", "..........RRT", "..........RRT", "..........RRT", "..........RRT", "..........RRT", "...........RT", "...........RT"]],
	"Ray": [[9, 7, 3], [
		"", "", "........A....", "........R....", "........RR..R", ".......RRRRRR", "......RRRRRRR", ".....RRRRRRRR", "....RRRRRRRRR", "...RRRRRRRRRR", "..RRRRRRRRRRR",
		".RRRRRRRRRRRR", "TRRRRRRRRRRRR", "TT.RRRRRRRRRR", "T....RRRRRRRR", ".......RRRRRR", "........EE.RR", "........EE..R", "............R", "............R", "............T",
		"............T", "............A"], [
		"", "", "", "", "", "...........TT", "..........TGG", "..........TGG", "..........TGG", ".........LTTT", "........TTRRR", ".......TTRRRR", "........TTRRR", ".........TTRR", "...........TT"]],
	"Hauler": [[13, 5, 2], [
		"", ".........RRRR", "........RRRRR", "........RRRRR", "........RRRRR", "...U....RRRRR", "...U.....RRRR", "..TTT....RRRR", "..TTTAAAARRRR", "..TTTAAAARRRR", "..TTT....RRRR",
		"..TTTAAAARRRR", "..TTTAAAARRRR", "..TTT....RRRR", "..TTTAAAARRRR", "..TTTAAAARRRR", "..TTT...RRRRR", "..TTT...RRRRR", "..TTT...RRRRR", "..EEE...RRRRR", "..EEE....EEEE", ".........EEEE"], [
		"", "", ".........GGGG", ".........GGGG", ".........TTTT", "", "", "", "..AAA.....TTT", "..AAA.....TTT", "", "..AAA.....TTT", "..AAA.....TTT", "", "..AAA.....TTT", "..AAA.....TTT", "",
		"..........LLL"]],
	"Claw": [[5, 17, 4], [
		"", "", "......A......", ".....RR......", "....RRR......", "...RRR.......", "..RRRR.......", "..RRR........", ".RRRR....U.RR", ".RRRR....URRR", ".RRRR...RRRRR", ".RRRRR.RRRRRR", "..RRRRRRRRRRR",
		"..RRRRRRRRRRR", "...RRRRRRRRRR", "....RRRRRRRRR", ".....RRRRRRRR", "......RRRRRRR", "......EE.RRRR", "......EE.RRRR", "..........RRR", "...........TT", "............T"], [
		"", "", "", "", "", "...T.........", "..TT.........", "..T..........", ".TT..........", ".TT.........G", ".TT........GG", "..TT.......GG", "...TT......GG", "....TTT...TTT", ".....TTTTTTTT", ".......TTTTTT", ".........TTTT", "..........TTT", "...........LL"]]}


static func shape(name_: String) -> Sketch:
	var out := Sketch.new()
	if name_ == "Saucer":
		for y in SIDE:
			for x in SIDE:
				var d := Vector2(x - 12, y - 12).length()
				if d < 11.6: out.put(HULL, x, y, 14 if d < 9.6 else 10)
				if d < 8.2: out.put(TOP, x, y, 20 if d > 6.4 and (absi(x - 12) < 2 or absi(y - 12) < 2) else (14 if d > 4.2 else 19))
		for x in [6, 7, 17, 18]:
			for y in [20, 21]: out.put(HULL, x, y, ENGINE)
		for x in [9, 15]:
			for y in 3: out.put(HULL, x, y, GUN)
		return out
	if not ROWS.has(name_): return out
	var pens: Array = ROWS[name_][0]
	var key := {"R": pens[0], "T": pens[1], "A": pens[2], "G": GLASS, "L": LAMP, "E": ENGINE, "U": GUN}
	for k in 2:
		var rows: Array = ROWS[name_][1 + k]
		for y in rows.size():
			var r: String = rows[y]
			for x in r.length():
				if key.has(r[x]):
					out.put(k, x, y + 1, key[r[x]])
					out.put(k, SIDE - 1 - x, y + 1, key[r[x]])
	return out
