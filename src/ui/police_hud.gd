extends Control
## What the police want from us: up to six shields, filled while they see us and blinking while they look, how the cuffs
## are going, and what just happened. Redraws on change.

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Cost := preload("res://src/core/cost.gd")
const INK := Color(0.92, 0.94, 0.92)
const LOW := Color(1.0, 0.45, 0.25)
const BLUE := Color(0.42, 0.62, 1.0)
const DARK := Color(0.02, 0.03, 0.03, 0.55)
const WORDS := {"arrested": "ARRESTED", "lost": "YOU LOST THEM", "pull": "PULL OVER", "ticket": "YOU'RE FREE TO GO", "warning": "A WARNING", "paid": "THEY SAW NOTHING", "seized": "THEY FOUND IT", "ran": "", "down": "", "known": "THEY KNOW IT'S YOU", "burned": "THAT NAME IS BURNED", "masked": "SOMEBODY CALLED IT IN"}
const SUBS := {"burned": "YOUR PAPERS ARE WORTH NOTHING NOW", "masked": "PEOPLE DON'T COVER THEIR FACE IN HERE"}

var police: Node = null            # src/police/police.gd
var cameras: Node = null           # src/police/cameras.gd
var _now: Array = []
var _note := ""
var _sub := ""
var _left := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func note(what: String, sum: int) -> void:
	_note = String(WORDS.get(what, ""))
	_sub = "THEY TOOK YOUR GUNS%s" % (" AND A $%d FINE" % sum if sum > 0 else "") if what == "arrested" else ({"ticket": "$%d TICKET", "paid": "$%d LIGHTER"}[what] % sum if what in ["ticket", "paid"] and sum > 0 else "")
	if SUBS.has(what):
		_sub = SUBS[what]
	elif what == "known" and police != null and sum < police.forces.size():
		_sub = "%s HAS YOUR FACE" % String(police.forces[sum].row.short).to_upper()
	_left = 4.5 if what == "arrested" else 3.0
	queue_redraw()


func _process(delta: float) -> void:
	if police == null:
		return
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			queue_redraw()
	var m: Dictionary = police.me
	var blink := bool(m.seen) or fmod(Time.get_ticks_msec() / 1000.0, 0.9) < 0.55
	var now := [int(m.heat), bool(m.seen), blink, snappedf(float(m.cuff), 0.05), snappedf(float(m.left), 0.05), police.knows, cameras.mine if cameras != null else 0]
	if now != _now:
		_now = now
		queue_redraw()


func _draw() -> void:
	if _now.is_empty():
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	var heat := int(_now[0])
	_eyes(int(_now[6]), k, size.x - (40 + 27 * 5 + 24 if heat > 0 else 26) * k)
	if heat > 0:
		_known(k)
		var x := size.x - 40 * k
		var y := 40 * k
		for i in 6:
			_shield(Vector2(x - (5 - i) * 27 * k, y), 10.5 * k, i < heat, bool(_now[2]))
		var t := "THEY SEE YOU" if bool(_now[1]) else "THEY'RE LOOKING FOR YOU"
		VFont.draw(self, Vector2(size.x - 26 * k - VFont.width(t, 10 * k), y + 24 * k), t, 10 * k, LOW if bool(_now[1]) else INK, 1.3 * k)
		if not bool(_now[1]):
			var w := 82.0 * k
			draw_rect(Rect2(size.x - 26 * k - w, y + 42 * k, w, 3 * k), DARK)
			draw_rect(Rect2(size.x - 26 * k - w * float(_now[4]), y + 42 * k, w * float(_now[4]), 3 * k), BLUE)
	if float(_now[3]) > 0.02:
		var t := "THEY'VE GOT YOU. RUN OR TAKE IT"
		var y := size.y * 0.64
		VFont.draw(self, Vector2((size.x - VFont.width(t, 13 * k)) * 0.5, y), t, 13 * k, LOW, 1.6 * k)
		var w := 200.0 * k
		draw_rect(Rect2((size.x - w) * 0.5, y + 22 * k, w, 5 * k), DARK)
		draw_rect(Rect2((size.x - w) * 0.5, y + 22 * k, w * float(_now[3]), 5 * k), LOW)
	if _left > 0.0 and _note != "":
		var y := size.y * 0.3
		VFont.draw(self, Vector2((size.x - VFont.width(_note, 30 * k)) * 0.5, y), _note, 30 * k, INK if _sub == "" else LOW, 2.6 * k)
		if _sub != "":
			VFont.draw(self, Vector2((size.x - VFont.width(_sub, 13 * k)) * 0.5, y + 46 * k), _sub, 13 * k, INK, 1.5 * k)
	Cost.end(&"hud", t0)


## Who is looking, why, what they go by and what would shake them, one box for each agency: what still fits us is bright, what
## we have changed since is crossed out.
func _known(k: float) -> void:
	var y := 96.0 * k
	var right := size.x - 26.0 * k
	for a: Array in _now[5]:
		var list: Array = a[2]
		var h := 9.0 * k
		var rows := maxi(list.size(), 1) + 2
		var t := ("%s KNOWS YOU" if a.size() > 5 and bool(a[5]) else "%s: UNKNOWN SUSPECT") % a[0]
		var why := "FOR %s" % String(a[3]).to_upper()
		var helps := String(a[4]).to_upper()
		var many := (_now[5] as Array).size() > 1
		var wide := maxf(maxf(VFont.width(t, h) + (int(a[1]) * 11 + 8) * k * float(many), VFont.width(why, h)), VFont.width(helps, h))
		for r: Array in list:
			wide = maxf(wide, VFont.width(String(r[0]), h))
		draw_rect(Rect2(right - wide - 10 * k, y - 7 * k, wide + 18 * k, (24 + rows * 15) * k), DARK)
		VFont.draw(self, Vector2(right - VFont.width(t, h), y), t, h, BLUE, 1.3 * k)
		if many:                       # their own heat, in small
			for i in int(a[1]):
				draw_rect(Rect2(right - wide + i * 11 * k, y + 1 * k, 7 * k, 7 * k), BLUE)
		y += 15 * k
		VFont.draw(self, Vector2(right - VFont.width(why, h), y), why, h, LOW, 1.3 * k)
		y += 16 * k
		if list.is_empty():
			VFont.draw(self, Vector2(right - VFont.width("NOTHING YET", h), y), "NOTHING YET", h, Color(INK, 0.7), 1.3 * k)
			y += 15 * k
		for r: Array in list:
			var w := VFont.width(String(r[0]), h)
			var fits := bool(r[1])
			VFont.draw(self, Vector2(right - w, y), String(r[0]), h, INK if fits else Color(INK, 0.45), 1.3 * k)
			if not fits:
				draw_line(Vector2(right - w - 2 * k, y + h * 0.5), Vector2(right + 2 * k, y + h * 0.5), Color(INK, 0.6), 1.3 * k)
			y += 15 * k
		VFont.draw(self, Vector2(right - VFont.width(helps, h), y + 1 * k), helps, h, Look.GO, 1.3 * k)
		y += 28 * k


## Which kind of camera has us: a bracket for a shop's, a dome for the city's, a plate for a reader. Each in the color its field
## has in focus.
func _eyes(bits: int, k: float, right: float) -> void:
	var x := right
	for i: int in [2, 1, 0]:
		if bits & 1 << i == 0:
			continue
		var c: Color = [Color(1.0, 0.62, 0.16), Color(0.42, 0.70, 1.0), Color(0.80, 0.50, 1.0)][i]
		var t: String = ["SHOP CAMERA", "CITY CAMERA", "PLATE READER"][i]
		var w := VFont.width(t, 9 * k)
		x -= w + 40 * k
		var y := 40 * k
		draw_rect(Rect2(x, y - 13 * k, w + 36 * k, 26 * k), DARK)
		var m := Vector2(x + 15 * k, y)
		if i == 0:
			draw_rect(Rect2(m + Vector2(-9, -5) * k, Vector2(13, 9) * k), c)
			draw_colored_polygon(PackedVector2Array([m + Vector2(4, -2) * k, m + Vector2(9, -6) * k, m + Vector2(9, 5) * k, m + Vector2(4, 1) * k]), c)
			draw_line(m + Vector2(-3, 4) * k, m + Vector2(-3, 9) * k, c, 2 * k)
		elif i == 1:
			draw_rect(Rect2(m + Vector2(-9, -8) * k, Vector2(18, 4) * k), c)
			draw_arc(m + Vector2(0, -3) * k, 6.5 * k, 0.0, PI, 14, c, 3 * k)
			draw_circle(m + Vector2(0, 0) * k, 2.2 * k, c)
		else:
			draw_rect(Rect2(m + Vector2(-10, -6) * k, Vector2(20, 12) * k), c, false, 1.8 * k)
			for q in 3:
				draw_line(m + Vector2(-5 + q * 5, -2.5) * k, m + Vector2(-5 + q * 5, 2.5) * k, c, 2 * k)
		VFont.draw(self, Vector2(x + 29 * k, y - 4.5 * k), t, 9 * k, c, 1.3 * k)


func _shield(at: Vector2, r: float, on: bool, lit: bool) -> void:
	var p := PackedVector2Array()
	for q: Vector2 in [Vector2(-1, -1), Vector2(-0.45, -0.82), Vector2(0, -1.12), Vector2(0.45, -0.82), Vector2(1, -1), Vector2(0.95, 0.2), Vector2(0.55, 0.85), Vector2(0, 1.25), Vector2(-0.55, 0.85), Vector2(-0.95, 0.2)]:
		p.append(at + q * r)
	draw_colored_polygon(p, BLUE if on and lit else DARK)
	p.append(p[0])
	draw_polyline(p, INK if on else Color(INK, 0.35), maxf(1.0, r * 0.12))
