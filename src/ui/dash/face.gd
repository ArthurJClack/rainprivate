extends Control
## One dash out of data/dashes.json, drawn in its own units (set `scale`). Two of these make one: with `moves` off it draws
## what stands still, once, and with it on the needles, figures and lamps over that. src/ui/dash/dash.gd puts them together.

const Paint := preload("res://src/ui/dash/paint.gd")
const Icons := preload("res://src/ui/dash/icons.gd")
const PATH := "res://data/dashes.json"
const LAMP := {"left": "3ddc5a", "right": "3ddc5a", "low": "3ddc5a", "high": "4b8dff", "handbrake": "ff3b2a", "engine": "ffae1f", "oil": "ff3b2a", "battery": "ff3b2a", "temp": "ff3b2a", "fuel": "ffae1f",
	"charge": "ffae1f", "trunk": "ff3b2a", "flat": "ffae1f", "lock": "ff3b2a", "slip": "ffae1f", "siren": "ff3b2a", "beacon": "4b8dff", "cold": "9fd8ff", "gearbox": "ffae1f", "trailer": "3ddc5a", "bilge": "ff3b2a"}
const ICON := {"fuel": "fuel", "temp": "temp", "oil": "oil", "volts": "battery", "charge": "charge"}
const RED := Color(0.95, 0.12, 0.06)
const DIM := 0.4                   # what is left of daylight on it at night

static var _rows: Dictionary = {}
var moves := false
var design: Dictionary = {}
var paint := Color(0.3, 0.3, 0.3)
var lit := false                   # its own lights are on
var dark := false                  # it is dark out
var red := 6500.0                  # where this engine's red starts
var gears := 5
var auto := false
var broken := 0                    # 0, 1 cracked, 2 worse
var seed_ := 1
var shown: Dictionary = {}         # moves: what the needles stand at
var lamps: Dictionary = {}
var on := true


static func rows() -> Dictionary:
	if _rows.is_empty():
		_rows = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_rows.erase("_schema")
	return _rows


func _init(p_moves: bool = false) -> void:
	moves = p_moves
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func wide() -> Vector2:
	return Vector2(float(design.size[0]), float(design.size[1])) if design.has("size") else Vector2.ZERO


## A color from the file: "paint" is the car's own.
func tint(p: Dictionary, key: String, other: String = "") -> Color:
	var s := String(p.get(key, design.get(key, other)))
	return paint if s == "paint" else Color(s if s != "" else "e8e8e0")


## Something printed on it: shines in the dash's own color when that is lit.
func ink(c: Color) -> Color:
	if lit:
		return c.lerp(Color(String(design.get("glow", "ffffff"))), float(design.get("glows", 0.8)))
	return Paint.shade(c, DIM) if dark else c


func stuff(c: Color) -> Color:
	return Paint.shade(c, DIM if dark else 1.0)


## Something that shines by itself: screens and figures on them.
func light(c: Color) -> Color:
	return c if on or not moves else Color(c, 0.0)


static func _vec(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func _draw() -> void:
	if design.is_empty():
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	for p: Dictionary in design.parts:
		var f := StringName("_" + String(p.k))
		callv(f, [p, dice])
	if broken > 0 and not moves:
		_cracks()


# --------------------------------------------------------------------------------------------------------- what stands still
func _panel(p: Dictionary, dice: RandomNumberGenerator) -> void:
	if moves:
		return
	var r := Rect2(_vec(p.at), _vec(p.size))
	var q: Variant = p.get("r", 4.0)
	var shape := Paint.plate(r, q if q is Array else [q, q, q, q], float(p.get("arch", 0.0)), float(p.get("slant", 0.0)))
	var skin := String(p.get("skin", "plastic"))
	var c := tint(p, "c", "1b1c1f")
	Paint.skin(self, shape, skin, c if skin == "screen" else stuff(c), dice)
	if dark and skin == "chrome":
		draw_colored_polygon(shape, Color(0, 0, 0, 0.55))
	if p.has("edge"):
		shape.append(shape[0])
		var e := tint(p, "edge")
		draw_polyline(shape, ink(e) if bool(p.get("lights", false)) else stuff(e), float(p.get("w", 1.2)), true)


func _line(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	if not moves:
		var pts := PackedVector2Array()
		for q: Array in p.at:
			pts.append(_vec(q))
		var c := tint(p, "c")
		draw_polyline(pts, ink(c) if bool(p.get("lights", false)) else stuff(c), float(p.get("w", 1.0)), true)


func _label(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	if not moves:
		Paint.text(self, String(p.text), _vec(p.at), float(p.get("h", 6.0)), ink(tint(p, "c", String(design.get("ink", "e8e8e0")))), float(p.get("w", 0.9)))


func _icon(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	if not moves:
		Icons.draw(self, String(p.what), _vec(p.at), float(p.get("s", 5.0)), ink(tint(p, "c", String(design.get("ink", "e8e8e0")))))


func _screws(p: Dictionary, dice: RandomNumberGenerator) -> void:
	if moves:
		return
	for a: Array in p.at:
		var at := _vec(a)
		var r := float(p.get("r", 2.4))
		draw_circle(at + Vector2(0.4, 0.6), r + 0.6, Color(0, 0, 0, 0.5))
		draw_circle(at, r, stuff(tint(p, "c", "9a9c9f")))
		var d := Vector2.from_angle(dice.randf() * PI) * r * 0.8
		draw_line(at - d, at + d, Color(0, 0, 0, 0.75), 0.8)
		if bool(p.get("cross", true)):
			draw_line(at - d.orthogonal(), at + d.orthogonal(), Color(0, 0, 0, 0.75), 0.8)


func _vent(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	if moves:
		return
	var r := Rect2(_vec(p.at), _vec(p.size))
	draw_colored_polygon(Paint.plate(r, [3, 3, 3, 3]), Color(0.01, 0.01, 0.012))
	var n := int(p.get("n", 5))
	for i in n:
		var y := r.position.y + r.size.y * (i + 0.5) / n
		draw_line(Vector2(r.position.x + 2, y), Vector2(r.end.x - 2, y), stuff(Color(0.20, 0.205, 0.215)), r.size.y / n * 0.42)
		draw_line(Vector2(r.position.x + 2, y - r.size.y / n * 0.2), Vector2(r.end.x - 2, y - r.size.y / n * 0.2), stuff(Color(0.36, 0.37, 0.38)), 0.5)


func _knob(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	if moves:
		return
	var at := _vec(p.at)
	var r := float(p.get("r", 7.0))
	var c := stuff(tint(p, "c", "26272a"))
	draw_circle(at + Vector2(0.6, 1.2), r + 0.8, Color(0, 0, 0, 0.5))
	draw_circle(at, r, Paint.shade(c, 0.7))
	for i in 16:
		draw_line(at + Vector2.from_angle(i * TAU / 16.0) * r * 0.82, at + Vector2.from_angle(i * TAU / 16.0) * r, Color(0, 0, 0, 0.5), 0.8)
	draw_circle(at, r * 0.74, Paint.shade(c, 1.2))
	var d := Vector2.UP.rotated(deg_to_rad(float(p.get("turn", 0.0))))
	draw_line(at + d * r * 0.2, at + d * r * 0.72, ink(Color(0.95, 0.95, 0.92)), 1.3, true)


## Rocker switches: [symbol or "" ...]; the one whose lamp is lit is pressed in and shines.
func _rockers(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	var at := _vec(p.at)
	var s := _vec(p.size)
	var list: Array = p.list
	for i in list.size():
		var r := Rect2(at + (Vector2(0, i * (s.y + 2.0)) if bool(p.get("down", false)) else Vector2(i * (s.x + 2.0), 0)), s)
		var what := String(list[i])
		var is_on := lamps.has(what)
		if not moves:
			draw_colored_polygon(Paint.plate(r.grow(0.9), [1.8, 1.8, 1.8, 1.8]), Color(0, 0, 0, 0.75))
			var c := stuff(tint(p, "c", "2b2c30"))
			draw_rect(Rect2(r.position, Vector2(s.x, s.y * 0.5)), Paint.shade(c, 1.35))
			draw_rect(Rect2(r.position + Vector2(0, s.y * 0.5), Vector2(s.x, s.y * 0.5)), Paint.shade(c, 0.75))
			if what != "":
				Icons.draw(self, what, r.get_center(), minf(s.x, s.y) * 0.27, ink(Color(0.85, 0.86, 0.84)))
		elif is_on and what != "" and on:
			var c := Color(String(LAMP.get(what, "ffae1f")))
			draw_rect(r, Color(c, 0.28))
			Icons.draw(self, what, r.get_center(), minf(s.x, s.y) * 0.27, c)


# ------------------------------------------------------------------------------------------------------------------- gauges
static func share(p: Dictionary, x: float) -> float:
	var from := float(p.get("min", 0.0))
	return clampf((x - from) / maxf(float(p.get("max", 1.0)) - from, 0.001), 0.0, 1.0)


func _dial(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	var at := _vec(p.at)
	var r := float(p.r)
	var span: Array = p.get("a", [-125, 125])
	var a0 := deg_to_rad(float(span[0]))
	var a1 := deg_to_rad(float(span[1]))
	var of := String(p.of)
	if moves:
		var u := share(p, float(shown.get(of, 0.0)))
		var d := Vector2.UP.rotated(lerpf(a0, a1, u))
		var o := d.orthogonal()
		var hub := _vec(p.get("hub", [0, 0])) + at
		var long := r * float(p.get("reach", 0.86))
		var w := maxf(r * 0.045, 0.8) * float(p.get("nw", 1.0))
		var c := tint(p, "needle", "ff5a1f")
		c = c if lit or not dark else Paint.shade(c, 0.55)
		var tail := r * 0.2
		var shape := PackedVector2Array([hub + d * long + o * w * 0.35, hub + d * long - o * w * 0.35, hub - d * tail - o * w, hub - d * tail + o * w])
		draw_colored_polygon(Transform2D(0.0, Vector2(r * 0.03, r * 0.05)) * shape, Color(0, 0, 0, 0.4))
		draw_colored_polygon(shape, c)
		draw_line(hub - d * tail, hub + d * long, c, w * 0.9, true)
		var cap := tint(p, "cap", "17181a")
		draw_circle(hub, maxf(r * 0.13, 1.8), stuff(cap), true, -1.0, true)
		draw_arc(hub, maxf(r * 0.13, 1.8), PI * 0.9, PI * 1.7, 8, Color(1, 1, 1, 0.25), 0.6, true)
		return
	var face := tint(p, "face", "0c0d0f")
	var rim := String(p.get("rim", "black"))
	var rw := float(p.get("rw", r * 0.09))
	if rim != "none":
		draw_circle(at + Vector2(0.5, 1.4), r + rw + 0.8, Color(0, 0, 0, 0.45))
		var rc: Color = {"chrome": Color(0.74, 0.76, 0.79), "black": Color(0.09, 0.092, 0.1), "gold": Color(0.75, 0.58, 0.30), "paint": paint}.get(rim, Color(0.3, 0.3, 0.32))
		Paint.ring(self, at, r + rw * 0.5, rw, stuff(rc), 1.0 if rim != "black" else 0.55)
	if face.a > 0.0:
		draw_circle(at, r, stuff(face) if not lit or face.get_luminance() < 0.3 else stuff(face).lerp(Color(String(design.get("glow", "ffffff"))), 0.5))
	if rim != "none":
		draw_arc(at, r - 0.6, PI, TAU, 32, Color(0, 0, 0, 0.45), 1.4)      # what the rim throws on it
	var ic := ink(tint(p, "ink", "e8e8e0"))
	if bool(p.get("dark_ink", false)):
		ic = stuff(tint(p, "ink"))
	var top := float(p.get("max", 1.0))
	var by := float(p.get("by", 0.5))
	var from := float(p.get("min", 0.0))
	var sub := int(p.get("sub", 2))
	var n := roundi((top - from) / by) * sub
	var warm := red if of == "revs" else float(p.get("red", INF))
	var low := float(p.get("low", -INF))
	var h := float(p.get("h", r * 0.2))
	var thick := maxf(r * 0.022, 0.6)
	for i in n + 1:
		var x := from + by * i / sub
		var d := Vector2.UP.rotated(lerpf(a0, a1, share(p, x)))
		var big := i % sub == 0
		var hot := x >= warm - 1.0 if of == "revs" else x >= warm - 0.001 or x <= low + 0.001
		draw_line(at + d * r * (0.80 if big else 0.87), at + d * r * 0.94, RED if hot else ic, thick * (1.6 if big else 0.9), true)
		if big and bool(p.get("figures", true)):
			Paint.text(self, str(roundi(x / float(p.get("num", 1.0)))), at + d * r * (0.62 if r > 24 else 0.56), h, RED if hot else ic, maxf(h * 0.13, 0.6))
	if of == "revs" and warm < top:
		draw_arc(at, r * 0.955, lerpf(a0, a1, share(p, warm)) - PI * 0.5, a1 - PI * 0.5, 20, RED, maxf(r * 0.05, 1.0), true)
	if ICON.has(of):
		var where := _vec(p.get("icon", [0, r * 0.42]))
		Icons.draw(self, ICON[of], at + where, maxf(r * 0.2, 2.6), ic)
	elif p.has("text"):
		Paint.text(self, String(p.text), at + _vec(p.get("where", [0, r * 0.42])), float(p.get("th", r * 0.12)), Color(ic, 0.8), maxf(r * 0.014, 0.5))


## A scale with a needle that slides: `at` its left end, `size` how long and high it is.
func _strip(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	var at := _vec(p.at)
	var s := _vec(p.size)
	if moves:
		var x := at.x + s.x * share(p, float(shown.get(String(p.of), 0.0)))
		var c := tint(p, "needle", "ff5a1f")
		c = c if lit or not dark else Paint.shade(c, 0.55)
		draw_line(Vector2(x + 0.7, at.y - 1), Vector2(x + 0.7, at.y + s.y), Color(0, 0, 0, 0.5), 2.0)
		draw_line(Vector2(x, at.y - 1), Vector2(x, at.y + s.y), c, 1.8, true)
		return
	var ic := ink(tint(p, "ink", "e8e8e0"))
	var sub := int(p.get("sub", 2))
	var by := float(p.get("by", 0.5))
	var n := roundi(float(p.get("max", 1.0)) / by) * sub
	for i in n + 1:
		var x := at.x + s.x * i / n
		var big := i % sub == 0
		var hot := String(p.of) == "revs" and by * i / sub >= red - 1.0
		draw_line(Vector2(x, at.y + s.y * (0.5 if big else 0.72)), Vector2(x, at.y + s.y), RED if hot else ic, 1.1 if big else 0.7, true)
		if big and bool(p.get("figures", true)):
			Paint.text(self, str(roundi(by * i / sub / float(p.get("num", 1.0)))), Vector2(x, at.y + s.y * 0.2), float(p.get("h", s.y * 0.36)), ic, 0.9)
	draw_line(at + Vector2(0, s.y), at + s, ic, 0.8, true)
	if ICON.has(String(p.of)):
		Icons.draw(self, ICON[String(p.of)], at + Vector2(-8, s.y * 0.6), 4.0, ic)


## Cells that light up one after the other, in a row or round a curve ({"at": middle, "r", "a": [from, to]}).
func _cells(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	var n := int(p.get("n", 20))
	var of := String(p.of)
	var u := share(p, float(shown.get(of, 0.0)))
	var c := tint(p, "c", "7dff9a")
	var from_middle := bool(p.get("middle", false))       # power: from zero out to either side
	var zero := share(p, 0.0)
	for i in n:
		var k := (i + 0.5) / n
		var is_on := k <= u if not from_middle else (k > zero and k <= u or k < zero and k >= u)
		if moves and (not is_on or not on):
			continue
		var x := float(p.get("min", 0.0)) + k * (float(p.get("max", 1.0)) - float(p.get("min", 0.0)))
		var hot := of == "revs" and x >= red or p.has("low") and u <= float(p.low) or x >= float(p.get("red", INF))
		var col := Color(1.0, 0.25, 0.15) if hot else (Color(String(p.back)) if p.has("back") and x < 0.0 else c)
		if not moves:
			col = Color(col, float(p.get("ghost", 0.13)))
		if p.has("r"):
			var a: Array = p.a
			var a0 := deg_to_rad(lerpf(float(a[0]), float(a[1]), float(i) / n)) - PI * 0.5
			var a1 := deg_to_rad(lerpf(float(a[0]), float(a[1]), (i + float(p.get("fill", 0.75))) / n)) - PI * 0.5
			draw_arc(_vec(p.at), float(p.r), a0, a1, 6, col, float(p.get("w", 5.0)), true)
		else:
			var s := _vec(p.size)
			var at := _vec(p.at)
			var w := s.x / n
			var grow := float(p.get("rise", 0.0)) * (1.0 - k)      # lower at the start
			if bool(p.get("up", false)):
				draw_rect(Rect2(at.x, at.y + s.y - (i + 1) * s.y / n, s.x, s.y / n * float(p.get("fill", 0.75))), col)
			else:
				draw_rect(Rect2(at.x + i * w, at.y + s.y * grow, w * float(p.get("fill", 0.75)), s.y * (1.0 - grow)), col)
	if not moves and ICON.has(of) and p.has("icon"):
		Icons.draw(self, ICON[of], _vec(p.icon), float(p.get("is", 4.5)), ink(c) if not bool(p.get("own", true)) else c)


## The lamps of a race car's tach: they light toward the red, and all blink there.
func _shift(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	var n := int(p.get("n", 7))
	var at := _vec(p.at)
	var u := float(shown.get("revs", 0.0)) / maxf(red, 1.0)
	for i in n:
		var c := Color("37e05a") if i < n * 0.45 else (Color("ffc21f") if i < n * 0.75 else Color("ff2a1a"))
		var q := at + Vector2((i - (n - 1) * 0.5) * float(p.get("gap", 9.0)), 0)
		var r := float(p.get("r", 3.0))
		if not moves:
			draw_circle(q, r + 0.9, Color(0, 0, 0, 0.8))
			draw_circle(q, r, Paint.shade(c, 0.16))
		elif on and u > lerpf(0.7, 0.985, float(i) / maxf(n - 1, 1)) and (u < 0.985 or fmod(Time.get_ticks_msec() / 1000.0, 0.12) < 0.07):
			draw_circle(q, r * 2.2, Color(c, 0.22))
			draw_circle(q, r, c)


# ------------------------------------------------------------------------------------------------------------------ figures
## Text of a reading: speed, revs, gear, odo, trip, clock, range, pct.
func said(of: String) -> String:
	var x: Variant = shown.get(of, 0.0)
	match of:
		"gear": return String(x) if x is String else ""
		"clock":
			var m := int(float(x) / 60.0)
			var h := m / 60 % 12
			return "%d:%02d" % [12 if h == 0 else h, m % 60]
		"trip": return "%.1f" % fmod(float(x), 1000.0)
		"revs": return str(roundi(float(x) / 50.0) * 50)
	return str(roundi(float(x)))


func _seven(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	var c := tint(p, "c", "7dff9a")
	var n := int(p.get("n", 3))
	var ghost := float(p.get("ghost", 0.1))
	if not moves:
		if ghost > 0.0:
			Paint.seven(self, "8".repeat(n), _vec(p.at), float(p.h), Color(c, ghost), Color(0, 0, 0, 0), float(p.get("lean", 0.1)))
	elif on:
		Paint.seven(self, said(String(p.of)).left(n + 1), _vec(p.at), float(p.h), c, Color(0, 0, 0, 0), float(p.get("lean", 0.1)))


## The same in the stroke font, `at` its middle.
func _figure(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	if moves and on:
		var h := float(p.get("h", 12.0))
		var c := tint(p, "c", "e8f4ff")
		Paint.text(self, said(String(p.of)) + String(p.get("unit", "")), _vec(p.at), h, c if not bool(p.get("printed", false)) else ink(c), maxf(h * float(p.get("w", 0.11)), 0.7))


## Drums with figures on them that roll.
func _drums(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	var n := int(p.get("n", 6))
	var h := float(p.get("h", 8.0))
	var at := _vec(p.at)
	var w := h * 0.86
	var x := float(shown.get(String(p.get("of", "odo")), 0.0))
	for i in n:
		var r := Rect2(at.x + (i - n * 0.5) * w, at.y - h * 0.5, w - 0.5, h)
		if not moves:
			draw_rect(r.grow(0.5), Color(0, 0, 0, 0.9))
			draw_rect(r, stuff(Color(0.86, 0.85, 0.80)) if i == n - 1 and bool(p.get("tenths", true)) else Color(0.07, 0.07, 0.075))
			continue
		var place := n - 1 - i - (1 if bool(p.get("tenths", true)) else 0)
		var last := i == n - 1 and bool(p.get("tenths", true))
		var c := Color(0.1, 0.1, 0.1) if last else ink(Color(0.92, 0.92, 0.88))
		Paint.text(self, str(posmod(floori(x / pow(10.0, place)), 10)), r.get_center(), h * 0.62, c, h * 0.09)


func _clock(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	var at := _vec(p.at)
	var r := float(p.r)
	if not moves:
		var rim := String(p.get("rim", "black"))
		if rim != "none":
			Paint.ring(self, at, r + 1.0, 2.0, stuff(Color(0.74, 0.76, 0.79) if rim == "chrome" else (Color(0.75, 0.58, 0.30) if rim == "gold" else Color(0.1, 0.1, 0.11))), 1.0)
		draw_circle(at, r, stuff(tint(p, "face", "0c0d0f")))
		for i in 12:
			var d := Vector2.from_angle(i * TAU / 12.0)
			draw_line(at + d * r * (0.72 if i % 3 == 0 else 0.82), at + d * r * 0.93, ink(tint(p, "ink", "e8e8e0")), 1.1 if i % 3 == 0 else 0.6, true)
		return
	var m := float(shown.get("clock", 0.0)) / 60.0
	var c := ink(tint(p, "ink", "e8e8e0"))
	draw_line(at, at + Vector2.UP.rotated(m / 720.0 * TAU) * r * 0.5, c, 1.4, true)
	draw_line(at, at + Vector2.UP.rotated(m / 60.0 * TAU) * r * 0.78, c, 0.9, true)
	draw_circle(at, 1.2, tint(p, "needle", "ff5a1f"))


# ------------------------------------------------------------------------------------------------------------ gears and lamps
## Where the lever of an automatic stands: a row of letters, one of them lit, and a pointer.
func _lever(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	var at := _vec(p.at)
	var gap := float(p.get("gap", 11.0))
	var h := float(p.get("h", 7.0))
	var letters: Array = p.get("list", ["P", "R", "N", "D"])
	var step := Vector2(0, gap) if bool(p.get("down", false)) else Vector2(gap, 0)
	var c := tint(p, "c", String(design.get("ink", "e8e8e0")))
	var now := said("gear")
	for i in letters.size():
		var q := at + step * i
		if not moves:
			Paint.text(self, letters[i], q, h, Color(ink(c), 0.6), h * 0.12)
		elif now.begins_with(letters[i]) or now.begins_with("M") and i == letters.size() - 1:      # by hand: past the last one
			var hot := tint(p, "hot", "ff8a2a")
			match String(p.get("mark", "pointer")):
				"box":
					draw_rect(Rect2(q - Vector2(h, h) * 0.8, Vector2(h, h) * 1.6), Color(hot, 0.95 if on else 0.4))
					Paint.text(self, letters[i], q, h, Color(0.04, 0.04, 0.05), h * 0.16)
				"light":
					Paint.text(self, letters[i], q, h * 1.25, hot if on else Color(hot, 0.4), h * 0.18)
				_:
					var d := Vector2(h * 1.05, 0) if bool(p.get("down", false)) else Vector2(0, h * 1.05)
					var o := d.orthogonal() * 0.55
					draw_colored_polygon(PackedVector2Array([q + d * 0.85, q + d * 1.7 + o, q + d * 1.7 - o]), hot)
					Paint.text(self, letters[i], q, h, ink(c), h * 0.17)


## The pattern on the knob of a stick shift, and where the lever is in it.
func _gate(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	var at := _vec(p.at)
	var s := float(p.get("s", 8.0))
	var c := ink(tint(p, "c", String(design.get("ink", "e8e8e0"))))
	var cols := (gears + 1) / 2 + (1 if gears % 2 == 0 else 0)       # reverse has the last place, or one of its own
	var spot := func(g: int) -> Vector2:
		if g == 0:
			return at + Vector2((1 - (cols - 1) * 0.5) * s * 1.5, 0)
		var i := gears if g < 0 and gears % 2 == 1 else (gears + 1 if g < 0 else g - 1)
		return at + Vector2((i / 2 - (cols - 1) * 0.5) * s * 1.5, s if i % 2 == 1 else -s)
	if not moves:
		for i in cols:
			var x := at.x + (i - (cols - 1) * 0.5) * s * 1.5
			var alone := gears % 2 == 0 and i == cols - 1
			draw_line(Vector2(x, at.y if alone else at.y - s), Vector2(x, at.y + s), Color(c, 0.75), 1.1, true)
		draw_line(Vector2(at.x - (cols - 1) * 0.75 * s, at.y), Vector2(at.x + (cols - 1) * 0.75 * s, at.y), Color(c, 0.75), 1.1, true)
		for g in range(1, gears + 1):
			Paint.text(self, str(g), spot.call(g) + Vector2(0, -s * 0.62 if g % 2 == 1 else s * 0.66), s * 0.66, c, 0.8)
		Paint.text(self, "R", spot.call(-1) + Vector2(0, s * 0.66), s * 0.66, c, 0.8)
		return
	var q: Vector2 = spot.call(int(shown.get("cog", 0)))
	var ball := _slide.lerp(q, 0.4) if _slide.distance_to(q) < 90.0 else q
	_slide = q if ball.distance_to(q) < 0.4 else ball
	var hot := tint(p, "hot", "ff8a2a")
	draw_circle(_slide + Vector2(0.4, 0.8), s * 0.36, Color(0, 0, 0, 0.5), true, -1.0, true)
	draw_circle(_slide, s * 0.34, hot if lit or not dark else Paint.shade(hot, 0.6), true, -1.0, true)

var _slide := Vector2(-999, 0)


func _lamps(p: Dictionary, _dice: RandomNumberGenerator) -> void:
	var at := _vec(p.at)
	var step := _vec(p.get("step", [11, 0]))
	var s := float(p.get("s", 4.0))
	var list: Array = p.list
	for i in list.size():
		var what := String(list[i])
		var q := at + step * (i % int(p.get("row", 99))) + _vec(p.get("next", [0, 11])) * (i / int(p.get("row", 99)))
		if not moves:
			if bool(p.get("wells", false)):
				draw_circle(q, s * 1.45, Color(0, 0, 0, 0.8))
				Paint.ring(self, q, s * 1.5, 0.9, stuff(Color(0.6, 0.6, 0.62)), 1.0)
			if _on_it(q):
				Icons.draw(self, what, q, s, Color(1, 1, 1, 0.05))
		elif lamps.has(what):
			var c := Color(String(LAMP[what]))
			draw_circle(q, s * 1.7, Color(c, 0.12))
			Icons.draw(self, what, q, s, c)


## Is that a spot on one of its plates, or thin air?
func _on_it(q: Vector2) -> bool:
	return (design.parts as Array).any(func(p: Dictionary) -> bool: return p.k == "panel" and Rect2(_vec(p.at), _vec(p.size)).has_point(q))


## Broken glass over it, always the same for the same car.
func _cracks() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_
	var box := wide()
	for hit in broken:
		var at := Vector2(dice.randf_range(0.2, 0.8) * box.x, dice.randf_range(0.35, 0.7) * box.y)
		for ray in 9:
			var line := PackedVector2Array([at])
			var a := ray * TAU / 9.0 + dice.randf_range(-0.25, 0.25)
			var q := at
			for n in dice.randi_range(2, 5):
				q += Vector2.from_angle(a + dice.randf_range(-0.35, 0.35)) * dice.randf_range(5.0, 17.0)
				if q.x < 10.0 or q.y < 14.0 or q.x > box.x - 10.0 or q.y > box.y - 6.0:
					break
				line.append(q)
			if line.size() > 1:
				draw_polyline(Transform2D(0.0, Vector2(0.5, 0.6)) * line, Color(0, 0, 0, 0.5), 0.9, true)
				draw_polyline(line, Color(0.92, 0.96, 1.0, 0.55), 0.55, true)
