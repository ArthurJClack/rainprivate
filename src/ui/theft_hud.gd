extends Control
## The phone's scanner and the sweeper: what is known of the car we hold the phone on, how close a tracker is, and when a
## cloner beeps. Redraws on change. src/vehicles/security/theft.gd says it all, nothing is worked out here.

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Cost := preload("res://src/core/cost.gd")
const INK := Color(0.92, 0.94, 0.92)
const GO := Color(1.0, 0.72, 0.28)
const LOW := Color(1.0, 0.45, 0.25)
const DARK := Color(0.02, 0.03, 0.03, 0.72)
const STAYS := 6.0                 # s
const TIERS := ["LEFT OPEN", "OLD LOCK", "ALARM", "ALARM, KEYLESS", "ALARM, KEYLESS, APP"]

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
	var now := [_car if _left > 0.0 else {}, snappedf(aim, 0.05), snappedf(_close, 0.05) if _heard > 0.0 else 0.0, [snappedf(wire[0], 0.01), wire[3]] if not wire.is_empty() else []]
	if now != _said:
		_said = now
		queue_redraw()


func beeping() -> bool:
	return not _wire.is_empty()


## What it says about a car, a line each: [text, color].
static func lines(x: Dictionary) -> Array:
	var out: Array = [[String(x.name), INK], ["WORTH $%s   %s" % [_thousands(int(x.value)), x.plate], INK], [TIERS[clampi(int(x.tier), 0, 4)] + ("" if bool(x.alarm) or int(x.tier) < 2 else ", OFF"), INK]]
	if bool(x.mine):
		out.append(["YOURS", GO])
		return out
	var odds := float(x.odds)
	out.append(["TRACKER: " + ("NONE" if odds <= 0.0 else ("CERTAIN" if odds >= 0.999 else "%d%% LIKELY" % roundi(odds * 100.0))), LOW if odds > 0.4 else INK])
	if bool(x.owner):
		out.append(["THE KEY IS CLOSE BY", GO])
	if bool(x.hot):
		out.append(["REPORTED STOLEN", LOW])
	if bool(x.wants):
		out.append(["SOMEBODY WANTS ONE", GO])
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
		var list := lines(_car)
		var w := 0.0
		for l: Array in list:
			w = maxf(w, VFont.width(l[0], 10 * k))
		var at := Vector2(mid.x + 60.0 * k, mid.y - (list.size() * 17 + 14) * k * 0.5)
		draw_rect(Rect2(at, Vector2(w + 24 * k, (list.size() * 17 + 14) * k)), DARK)
		draw_rect(Rect2(at, Vector2(2.5 * k, (list.size() * 17 + 14) * k)), GO)
		for i in list.size():
			VFont.draw(self, at + Vector2(13 * k, (9 + i * 17) * k), list[i][0], 10 * k, list[i][1], 1.3 * k)
	if _heard > 0.0:
		var n := ceili(_close * 8.0)
		var x := mid.x - 8 * 11 * k * 0.5
		for i in 8:
			draw_rect(Rect2(x + i * 11 * k, size.y * 0.72 - i * 1.6 * k, 7 * k, (6 + i * 1.6) * k), (LOW if i > 5 else GO) if i < n else DARK)
		VFont.draw(self, Vector2(mid.x - VFont.width("SWEEPER", 9 * k) * 0.5, size.y * 0.72 + 14 * k), "SWEEPER", 9 * k, INK, 1.2 * k)
	if not _wire.is_empty():
		# The way to go, and where it will beep.
		var r := Rect2(mid.x - 110 * k, size.y * 0.66, 220 * k, 9 * k)
		draw_rect(r, DARK)
		for t: float in _wire[1]:
			draw_rect(Rect2(r.position.x + (t - float(_wire[2])) * r.size.x, r.position.y - 3 * k, float(_wire[2]) * 2.0 * r.size.x, r.size.y + 6 * k), LOW if bool(_wire[3]) and absf(float(_wire[0]) - t) < float(_wire[2]) else Color(GO, 0.55))
		draw_rect(Rect2(r.position, Vector2(r.size.x * float(_wire[0]), r.size.y)), INK)
		if bool(_wire[3]):
			VFont.draw(self, Vector2(mid.x - VFont.width("LET GO", 14 * k) * 0.5, r.position.y - 26 * k), "LET GO", 14 * k, LOW, 2.0 * k)
	Cost.end(&"theft_hud", t0)
