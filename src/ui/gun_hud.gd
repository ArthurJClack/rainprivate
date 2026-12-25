extends Control
## What a gun needs on screen: the crosshair as wide as the bullets go, a mark for a hit, ammo, health when it isn't full,
## where a hit came from, the wheel, a scope. Redraws on change.

const Masks := preload("res://src/clothing/masks.gd")
const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Cost := preload("res://src/core/cost.gd")
const Guns := preload("res://src/combat/guns.gd")
const Arms := preload("res://src/combat/arms.gd")
const INK := Color(0.92, 0.94, 0.92)
const LOW := Color(1.0, 0.45, 0.25)
const DARK := Color(0.02, 0.03, 0.03, 0.55)
const WHEEL := [Arms.Slot.FISTS, Arms.Slot.HAND_A, Arms.Slot.HAND_B, Arms.Slot.MELEE, Arms.Slot.LONG_B, Arms.Slot.LONG_A]      # clockwise from the top

var covers: Array = []:            # what is on the mask button's wheel, [[bit, in place], ...]: src/clothing/masks.gd
	set(v):
		if v != covers:
			covers = v
			queue_redraw()
var picks := -1:
	set(v):
		if v != picks:
			picks = v
			queue_redraw()
var _now: Dictionary = {}
var _mark := 0.0                   # s left of the hit mark
var _mark_down := false
var _mark_head := false
var _hurt: Array = []              # [yaw it came from, s left]
var _low_flash := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func mark(down: bool, head: bool) -> void:
	_mark_down = down or (_mark > 0.12 and _mark_down)
	_mark_head = head
	_mark = 0.45 if down else 0.22


func hurt_from(yaw: float) -> void:
	_hurt.append([yaw, 1.1])
	if _hurt.size() > 5:
		_hurt.pop_front()


## s: {gun, mag, spare, loading 0..1 or -1, cone (radius, px at 720 lines), aiming, scoped, health, down, on (someone under the crosshair), wheel, pick, carried, cur, yaw}
func tell(delta: float, s: Dictionary) -> void:
	var moving := _mark > 0.0 or not _hurt.is_empty()
	_mark = maxf(_mark - delta, 0.0)
	for i in range(_hurt.size() - 1, -1, -1):
		_hurt[i][1] = float(_hurt[i][1]) - delta
		if float(_hurt[i][1]) <= 0.0:
			_hurt.remove_at(i)
	if moving or s != _now:
		_now = s
		queue_redraw()


func _draw() -> void:
	if _now.is_empty():
		return
	var t0 := Cost.begin()
	var k := size.y / 720.0
	var mid := size * 0.5
	var g := Guns.row(_now.gun)
	var health := float(_now.health)
	if health < 99.5:
		_edges(1.0 - health / 100.0, k)
	if _now.scoped:
		_scope(mid, k)
	elif g.has("caliber") and not _now.wheel and not _now.down and not bool(_now.get("sights", false)):
		_cross(mid + (_now.get("off", Vector2.ZERO) as Vector2) * k, k)
	if _mark > 0.0:
		var c := (LOW if _mark_down else INK) * Color(1, 1, 1, minf(_mark * 8.0, 1.0))
		var r := (9.0 if not _mark_down else 12.0) * k
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(mid + d * r * 0.55, mid + d * r * (1.25 if not _mark_head else 1.6), c, 2.0 * k)
	for h: Array in _hurt:
		# Straight ahead is up.
		var a := -angle_difference(float(_now.yaw), float(h[0])) - PI * 0.5
		draw_arc(mid, 120.0 * k, a - 0.22, a + 0.22, 10, Color(LOW, minf(float(h[1]) * 1.5, 0.85)), 5.0 * k)
	if g.has("caliber"):
		_ammo(g, Look.k(self))
	if health < 99.5:
		k = Look.k(self)
		var at := Vector2(24 * k, size.y - 30 * k)
		draw_rect(Rect2(at, Vector2(160, 5) * k), DARK)
		draw_rect(Rect2(at, Vector2(160 * health / 100.0, 5) * Vector2(k, k)), LOW if health < 35.0 else INK)
	if _now.down:
		VFont.draw(self, Vector2(mid.x - VFont.width("YOU'RE DOWN", 30 * k) * 0.5, mid.y - 60 * k), "YOU'RE DOWN", 30 * k, LOW, 2.5 * k)
	if _now.wheel:
		_wheel(mid, k)
	elif not covers.is_empty():
		_covers(mid, Look.k(self))
	Cost.end(&"gun_hud", t0)


func _cross(mid: Vector2, k: float) -> void:
	var c := LOW if _now.on else INK
	var gap := maxf(float(_now.cone), 2.0) * k
	var long := (5.0 if _now.aiming else 8.0) * k
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var a := (mid + d * gap).round()
		draw_line(a + Vector2(k, k), a + d * long + Vector2(k, k), Color(0, 0, 0, 0.45), maxf(1.0, 1.6 * k))
		draw_line(a, a + d * long, c, maxf(1.0, 1.6 * k))
	draw_circle(mid, 1.2 * k, c)


func _scope(mid: Vector2, k: float) -> void:
	var r := size.y * 0.46
	draw_arc(mid, r + size.x * 0.5, 0.0, TAU, 96, Color.BLACK, size.x)
	draw_arc(mid, r, 0.0, TAU, 96, Color(0, 0, 0, 0.8), 6.0 * k)
	var c := Color(0.02, 0.02, 0.02, 0.95)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		draw_line(mid + d * r * 0.34, mid + d * r, c, 4.0 * k)
		draw_line(mid + d * 3.0 * k, mid + d * r * 0.34, c, 1.2 * k)
	for i in range(1, 5):              # hold-over marks
		draw_line(mid + Vector2(-5 * k, i * r * 0.075), mid + Vector2(5 * k, i * r * 0.075), c, 1.2 * k)


func _ammo(g: Dictionary, k: float) -> void:
	var right := size.x - 26 * k
	var y := size.y - 56 * k
	var mag := str(int(_now.mag))
	var spare := str(int(_now.spare))
	var x := right - VFont.width(spare, 15 * k)
	VFont.draw(self, Vector2(x, y + 11 * k), spare, 15 * k, Color(INK, 0.75), 1.6 * k)
	x -= VFont.width(mag, 26 * k) + 12 * k
	VFont.draw(self, Vector2(x, y), mag, 26 * k, LOW if int(_now.mag) <= maxi(int(float(g.mag) * 0.2), 1) else INK, 2.4 * k)
	var name_ := String(g.name)
	VFont.draw(self, Vector2(right - VFont.width(name_, 10 * k), y - 18 * k), name_, 10 * k, Color(INK, 0.8), 1.2 * k)
	if float(_now.loading) >= 0.0:
		draw_rect(Rect2(right - 90 * k, y + 34 * k, 90 * k, 3 * k), DARK)
		draw_rect(Rect2(right - 90 * k, y + 34 * k, 90 * k * float(_now.loading), 3 * k), INK)


## Blood at the edges, more the less there is left in you.
func _edges(bad: float, k: float) -> void:
	var c := Color(0.35, 0.0, 0.0, bad * 0.55)
	var clear := Color(0.35, 0.0, 0.0, 0.0)
	var w := size.x * 0.16 * (0.5 + bad)
	var h := size.y * 0.2 * (0.5 + bad)
	var s := size
	draw_polygon([Vector2.ZERO, Vector2(w, h), Vector2(w, s.y - h), Vector2(0, s.y)], [c, clear, clear, c])
	draw_polygon([Vector2(s.x, 0), Vector2(s.x - w, h), Vector2(s.x - w, s.y - h), s], [c, clear, clear, c])
	draw_polygon([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x - w, h), Vector2(w, h)], [c, c, clear, clear])
	draw_polygon([Vector2(0, s.y), s, Vector2(s.x - w, s.y - h), Vector2(w, s.y - h)], [c, c, clear, clear])


func _covers(mid: Vector2, k: float) -> void:
	var n := covers.size()
	for i in n:
		var a := i * TAU / n - PI * 0.5
		var on := i == picks
		draw_arc(mid, 128 * k, a - PI / n + 0.04, a + PI / n - 0.04, 24, Color(0.75, 0.8, 0.78, 0.30) if on else DARK, 72 * k)
		var at := mid + Vector2.from_angle(a) * 128 * k
		var t: String = Masks.NAMES[covers[i][0]]
		VFont.draw(self, at - Vector2(VFont.width(t, 10 * k) * 0.5, 9 * k), t, 10 * k, INK, 1.3 * k)
		var s := "ON" if bool(covers[i][1]) else "OFF"
		if int(covers[i][0]) in [Masks.MASK, Masks.VISOR, Masks.HOOD]:
			s = "UP" if bool(covers[i][1]) != (int(covers[i][0]) == Masks.VISOR) else "DOWN"
		VFont.draw(self, at + Vector2(-VFont.width(s, 8 * k) * 0.5, 7 * k), s, 8 * k, LOW if bool(covers[i][1]) else Color(INK, 0.6), 1.1 * k)


func _wheel(mid: Vector2, k: float) -> void:
	var n := WHEEL.size()
	for i in n:
		var a := i * TAU / n - PI * 0.5
		var slot: int = WHEEL[i]
		var c: Dictionary = _now.carried[slot]
		var on := i == int(_now.pick)
		draw_arc(mid, 150 * k, a - PI / n + 0.03, a + PI / n - 0.03, 16, Color(0.75, 0.8, 0.78, 0.30) if on else DARK, 96 * k)
		var at := mid + Vector2.from_angle(a) * 150 * k
		var name_ := "HANDS" if slot == 0 else (String(Guns.row(c.gun).name) if not c.is_empty() else "-")
		var ink := INK if slot == 0 or not c.is_empty() else Color(INK, 0.3)
		VFont.draw(self, at - Vector2(VFont.width(name_, 9 * k) * 0.5, 9 * k), name_, 9 * k, ink, 1.2 * k)
		if not c.is_empty() and Guns.row(c.gun).has("caliber"):
			var ammo := "%d / %d" % [int(c.mag), int(c.spare)]
			VFont.draw(self, at + Vector2(-VFont.width(ammo, 9 * k) * 0.5, 7 * k), ammo, 9 * k, Color(ink, 0.7), 1.2 * k)
		if slot == int(_now.cur):
			draw_arc(mid, 98 * k, a - PI / n + 0.05, a + PI / n - 0.05, 16, LOW, 3 * k)
