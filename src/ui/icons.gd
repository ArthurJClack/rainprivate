extends RefCounted
## The symbols on screen, from data/icons.json. One size of box for all of them, one color, and a soft dark edge so they
## read on a bright sky. docs/systems/hud.md

const TABLE := "res://data/icons.json"
const EDGE := Color(0.0, 0.0, 0.0, 0.42)
const CUT := Color(0.05, 0.06, 0.065)

static var rows: Dictionary = {}


static func prepare() -> void:
	if not rows.is_empty():
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	d.erase("_schema")
	for name_: String in d:
		var list: Array = []
		for p: Array in d[name_]:
			var kind := String(p[0])
			var cut := kind.begins_with("n")
			kind = "f" if kind == "n" else kind.trim_prefix("n")
			var n := PackedFloat32Array(p.slice(1))
			var pts := PackedVector2Array()
			if kind in ["f", "l"]:
				for i in range(0, n.size() - 1, 2):
					pts.append(Vector2(n[i], n[i + 1]) * 0.1)
			list.append([kind, cut, pts, n])
		rows[name_] = list


static func has(name_: String) -> bool:
	prepare()
	return rows.has(name_)


## at: the middle. r: half its height, px.
static func draw(c: CanvasItem, name_: String, at: Vector2, r: float, col: Color, edge := true) -> void:
	prepare()
	if not rows.has(name_) or col.a <= 0.004:
		return
	if edge:
		_paint(c, rows[name_], at + Vector2(0, maxf(1.0, r * 0.08)), r, Color(EDGE, EDGE.a * col.a), true)
	_paint(c, rows[name_], at, r, col, false)


## An icon with a ring round it that is as full as `fill` (0 .. 1), or without the ring below 0.
static func ring(c: CanvasItem, name_: String, at: Vector2, r: float, col: Color, fill: float, back := Color(0.0, 0.0, 0.0, 0.42)) -> void:
	c.draw_circle(at, r, Color(back, back.a * col.a), true, -1.0, true)
	if fill >= 0.0:
		var w := maxf(1.5, r * 0.17)
		c.draw_arc(at, r - w * 0.5, 0.0, TAU, 40, Color(1, 1, 1, 0.16 * col.a), w, true)
		if fill > 0.004:
			c.draw_arc(at, r - w * 0.5, -PI * 0.5, -PI * 0.5 + TAU * minf(fill, 1.0), 40, col, w, true)
	draw(c, name_, at, r * 0.52, col, false)


static func _paint(c: CanvasItem, list: Array, at: Vector2, r: float, col: Color, shade: bool) -> void:
	var u := r * 0.1
	var line := maxf(1.2, r * 0.2) + (maxf(1.5, r * 0.16) if shade else 0.0)
	for p: Array in list:
		var cut: bool = p[1]
		if cut and shade:
			continue
		var ink := Color(CUT, col.a) if cut else col
		var n: PackedFloat32Array = p[3]
		match String(p[0]):
			"f", "l":
				var pts := PackedVector2Array()
				for q: Vector2 in p[2]:
					pts.append(at + q * r)
				if p[0] == "f":
					c.draw_colored_polygon(pts, ink)
					pts.append(pts[0])
					c.draw_polyline(pts, ink, maxf(1.5, r * 0.16) if shade else 1.0, true)
				else:
					c.draw_polyline(pts, ink, line * (0.75 if cut else 1.0), true)
			"d": c.draw_circle(at + Vector2(n[0], n[1]) * u, n[2] * u + (r * 0.08 if shade else 0.0), ink, true, -1.0, true)
			"o": c.draw_circle(at + Vector2(n[0], n[1]) * u, n[2] * u, ink, false, line, true)
			"a": c.draw_arc(at + Vector2(n[0], n[1]) * u, n[2] * u, deg_to_rad(n[3]), deg_to_rad(n[4]), 20, ink, line, true)
