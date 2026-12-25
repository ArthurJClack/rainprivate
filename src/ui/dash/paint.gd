extends RefCounted
## What dashes are made of: plates of plastic, wood, metal, carbon or the car's own paint, seven-segment figures, dials.
## Everything is in the dash's own units; whoever calls has set the scale.

const VFont := preload("res://src/ui/vfont.gd")
## Which of the seven are on: top, right up, right down, bottom, left down, left up, middle.
const SEVEN := {"0": 63, "1": 6, "2": 91, "3": 79, "4": 102, "5": 109, "6": 125, "7": 7, "8": 127, "9": 111, "-": 64, "P": 115, "R": 80, "N": 84, "D": 94, "E": 121, "F": 113, " ": 0}


## A plate: rounded corners [top left, top right, bottom right, bottom left] and a top that bulges up by `arch`.
static func plate(r: Rect2, corners: Array, arch: float = 0.0, slant: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var at: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var into: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for i in 4:
		var q := minf(float(corners[i]), minf(r.size.x, r.size.y) * 0.5)
		if q < 0.1:
			out.append(at[i])
			continue
		var mid := at[i] + into[i] * q
		for n in 9:
			out.append(mid + Vector2.from_angle(PI + (i + n / 8.0) * PI * 0.5) * q)
	if arch != 0.0:
		var top := PackedVector2Array()
		for n in 25:                   # along the top, between the corners
			top.append(Vector2(lerpf(r.position.x + float(corners[0]), r.end.x - float(corners[1]), n / 24.0), r.position.y))
		var split := 9 if float(corners[0]) >= 0.1 else 1
		out = out.slice(0, split) + top + out.slice(split)
	for i in out.size():
		var u := (out[i].x - r.position.x) / r.size.x
		var down := 1.0 - (out[i].y - r.position.y) / r.size.y
		out[i].y -= arch * (1.0 - pow(2.0 * u - 1.0, 2.0)) * down
		out[i].x += slant * (0.5 - u) * 2.0 * down       # narrower at the top
	return out


static func shade(c: Color, by: float) -> Color:
	return Color(clampf(c.r * by, 0, 1), clampf(c.g * by, 0, 1), clampf(c.b * by, 0, 1), c.a)


static func _fill(c: CanvasItem, p: PackedVector2Array, stops: Array) -> void:
	var lo := INF
	var hi := -INF
	for q in p:
		lo = minf(lo, q.y)
		hi = maxf(hi, q.y)
	for i in stops.size() - 1:         # a band for every two stops
		var y0 := lerpf(lo, hi, float(stops[i][0]))
		var y1 := lerpf(lo, hi, float(stops[i + 1][0]))
		var a: Color = stops[i][1]
		var b: Color = stops[i + 1][1]
		for part in Geometry2D.intersect_polygons(p, PackedVector2Array([Vector2(-999, y0), Vector2(1999, y0), Vector2(1999, y1), Vector2(-999, y1)])):
			var cols := PackedColorArray()
			for q in part:
				cols.append(a.lerp(b, clampf((q.y - y0) / maxf(y1 - y0, 0.01), 0.0, 1.0)))
			c.draw_polygon(part, cols)


static func skin(c: CanvasItem, p: PackedVector2Array, what: String, col: Color, dice: RandomNumberGenerator) -> void:
	var box := Rect2(p[0], Vector2.ZERO)
	for q in p:
		box = box.expand(q)
	match what:
		"metal": _fill(c, p, [[0.0, shade(col, 1.25)], [0.3, col], [0.62, shade(col, 0.82)], [1.0, shade(col, 0.95)]])
		"chrome": _fill(c, p, [[0.0, Color(0.95, 0.96, 0.98)], [0.4, Color(0.62, 0.66, 0.70)], [0.5, Color(0.16, 0.17, 0.19)], [0.72, Color(0.55, 0.57, 0.60)], [1.0, Color(0.88, 0.89, 0.9)]])
		"paint": _fill(c, p, [[0.0, shade(col, 1.5)], [0.16, shade(col, 1.12)], [0.2, shade(col, 0.92)], [1.0, shade(col, 0.55)]])
		"screen": _fill(c, p, [[0.0, shade(col, 1.6)], [1.0, col]])
		_: _fill(c, p, [[0.0, shade(col, 1.45)], [0.12, shade(col, 1.12)], [1.0, shade(col, 0.72)]])
	match what:
		"wood":
			for i in roundi(box.size.y / 1.5):
				var y := box.position.y - 6.0 + (box.size.y + 12.0) * dice.randf()
				var wave := dice.randf_range(0.6, 4.0)
				var from := dice.randf() * 9.0
				var line := PackedVector2Array()
				for n in 41:
					var x := box.position.x + box.size.x * n / 40.0
					line.append(Vector2(x, y + sin(x * 0.021 + from) * wave + sin(x * 0.06 + from * 2.0) * 0.7))
				_clip(c, line, p, Color(shade(col, dice.randf_range(0.35, 0.7)) if i % 3 != 0 else shade(col, 1.5), dice.randf_range(0.2, 0.55)), dice.randf_range(0.4, 1.3))
		"metal":
			for i in roundi(box.size.y * 1.3):
				var y := box.position.y + box.size.y * dice.randf()
				var x := box.position.x + box.size.x * dice.randf_range(-0.3, 0.7)
				_clip(c, PackedVector2Array([Vector2(x, y), Vector2(x + box.size.x * dice.randf_range(0.2, 0.8), y)]), p, Color(1, 1, 1, 0.10) if i % 2 == 0 else Color(0, 0, 0, 0.10), 0.4)
		"turned":                      # engine-turned: overlapping polished rounds
			for y in ceili(box.size.y / 7.0):
				for x in ceili(box.size.x / 7.0):
					var mid := box.position + Vector2(x * 7.0 + (3.5 if y % 2 == 1 else 0.0), y * 7.0 + 3.5)
					if Geometry2D.is_point_in_polygon(mid, p) and box.grow(-4.0).has_point(mid):
						for a in 4:
							c.draw_arc(mid, 3.4, a * PI * 0.5, a * PI * 0.5 + 0.8, 5, Color(1, 1, 1, 0.22) if a % 2 == 0 else Color(0, 0, 0, 0.22), 2.6)
		"carbon":
			for y in ceili(box.size.y / 3.0):
				for x in ceili(box.size.x / 3.0):
					if (x + y) % 2 == 0:
						continue
					for part in Geometry2D.intersect_polygons(p, PackedVector2Array([box.position + Vector2(x, y) * 3.0, box.position + Vector2(x + 1, y) * 3.0, box.position + Vector2(x + 1, y + 1) * 3.0, box.position + Vector2(x, y + 1) * 3.0])):
						c.draw_colored_polygon(part, Color(1, 1, 1, 0.055))
		"plastic", "leather":
			for i in roundi(box.size.x * box.size.y / (70.0 if what == "plastic" else 26.0)):
				var q := box.position + box.size * Vector2(dice.randf(), dice.randf())
				if Geometry2D.is_point_in_polygon(q, p):
					c.draw_rect(Rect2(q, Vector2(0.7, 0.5)), Color(1, 1, 1, 0.05) if i % 2 == 0 else Color(0, 0, 0, 0.16))
	if what != "screen" and what != "flat":
		_edge(c, p, box)


## Light on the edges that look up, shadow on those that look down.
static func _edge(c: CanvasItem, p: PackedVector2Array, _box: Rect2) -> void:
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		if a.distance_to(b) < 0.02:
			continue
		var up := (b - a).normalized().x        # clockwise: to the right along the top
		c.draw_line(a, b, Color(1, 1, 1, 0.34 * up) if up > 0.0 else Color(0, 0, 0, 0.5 * -up), 0.9)


static func _clip(c: CanvasItem, line: PackedVector2Array, p: PackedVector2Array, col: Color, w: float) -> void:
	for part in Geometry2D.intersect_polyline_with_polygon(line, p):
		if part.size() > 1:
			c.draw_polyline(part, col, w)


## A ring that catches the light from the upper left.
static func ring(c: CanvasItem, at: Vector2, r: float, w: float, col: Color, shine: float) -> void:
	for i in 48:
		var a := TAU * i / 48.0
		var k := cos(a + PI * 0.75) * 0.5 + 0.5
		k = lerpf(1.0, pow(k, 2.0) * 1.5 + 0.28 + 0.3 * pow(maxf(cos(a - PI * 0.25), 0.0), 8.0), shine)
		c.draw_arc(at, r, a, a + TAU / 48.0 + 0.02, 3, shade(col, k), w)


## Seven-segment figures, `at` = the right end of their top. Returns how wide it was.
static func seven(c: CanvasItem, text: String, at: Vector2, h: float, on: Color, off: Color, lean: float = 0.1) -> float:
	var w := h * 0.52
	var gap := h * 0.24
	var t := h * 0.115
	var x := at.x
	for i in range(text.length() - 1, -1, -1):
		var ch := text[i]
		if ch in [".", ":"]:
			for y: float in ([0.96] if ch == "." else [0.3, 0.7]):
				c.draw_circle(Vector2(x + (1.0 - y) * h * lean - t * 0.2, at.y + h * y), t * 0.75, on)
			x -= gap * 0.9
			continue
		var bits := int(SEVEN.get(ch, 0))
		var o := Vector2(x - w, at.y)
		var m := h * 0.5
		var g := t * 0.35              # what is between two of them
		var all := [[Vector2(g, 0), Vector2(w - g, 0)], [Vector2(w, g), Vector2(w, m - g)], [Vector2(w, m + g), Vector2(w, h - g)], [Vector2(g, h), Vector2(w - g, h)], [Vector2(0, m + g), Vector2(0, h - g)], [Vector2(0, g), Vector2(0, m - g)], [Vector2(g, m), Vector2(w - g, m)]]
		for s in 7:
			var lit := bits >> s & 1 == 1
			if not lit and off.a <= 0.0:
				continue
			var a: Vector2 = all[s][0]
			var b: Vector2 = all[s][1]
			a.x += (h - a.y) * lean
			b.x += (h - b.y) * lean
			c.draw_line(o + a, o + b, on if lit else off, t, true)
		x -= w + gap
	return at.x - x - gap


static func text(c: CanvasItem, t: String, mid: Vector2, h: float, col: Color, line: float = 1.0) -> void:
	var x := mid.x - wide(t, h) * 0.5
	for ch in t.to_upper():
		for stroke: PackedVector2Array in VFont._strokes(ch):
			var pts := PackedVector2Array()
			for p in stroke:
				pts.append(Vector2(x + p.x * h * 0.145, mid.y - h * 0.5 + p.y * h / 6.0))
			if pts.size() > 1:
				c.draw_polyline(pts, col, line, true)
		x += h * 0.82


## The stroke font as text() draws it: no whole pixels in here.
static func wide(t: String, h: float) -> float:
	return maxf(t.length() * h * 0.82 - h * 0.24, 0.0)
