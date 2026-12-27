extends RefCounted
## What stands on a map, small or big: where we are, the others, police we can see, the job, marks and where they search.
## A mark: {kind, at: Vector2 (x, z), yaw, color, r}. Filled by src/view/lookout.gd, drawn by paint().

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const CREW := ["6ec8ff", "ffd166", "9be564", "ff8fab", "c9a0ff", "ff9f5a", "5fe0c0", "e8e8e8"]
const STAYS := ["goal", "pin", "cab"]     # those that wait at the edge when they are off the map


static func color_of(peer: int) -> Color:
	return Color(String(CREW[posmod(peer - 1, CREW.size())]))


## to: world (x, z) -> px on c. turn: how far the map is turned.
static func paint(c: CanvasItem, marks: Array, to: Callable, zoom: float, turn: float, rect: Rect2, k: float) -> void:
	for m: Dictionary in marks:
		if m.kind == "search":
			var p: Vector2 = to.call(m.at)
			var r := float(m.r) * zoom
			c.draw_circle(p, r, Color(Look.BLUE, 0.13))
			c.draw_arc(p, r, 0.0, TAU, 48, Color(Look.BLUE, 0.8), 1.5 * k)
	for m: Dictionary in marks:
		if m.kind == "search":
			continue
		var p: Vector2 = to.call(m.at)
		var inner := rect.grow(-8.0 * k)
		var off := not inner.has_point(p)
		if off and not m.kind in STAYS:
			continue
		if off:
			p = edge(inner, p)
		var col: Color = m.color
		match m.kind:
			"me", "mate":
				var r := (7.5 if m.kind == "me" else 6.0) * k
				var up := Vector2(-sin(float(m.yaw)), -cos(float(m.yaw))).rotated(turn)
				var side := up.orthogonal()
				var shape := PackedVector2Array([p + up * r, p - up * r * 0.75 + side * r * 0.72, p - up * r * 0.3, p - up * r * 0.75 - side * r * 0.72])
				c.draw_colored_polygon(shape, col)
				shape.append(shape[0])
				c.draw_polyline(shape, Color(0.02, 0.03, 0.03), 1.2 * k)
			"cop":
				c.draw_circle(p, 4.4 * k, Color(0.02, 0.03, 0.03))
				c.draw_circle(p, 3.2 * k, col)
			"cop_car":
				var up := Vector2(-sin(float(m.yaw)), -cos(float(m.yaw))).rotated(turn)
				var side := up.orthogonal()
				for q: Array in [[6.6, 4.2, Color(0.02, 0.03, 0.03)], [5.4, 3.0, col]]:
					c.draw_colored_polygon(PackedVector2Array([p + up * q[0] * k + side * q[1] * k, p + up * q[0] * k - side * q[1] * k, p - up * q[0] * k - side * q[1] * k, p - up * q[0] * k + side * q[1] * k]), q[2])
			"car":
				c.draw_rect(Rect2(p - Vector2(6.0, 3.6) * k, Vector2(12.0, 7.2) * k), Color(0.02, 0.03, 0.03))
				c.draw_rect(Rect2(p - Vector2(4.6, 2.2) * k, Vector2(9.2, 4.4) * k), col)
			"cab":                         # with its sign on the roof
				c.draw_rect(Rect2(p - Vector2(6.6, 4.4) * k, Vector2(13.2, 8.8) * k), Color(0.02, 0.03, 0.03))
				c.draw_rect(Rect2(p - Vector2(5.2, 3.0) * k, Vector2(10.4, 6.0) * k), col)
				c.draw_rect(Rect2(p - Vector2(1.2, 3.0) * k, Vector2(2.4, 6.0) * k), Color(0.02, 0.03, 0.03))
			"dock":                        # where a boat calls: a hull on water
				c.draw_circle(p, 6.4 * k, Color(0.02, 0.03, 0.03))
				c.draw_circle(p, 5.4 * k, col)
				c.draw_colored_polygon(PackedVector2Array([p + Vector2(-3.8, 0.2) * k, p + Vector2(3.8, 0.2) * k, p + Vector2(2.4, 2.8) * k, p + Vector2(-2.4, 2.8) * k]), Color(0.95, 0.95, 0.92))
				c.draw_rect(Rect2(p - Vector2(1.6, 2.6) * k, Vector2(3.2, 2.2) * k), Color(0.95, 0.95, 0.92))
			"shop":                        # an awning over a door
				c.draw_rect(Rect2(p - Vector2(6.4, 6.0) * k, Vector2(12.8, 12.0) * k), Color(0.02, 0.03, 0.03))
				c.draw_colored_polygon(PackedVector2Array([p + Vector2(-3.8, -4.6) * k, p + Vector2(3.8, -4.6) * k, p + Vector2(5.2, -0.6) * k, p + Vector2(-5.2, -0.6) * k]), col)
				c.draw_rect(Rect2(p + Vector2(-4.0, 0.6) * k, Vector2(8.0, 4.0) * k), col)
				c.draw_rect(Rect2(p + Vector2(-1.2, 1.4) * k, Vector2(2.4, 3.2) * k), Color(0.02, 0.03, 0.03))
			"trade":                       # a case with a strap round it
				c.draw_rect(Rect2(p - Vector2(5.8, 4.8) * k, Vector2(11.6, 9.6) * k), Color(0.02, 0.03, 0.03))
				c.draw_rect(Rect2(p - Vector2(4.6, 3.6) * k, Vector2(9.2, 7.2) * k), col)
				c.draw_rect(Rect2(p - Vector2(1.0, 3.6) * k, Vector2(2.0, 7.2) * k), Color(0.02, 0.03, 0.03))
			"boat":                        # pointed at both ends
				var up := Vector2(-sin(float(m.yaw)), -cos(float(m.yaw))).rotated(turn)
				var side := up.orthogonal()
				for q: Array in [[8.4, 4.0, Color(0.02, 0.03, 0.03)], [6.8, 2.7, col]]:
					var a: Vector2 = up * float(q[0]) * k
					var b: Vector2 = side * float(q[1]) * k
					c.draw_colored_polygon(PackedVector2Array([p + a, p + a * 0.45 + b, p - a * 0.45 + b, p - a, p - a * 0.45 - b, p + a * 0.45 - b]), q[2])
			"race":                        # a checkered flag
				c.draw_circle(p, 7.4 * k, Color(0.02, 0.03, 0.03))
				c.draw_circle(p, 6.4 * k, col)
				for i in 9:
					if i % 2 == 0:
						c.draw_rect(Rect2(p + Vector2(i % 3 - 1.5, i / 3 - 1.5) * 2.7 * k, Vector2(2.7, 2.7) * k), Color(0.02, 0.03, 0.03))
			"gas":                         # a pump, or a charger
				c.draw_rect(Rect2(p - Vector2(4.8, 6.2) * k, Vector2(9.6, 12.4) * k), Color(0.02, 0.03, 0.03))
				c.draw_rect(Rect2(p - Vector2(3.4, 4.8) * k, Vector2(6.8, 9.6) * k), col)
				c.draw_rect(Rect2(p - Vector2(2.0, 3.4) * k, Vector2(4.0, 3.0) * k), Color(0.02, 0.03, 0.03))
			"goal":
				var r := 6.0 * k
				var d := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
				c.draw_colored_polygon(d, col)
				d.append(d[0])
				c.draw_polyline(d, Color(0.02, 0.03, 0.03), 1.3 * k)
			"pin":
				c.draw_circle(p, 5.6 * k, Color(0.02, 0.03, 0.03))
				c.draw_arc(p, 4.0 * k, 0.0, TAU, 16, col, 2.0 * k)
				c.draw_circle(p, 1.4 * k, col)


## Where the line from the middle to p leaves the rect.
static func edge(r: Rect2, p: Vector2) -> Vector2:
	var mid := r.get_center()
	var d := p - mid
	var s := INF
	if absf(d.x) > 0.001:
		s = minf(s, r.size.x * 0.5 / absf(d.x))
	if absf(d.y) > 0.001:
		s = minf(s, r.size.y * 0.5 / absf(d.y))
	return mid + d * minf(s, 1.0)


## "MON 8:14 AM"
static func clock(game_s: float) -> String:
	var m := int(game_s / 60.0)
	var h := m / 60 % 24
	return "%s %d:%02d %s" % [Clock.DAY_NAMES[m / 1440 % 7], 12 if h % 12 == 0 else h % 12, m % 60, "AM" if h < 12 else "PM"]
