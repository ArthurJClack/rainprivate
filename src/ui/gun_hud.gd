extends Control
## What a gun needs on screen: the crosshair as wide as the bullets go, a mark for a hit, where a hit came from, the wheel, a
## scope. The ammo stands top right while aiming, for a moment after it changed, and when there is little left. Health is a
## ring in status.gd. Redraws on change.

const Masks := preload("res://src/clothing/masks.gd")
const Icons := preload("res://src/ui/icons.gd")
const Status := preload("res://src/ui/status.gd")
const GunShape := preload("res://src/ui/gun_shape.gd")
const Look := preload("res://src/ui/look.gd")
const Cost := preload("res://src/core/cost.gd")
const Guns := preload("res://src/combat/guns.gd")
const Arms := preload("res://src/combat/arms.gd")
const INK := Look.INK
const LOW := Look.LOW
const DARK := Color(0.02, 0.03, 0.03, 0.55)
const COVERS := {Masks.MASK: "mask", Masks.HELMET: "helmet", Masks.VISOR: "visor", Masks.HOOD: "hood", Masks.BARE: "glasses"}
const AMMO := 3.0                  # s it stays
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
var status: Status = null
var peek := false
var top := 0.0:                    # px the police take up there
	set(v):
		if absf(v - top) > 0.5:
			top = v
			queue_redraw()
var _now: Dictionary = {}
var _count: Array = []             # [gun, mag, spare, loading]
var _ammo_left := 0.0
var _ammo_show := 0.0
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


## s: {gun, mag, spare, loading 0..1 or -1, cone (radius, px at 720 lines), aiming, scoped, health, down, on (someone under the crosshair), wheel, pick, carried, cur, yaw, and
## maybe off (px at 720 lines the crosshair is away from the middle) and sights (looking through real ones: no crosshair)}
func tell(delta: float, s: Dictionary) -> void:
	var moving := _mark > 0.0 or not _hurt.is_empty()
	_mark = maxf(_mark - delta, 0.0)
	for i in range(_hurt.size() - 1, -1, -1):
		_hurt[i][1] = float(_hurt[i][1]) - delta
		if float(_hurt[i][1]) <= 0.0:
			_hurt.remove_at(i)
	var health := float(s.health)
	status.put("health", "heart", health / 100.0, LOW if health < 35.0 else INK, health < 35.0 and not s.down)
	var count := [s.gun, s.mag, s.spare, float(s.loading) >= 0.0]
	if count != _count:
		_ammo_left = AMMO
		_count = count
	_ammo_left = maxf(_ammo_left - delta, 0.0)
	var g := Guns.row(s.gun)
	var show := Look.fade(_ammo_show, g.has("caliber") and not s.wheel and (s.aiming or _ammo_left > 0.0 or peek or _few(g, s)), delta)
	moving = moving or show != _ammo_show
	_ammo_show = show
	if moving or s != _now:
		_now = s
		queue_redraw()


static func _few(g: Dictionary, s: Dictionary) -> bool:
	return int(s.mag) <= maxi(int(float(g.get("mag", 0)) * 0.2), 1)


func _draw() -> void:
	if _now.is_empty():
		return
	var t0 := Cost.begin()
	var k := size.y / 720.0
	var mid := size * 0.5 + (_now.get("off", Vector2.ZERO) as Vector2) * k
	var g := Guns.row(_now.gun)
	var health := float(_now.health)
	if health < 99.5:
		_edges(1.0 - health / 100.0, k)
	if _now.scoped:
		_scope(mid, k)
	elif g.has("caliber") and not _now.wheel and not _now.down and not bool(_now.get("sights", false)):
		_cross(mid, k)
	if _mark > 0.0:
		var c := (LOW if _mark_down else INK) * Color(1, 1, 1, minf(_mark * 8.0, 1.0))
		var r := (9.0 if not _mark_down else 12.0) * k
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(mid + d * r * 0.55, mid + d * r * (1.25 if not _mark_head else 1.6), c, 2.0 * k)
	mid = size * 0.5
	for h: Array in _hurt:
		# Straight ahead is up.
		var a := -angle_difference(float(_now.yaw), float(h[0])) - PI * 0.5
		draw_arc(mid, 120.0 * k, a - 0.22, a + 0.22, 10, Color(LOW, minf(float(h[1]) * 1.5, 0.85)), 5.0 * k)
	if _ammo_show > 0.0 and g.has("caliber"):
		_ammo(g, Look.k(self), _ammo_show)
	if _now.down:
		Icons.ring(self, "skull", mid - Vector2(0, 40.0 * k), 34.0 * k, LOW, -1.0)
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


func _ammo(g: Dictionary, k: float, a: float) -> void:
	var x := size.x - Look.EDGE * k
	var y := maxf(top, Look.EDGE * k) + 24.0 * k
	var spare := str(int(_now.spare))
	Look.write(self, spare, Vector2(x, y), 18.0 * k, Color(INK, 0.7 * a), 1)
	x -= Look.wide(spare, 18.0 * k) + 8.0 * k
	var mag := str(int(_now.mag))
	Look.write(self, mag, Vector2(x, y), 28.0 * k, Color(LOW if _few(g, _now) else INK, a), 1)
	x -= Look.wide(mag, 28.0 * k) + 14.0 * k
	var w := GunShape.width(_now.gun, 58.0 * k)
	GunShape.draw(self, _now.gun, Vector2(x - w * 0.5, y - 10.0 * k), 58.0 * k, Color(INK, a))
	if float(_now.loading) >= 0.0:
		var r := Rect2(size.x - (Look.EDGE + 74.0) * k, y + 9.0 * k, 74.0 * k, 2.5 * k)
		draw_rect(r, Color(0, 0, 0, 0.4 * a))
		draw_rect(Rect2(r.position, Vector2(r.size.x * float(_now.loading), r.size.y)), Color(INK, a))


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


## One slice of a wheel.
func _slice(mid: Vector2, i: int, n: int, r: float, wide: float, on: bool) -> Vector2:
	var a := i * TAU / n - PI * 0.5
	draw_arc(mid, r, a - PI / n + 0.025, a + PI / n - 0.025, 24, Color(0.92, 0.95, 0.93, 0.34) if on else Color(0.02, 0.03, 0.03, 0.5), wide, true)
	return mid + Vector2.from_angle(a) * r


## Bright: it is in place.
func _covers(mid: Vector2, k: float) -> void:
	for i in covers.size():
		var at := _slice(mid, i, covers.size(), 118.0 * k, 66.0 * k, i == picks)
		Icons.draw(self, COVERS[covers[i][0]], at, 19.0 * k, INK if bool(covers[i][1]) else Color(INK, 0.45))


func _wheel(mid: Vector2, k: float) -> void:
	var n := WHEEL.size()
	for i in n:
		var slot: int = WHEEL[i]
		var c: Dictionary = _now.carried[slot]
		var on := i == int(_now.pick)
		var at := _slice(mid, i, n, 150.0 * k, 92.0 * k, on)
		if slot == 0:
			Icons.draw(self, "fist", at, 18.0 * k, INK)
		elif c.is_empty():
			draw_circle(at, 3.0 * k, Color(INK, 0.25), true, -1.0, true)
		else:
			var g := Guns.row(c.gun)
			GunShape.draw(self, c.gun, at - Vector2(0, 8.0 * k if g.has("caliber") else 0.0), 78.0 * k, INK)
			if g.has("caliber"):
				var t := "%d" % int(c.mag)
				var w := Look.wide(t, 17.0 * k)
				var all := w + 6.0 * k + Look.wide(str(int(c.spare)), 14.0 * k)
				Look.write(self, t, at + Vector2(-all * 0.5, 28.0 * k), 17.0 * k, LOW if _few(g, c) else INK)
				Look.write(self, str(int(c.spare)), at + Vector2(-all * 0.5 + w + 6.0 * k, 28.0 * k), 14.0 * k, Color(INK, 0.65))
			if on:                     # a menu: the name of the one we point at
				Look.write(self, Look.words(String(g.name)), mid + Vector2(0, 7.0 * k), 20.0 * k, INK, 0)
		if slot == int(_now.cur):
			var a := i * TAU / n - PI * 0.5
			draw_arc(mid, 101.0 * k, a - PI / n + 0.05, a + PI / n - 0.05, 20, Look.GO, 3.0 * k, true)
