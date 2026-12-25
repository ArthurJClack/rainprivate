extends Control
## The phone's scanner and the sweeper, next to the crosshair: what the car is worth, its lock, a tracker, all in symbols;
## how close a tracker is, and when a cloner beeps. Redraws on change. src/vehicles/security/theft.gd says it all, nothing is worked out here.

const Look := preload("res://src/ui/look.gd")
const Icons := preload("res://src/ui/icons.gd")
const Cost := preload("res://src/core/cost.gd")
const INK := Look.INK
const GO := Look.GO
const LOW := Look.LOW
const DARK := Color(0.02, 0.03, 0.03, 0.5)
const STAYS := 6.0                 # s

var _car: Dictionary = {}
var _left := 0.0
var _aim := 0.0                    # 0 .. 1: until the scan is there
var _close := 0.0
var _heard := 0.0                  # s the sweeper's last word counts for
var _wire := []                    # [0 .. 1, beeps, half, now]
var _said: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func scanned(x: Dictionary) -> void:
	_car = x
	_left = STAYS


func swept(close: float) -> void:
	_close = close
	_heard = 0.5


## aim: how far a scan is. wire: a cloner at work, or [].
func tell(delta: float, aim: float, wire: Array) -> void:
	_left = maxf(_left - delta, 0.0)
	_heard = maxf(_heard - delta, 0.0)
	_aim = aim
	_wire = wire
	var now := [_car if _left > 0.0 else {}, snappedf(aim, 0.05), snappedf(_close, 0.05) if _heard > 0.0 else 0.0, minf(_left, 0.34), [snappedf(wire[0], 0.01), wire[3]] if not wire.is_empty() else []]
	if now != _said:
		_said = now
		queue_redraw()


func beeping() -> bool:
	return not _wire.is_empty()


## What it says about a car: [symbol, color, how full its ring is or -1, words next to it]
static func marks(x: Dictionary) -> Array:
	var out: Array = [["cash", INK, -1.0, "$" + _thousands(int(x.value))]]
	if bool(x.mine):
		out.append(["check", GO, -1.0, ""])
		return out
	var tier := clampi(int(x.tier), 0, 4)
	out.append(["unlock" if tier == 0 else "lock", GO if tier == 0 else INK, tier / 4.0, ""])
	if tier >= 2:
		out.append(["alarm", LOW if bool(x.alarm) else Color(INK, 0.45), -1.0, ""])
	var odds := float(x.odds)
	if odds > 0.0:
		out.append(["tracker", LOW if odds > 0.4 else INK, odds, ""])
	if bool(x.owner):
		out.append(["key", GO, -1.0, ""])
	if bool(x.hot):
		out.append(["shield", LOW, -1.0, ""])
	if bool(x.wants):
		out.append(["bang", GO, -1.0, ""])
	return out


static func _thousands(n: int) -> String:
	return "%d,%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)


func _draw() -> void:
	var t0 := Cost.begin()
	var k := Look.k(self)
	var mid := size * 0.5
	if _aim > 0.0 and _aim < 1.0:
		draw_arc(mid, 15.0 * k, -PI * 0.5, -PI * 0.5 + TAU * _aim, 24, GO, 2.5 * k)
	if _left > 0.0 and not _car.is_empty():
		var a := minf(_left * 3.0, 1.0)
		var at := mid + Vector2(64.0, -8.0) * k
		for m: Array in marks(_car):
			Icons.ring(self, m[0], at, 14.0 * k, Color(m[1] as Color, (m[1] as Color).a * a), m[2])
			if m[3] != "":
				Look.write(self, m[3], at + Vector2(21.0, 7.0) * k, 21.0 * k, Color(m[1] as Color, a))
				at = Vector2(mid.x + 64.0 * k, at.y + 36.0 * k)
			else:
				at.x += 34.0 * k
	if _heard > 0.0:
		var n := ceili(_close * 8.0)
		var x := mid.x - 8 * 11 * k * 0.5
		for i in 8:
			draw_rect(Rect2(x + i * 11 * k, size.y * 0.72 - i * 1.6 * k, 7 * k, (6 + i * 1.6) * k), (LOW if i > 5 else GO) if i < n else DARK)
	if not _wire.is_empty():
		# The way to go, and where it will beep.
		var r := Rect2(mid.x - 110 * k, size.y * 0.66, 220 * k, 9 * k)
		draw_rect(r, DARK)
		for t: float in _wire[1]:
			draw_rect(Rect2(r.position.x + (t - float(_wire[2])) * r.size.x, r.position.y - 3 * k, float(_wire[2]) * 2.0 * r.size.x, r.size.y + 6 * k), LOW if bool(_wire[3]) and absf(float(_wire[0]) - t) < float(_wire[2]) else Color(GO, 0.55))
		draw_rect(Rect2(r.position, Vector2(r.size.x * float(_wire[0]), r.size.y)), INK)
		if bool(_wire[3]):                 # let go
			Icons.ring(self, "hands", Vector2(mid.x, r.position.y - 30 * k), 19.0 * k, LOW, -1.0)
	Cost.end(&"theft_hud", t0)
