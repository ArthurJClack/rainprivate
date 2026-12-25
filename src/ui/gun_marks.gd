extends RefCounted
## The symbols of the gunsmith (src/ui/smithy.gd), drawn with lines: one for each place on a gun, each number and each
## ready-made kit, and the rounds and triggers, which have no shape of their own on the gun. All on a field of 28 by 28.

const Look := preload("res://src/ui/look.gd")
const TALL := 1.5                  # the font's size for a capital as high as h


static func draw(c: CanvasItem, what: String, r: Rect2, ink: Color) -> void:
	var u := r.size.x / 28.0
	var o := r.position
	var w := 2.0 * u
	var line := func(a: Array) -> void:
		var p := PackedVector2Array()
		for i in range(0, a.size(), 2):
			p.append(o + Vector2(float(a[i]), float(a[i + 1])) * u)
		c.draw_polyline(p, ink, w, true)
	var box := func(x: float, y: float, dx: float, dy: float) -> void:
		c.draw_rect(Rect2(o + Vector2(x, y) * u, Vector2(dx, dy) * u), ink)
	var ring := func(x: float, y: float, rad: float) -> void:
		c.draw_arc(o + Vector2(x, y) * u, rad * u, 0.0, TAU, 28, ink, w, true)
	var spot := func(x: float, y: float, rad: float) -> void:
		c.draw_circle(o + Vector2(x, y) * u, rad * u, ink)
	match what:
		"sight":
			ring.call(14, 12, 8.5)
			spot.call(14, 12, 1.8)
			box.call(9, 22, 10, 3)
		"front":
			line.call([14, 7, 14, 21])
			line.call([7, 21, 7, 9])
			line.call([21, 21, 21, 9])
			box.call(5, 21, 18, 3)
		"muzzle":
			line.call([3, 14, 9, 14])
			c.draw_rect(Rect2(o + Vector2(9, 9) * u, Vector2(14, 10) * u), ink, false, w)
			for x: float in [13.0, 16.0, 19.0]:
				line.call([x, 11, x, 17])
		"barrel":
			box.call(2, 9, 6, 10)
			box.call(8, 12, 18, 4)
		"under":
			box.call(3, 7, 22, 4)
			line.call([11, 11, 10, 23, 16, 23, 17, 11])
		"side":
			line.call([4, 11, 10, 11, 13, 8, 13, 20, 10, 17, 4, 17, 4, 11])
			line.call([17, 14, 25, 14])
			line.call([17, 10, 23, 6])
			line.call([17, 18, 23, 22])
		"stock":
			line.call([25, 9, 12, 9, 4, 7, 4, 22, 9, 22, 15, 15, 25, 14])
		"mag":
			line.call([9, 4, 18, 4, 18, 12, 22, 23, 13, 25, 9, 13, 9, 4])
			line.call([10, 14, 18, 12])
		"trigger":
			line.call([4, 8, 24, 8, 24, 16, 20, 21, 10, 21, 5, 16, 4, 8])
			line.call([15, 8, 14, 13, 16, 17])
		"load":
			_round(c, o + Vector2(14, 14) * u, 22.0 * u, ink, ink, "fmj")
		"zero":
			ring.call(14, 14, 10)
			ring.call(14, 14, 5)
			line.call([14, 1, 14, 9])
			line.call([14, 19, 14, 27])
			line.call([1, 14, 9, 14])
			line.call([19, 14, 27, 14])
		"none":
			ring.call(14, 14, 10)
			line.call([7, 21, 21, 7])
		"kit_own":
			c.draw_arc(o + Vector2(14, 14) * u, 9.0 * u, -PI * 0.35, PI * 1.35, 24, ink, w, true)
			c.draw_colored_polygon(PackedVector2Array([o + Vector2(15, 1) * u, o + Vector2(24, 5) * u, o + Vector2(16, 11) * u]), ink)
		"kit_close":                       # a doorway
			line.call([4, 25, 4, 4, 24, 4, 24, 25])
			line.call([4, 4, 14, 8, 14, 25, 4, 25])
			spot.call(11, 17, 1.4)
		"kit_far":
			line.call([2, 24, 10, 9, 15, 18, 19, 12, 26, 24, 2, 24])
			spot.call(21, 6, 2.6)
		"kit_quiet", "loud":
			c.draw_colored_polygon(PackedVector2Array([o + Vector2(3, 11) * u, o + Vector2(8, 11) * u, o + Vector2(14, 5) * u, o + Vector2(14, 23) * u, o + Vector2(8, 17) * u, o + Vector2(3, 17) * u]), ink)
			if what == "loud":
				c.draw_arc(o + Vector2(14, 14) * u, 5.0 * u, -0.8, 0.8, 10, ink, w, true)
				c.draw_arc(o + Vector2(14, 14) * u, 10.0 * u, -0.8, 0.8, 14, ink, w, true)
			else:
				line.call([18, 10, 25, 18])
				line.call([25, 10, 18, 18])
		"recoil":
			line.call([6, 14, 14, 5, 22, 14])
			line.call([6, 23, 14, 14, 22, 23])
		"steady":
			for s: float in [-1.0, 1.0]:
				line.call([14 + s * 4, 14, 14 + s * 11, 14])
				line.call([14, 14 + s * 4, 14, 14 + s * 11])
			spot.call(14, 14, 1.6)
		"quick":
			ring.call(14, 15, 9.5)
			line.call([14, 9, 14, 15, 19, 17])
			line.call([11, 2, 17, 2])
		"speed":
			line.call([2, 9, 13, 9])
			line.call([5, 14, 24, 14])
			line.call([18, 8, 25, 14, 18, 20])
			line.call([2, 19, 13, 19])
		"gun":
			line.call([3, 9, 25, 9])
			line.call([3, 12, 20, 12, 20, 9])
			line.call([7, 12, 5, 21, 10, 21, 12, 12])
			line.call([12, 17, 16, 17, 16, 12])
		"vest":
			line.call([6, 4, 10, 4, 11, 9, 17, 9, 18, 4, 22, 4, 22, 12, 24, 15, 24, 25, 4, 25, 4, 15, 6, 12, 6, 4])
			line.call([4, 18, 24, 18])
		"plate_front", "plate_back":
			line.call([9, 3, 19, 3, 24, 9, 24, 25, 4, 25, 4, 9, 9, 3])
			if what == "plate_front":
				spot.call(14, 15, 3.0)
			else:
				line.call([14, 9, 14, 21])
				line.call([11, 12, 17, 12])
				line.call([11, 17, 17, 17])
		"plate_side":
			line.call([4, 7, 11, 7, 11, 21, 4, 21, 4, 7])
			line.call([17, 7, 24, 7, 24, 21, 17, 21, 17, 7])
		"check":
			line.call([4, 15, 11, 22, 24, 6])
		"shield":
			line.call([14, 3, 24, 7, 23, 16, 14, 25, 5, 16, 4, 7, 14, 3])
		"last":
			line.call([5, 4, 23, 4, 23, 24, 5, 24, 5, 4])
			line.call([12, 4, 15, 11, 11, 16, 16, 24])
		"weight":
			ring.call(14, 7, 3.5)
			c.draw_colored_polygon(PackedVector2Array([o + Vector2(8, 11) * u, o + Vector2(20, 11) * u, o + Vector2(24, 25) * u, o + Vector2(4, 25) * u]), ink)


## A part that isn't seen on the gun.
static func part(c: CanvasItem, id: String, p: Dictionary, r: Rect2, ink: Color) -> void:
	var h := r.size.y
	var mid := r.get_center()
	if String(p.slot) == "trigger":
		draw(c, "trigger", Rect2(mid - Vector2(h, h) * 0.42, Vector2(h, h) * 0.84), ink)
		var n := 0 if id == "trig_std" else 1 if id == "trig_light" else 2
		for i in n:
			c.draw_circle(mid + Vector2(h * 0.55 + i * h * 0.18, h * 0.3), h * 0.06, ink)
		return
	var t: Array = p.get("tint", [])
	var tip := Color(float(t[0]), float(t[1]), float(t[2])).linear_to_srgb() if t.size() == 3 else Color(0.72, 0.45, 0.25)
	_round(c, mid, h * 0.86, Color(ink, ink.a), Color(tip, ink.a), id)


## A cartridge standing up, by its bullet: round, hollow, pointed, long; a shell for what a shotgun eats.
static func _round(c: CanvasItem, mid: Vector2, h: float, brass: Color, tip: Color, id: String) -> void:
	var w := h * 0.34
	var x := mid.x - w * 0.5
	var y := mid.y - h * 0.5
	if id in ["buck", "slug", "bird"]:
		c.draw_rect(Rect2(x - w * 0.15, y + h * 0.02, w * 1.3, h * 0.68), tip)
		c.draw_rect(Rect2(x - w * 0.15, y + h * 0.72, w * 1.3, h * 0.22), brass)
		c.draw_rect(Rect2(x - w * 0.27, y + h * 0.94, w * 1.54, h * 0.06), brass)
		var many := {"buck": [[-0.3, 0.2], [0.3, 0.2], [-0.3, 0.42], [0.3, 0.42]], "slug": [[0.0, 0.3]], "bird": [[-0.35, 0.12], [0.0, 0.12], [0.35, 0.12], [-0.35, 0.28], [0.0, 0.28], [0.35, 0.28], [-0.35, 0.44], [0.0, 0.44], [0.35, 0.44]]}
		for q: Array in many[id]:
			c.draw_circle(Vector2(mid.x + float(q[0]) * w, y + h * float(q[1])), w * {"buck": 0.2, "slug": 0.42, "bird": 0.1}[id], Color(1, 1, 1, 0.85 * tip.a))
		return
	c.draw_rect(Rect2(x, y + h * 0.44, w, h * 0.46), brass)
	c.draw_rect(Rect2(x - w * 0.08, y + h * 0.93, w * 1.16, h * 0.07), brass)
	var top := 0.0 if id in ["match", "subsonic", "armor_piercing"] else 0.10
	var p := PackedVector2Array([Vector2(x + w * 0.06, y + h * 0.42)])
	for i in 9:
		var a := i / 8.0
		var out := sqrt(maxf(1.0 - pow(absf(a * 2.0 - 1.0), 2.2 if id != "match" and id != "armor_piercing" else 1.25), 0.0))
		p.append(Vector2(x + w * (0.06 + 0.88 * a), y + h * lerpf(0.34, top, out)))
	p.append(Vector2(x + w * 0.94, y + h * 0.42))
	c.draw_colored_polygon(p, tip)
	if id == "hollow":
		c.draw_circle(Vector2(mid.x, y + h * 0.12), w * 0.2, Color(0.02, 0.03, 0.03, tip.a))
	elif id == "armor_piercing":
		c.draw_line(Vector2(mid.x, y + h * 0.1), Vector2(mid.x, y + h * 0.38), Color(1, 1, 1, tip.a), w * 0.16)


# --------------------------------------------------------------------------------------------- words and button caps


## p: the top left corner of a capital h high.
static func text(c: CanvasItem, p: Vector2, t: String, h: float, col: Color) -> void:
	c.draw_string(Look.FONT, p + Vector2(0, h * 1.02), t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * TALL), col)


static func wide(t: String, h: float) -> float:
	return Look.wide(t, h * TALL)


## Behind the letter of a button.
static func cap(c: CanvasItem, box: Rect2, k: float, a: float) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(Look.INK, a)
	s.set_corner_radius_all(int(4.0 * k))
	c.draw_style_box(s, box)
