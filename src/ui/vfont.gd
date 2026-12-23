extends RefCounted
## The game's own stroke font: every glyph is thin lines on a 4x6 grid, snapped to whole pixels, so
## text stays hard-edged at 480p and any size. Uppercase only. Each glyph is strokes joined by "|",
## each point two digits (x y).

const GLYPHS := {
	"A": "06 01 10 30 41 46|03 43", "B": "00 30 41 42 33 44 45 36 06 00|03 33", "C": "41 30 10 01 05 16 36 45",
	"D": "00 30 41 45 36 06 00", "E": "40 00 06 46|03 33", "F": "40 00 06|03 33",
	"G": "41 30 10 01 05 16 36 45 43 23", "H": "00 06|40 46|03 43", "I": "10 30|20 26|16 36",
	"J": "40 45 36 16 05", "K": "00 06|40 03 46", "L": "00 06 46", "M": "06 00 23 40 46", "N": "06 00 46 40",
	"O": "10 30 41 45 36 16 05 01 10", "P": "06 00 30 41 42 33 03", "Q": "10 30 41 45 36 16 05 01 10|24 46",
	"R": "06 00 30 41 42 33 03|23 46", "S": "41 30 10 01 02 13 33 44 45 36 16 05", "T": "00 40|20 26",
	"U": "00 05 16 36 45 40", "V": "00 04 26 44 40", "W": "00 06 23 46 40", "X": "00 46|40 06",
	"Y": "00 23 40|23 26", "Z": "00 40 06 46",
	"0": "10 30 41 45 36 16 05 01 10|15 31", "1": "11 20 26|16 36", "2": "01 10 30 41 42 06 46",
	"3": "01 10 30 41 42 33 44 45 36 16 05|13 33", "4": "36 30 03 43", "5": "40 00 02 32 43 45 36 06",
	"6": "41 30 10 01 05 16 36 45 44 33 03", "7": "00 40 16", "8": "13 02 01 10 30 41 42 33 13 04 05 16 36 45 44 33",
	"9": "05 16 36 45 41 30 10 01 02 13 43",
	".": "25 26", ",": "25 17", ":": "22 23|25 26", ";": "22 23|25 17", "-": "13 33", "+": "13 33|22 24", "/": "06 40",
	"(": "30 21 25 36", ")": "10 21 25 16", "%": "06 40|00 11|35 46", ">": "10 33 16", "<": "30 03 36",
	"'": "20 21", "!": "20 24|25 26", "?": "01 10 30 41 42 23 24|25 26", "_": "06 46", "#": "10 16|30 36|02 42|04 44",
	"=": "02 42|04 44", "[": "30 10 16 36", "]": "10 30 36 16", "$": "41 30 10 01 02 13 33 44 45 36 16 05|20 26", "*": "12 34|32 14|21 25",
	"&": "46 12 11 20 30 31 13 04 05 16 26 44",
}

static var _cache := {}


static func _strokes(ch: String) -> Array:
	if _cache.has(ch):
		return _cache[ch]
	var out: Array = []
	for stroke in String(GLYPHS.get(ch, "")).split("|", false):
		var pts := PackedVector2Array()
		for p in stroke.split(" ", false):
			pts.append(Vector2(int(p[0]), int(p[1])))
		out.append(pts)
	_cache[ch] = out
	return out


static func advance(h: float, track := 0.0) -> float:
	return roundf(h * 4.0 / 6.0) + maxf(2.0, roundf(h / 4.0)) + track


static func width(text: String, h: float, track := 0.0) -> float:
	return maxf(0.0, text.length() * advance(h, track) - maxf(2.0, roundf(h / 4.0)) - track)


## Draws from the top-left corner. line = 1 is the thin hard pixel line, 2+ a thicker stroke.
## The whole string is one draw call: every stroke as segments in a single draw_multiline (each glyph used to be
## a polyline and a pixel per stroke, thousands of calls a frame on a busy HUD), and the segments for a string
## are made once and kept, so the same label next frame is just a shift.
static var _seg_cache := {}


static func draw(c: CanvasItem, pos: Vector2, text: String, h: float, col: Color, line := 1.0, track := 0.0, slanted := false) -> void:
	if text == "":
		return
	var key := "%s|%s|%s|%s|%s" % [text, h, line, track, slanted]
	var segs: Variant = _seg_cache.get(key)
	if segs == null:
		segs = _segments(text, h, line, track)
		if slanted:
			segs = italic(segs, h)
		if _seg_cache.size() > 4000:
			_seg_cache.clear()
		_seg_cache[key] = segs
	if (segs as PackedVector2Array).is_empty():
		return
	c.draw_set_transform(Vector2(roundf(pos.x), roundf(pos.y)))
	c.draw_multiline(segs, col, -1.0 if line <= 1.0 else line, false)
	c.draw_set_transform(Vector2.ZERO)


static func _segments(text: String, h: float, line: float, track: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var x := 0.0
	var sx := roundf(h * 4.0 / 6.0) / 4.0
	var sy := h / 6.0
	var step := advance(h, track)
	var off := 0.5 if line <= 1.0 else 0.0
	for ch in text.to_upper():
		for stroke: PackedVector2Array in _strokes(ch):
			var prev := Vector2.INF
			for p in stroke:
				var q := Vector2(x + roundf(p.x * sx) + off, roundf(p.y * sy) + off)
				if prev != Vector2.INF:
					out.append(prev)
					out.append(q)
				prev = q
			if line <= 1.0 and prev != Vector2.INF:
				# Hard GL lines leave off their last pixel: a one-pixel segment puts it back.
				out.append(prev - Vector2(0.5, 0.0))
				out.append(prev + Vector2(0.5, 0.0))
			elif stroke.size() == 1 and prev != Vector2.INF:
				out.append(prev)
				out.append(prev + Vector2(0.01, 0.0))
		x += step
	return out


## Italics (a whisper): each point pushed right by how high up it is, a pixel for every four, so the letters lean.
static func italic(segs: PackedVector2Array, h: float) -> PackedVector2Array:
	var out := segs.duplicate()
	for i in out.size():
		var p := out[i]
		p.x += roundf((h - p.y) * 0.25)
		out[i] = p
	return out


## How much further right italics reach than upright text.
static func slant(h: float) -> float:
	return roundf(h * 0.25)


## The text cut to fit max_w, with "..." if it had to be cut (by measured width, not a guess per letter).
static func fit(text: String, h: float, max_w: float) -> String:
	if width(text, h) <= max_w:
		return text
	var n := text.length()
	while n > 0 and width(text.left(n).strip_edges() + "...", h) > max_w:
		n -= 1
	return text.left(n).strip_edges() + "..." if n > 0 else ""


## Key hints ("H HIRE", "X FIRE" ...) laid out left to right, onto the next line when the next one won't fit:
## never off the edge, never over what's under them. Returns the y under the last line.
static func keys(c: CanvasItem, pos: Vector2, max_w: float, items: Array, h: float, col: Color, line_h := 11.0) -> float:
	var x := pos.x
	var y := pos.y
	var gap := width("  ", h)
	for it: Variant in items:
		var t := String(it)
		var w := width(t, h)
		if x > pos.x and x + w > pos.x + max_w:
			x = pos.x
			y += line_h
		draw(c, Vector2(x, y), t, h, col)
		x += w + gap
	return y + line_h


## Splits into lines that fit max_w.
static func wrap(text: String, h: float, max_w: float) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for word in text.split(" ", false):
		var next := word if cur == "" else cur + " " + word
		if cur != "" and width(next, h) > max_w:
			out.append(cur)
			cur = word
		else:
			cur = next
	if cur != "":
		out.append(cur)
	return out
