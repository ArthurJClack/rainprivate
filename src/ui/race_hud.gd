extends Control
## A street race, at the top in the middle: three lights before it starts; then our place in a ring that fills up along the way, the
## lap and the clock; at the end the place and the time, a moment longer. docs/systems/races.md

const Look := preload("res://src/ui/look.gd")
const Icons := preload("res://src/ui/icons.gd")
const Cost := preload("res://src/core/cost.gd")
const Races := preload("res://src/races/races.gd")
const R := 21.0
const STAYS := 6.0                 # s the result does

var _show := 0.0
var _until := INF
var _green := 0.0                  # s the lights stay green
var _run: Dictionary = {}
var _clock := 0.0
var _full := 0.0                   # share of the way done
var _laps := Vector2i.ZERO
var _end: Array = []
var _ends := 0.0
var _seen := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func tell(delta: float, races: Races) -> void:
	var s := races.until()
	if _until < 0.6 and s == INF and races.racing():
		_green = 1.1
	_until = s
	_green -= delta
	if not races.done.is_empty() and int(races.done[7]) != _seen:
		_seen = int(races.done[7])
		_end = races.done
		_ends = STAYS
	_ends -= delta
	if races.racing():
		_ends = 0.0
		_run = races.run
		_clock = races.clock()
		var c := races.course()
		_full = float(_run.gate) / c.count()
		_laps = Vector2i(int(_run.gate) / c.gates.size() + 1, c.laps) if c.laps > 1 else Vector2i.ZERO
	var on := races.racing() or s < INF or _ends > 0.0
	var to := Look.fade(_show, on, delta)
	if on or to != _show:
		queue_redraw()
	_show = to


static func time(s: float) -> String:
	return "%d:%04.1f" % [int(s) / 60, fmod(floorf(s * 10.0) / 10.0, 60.0)]


static func nth(n: int) -> String:
	return "%d%s" % [n, {1: "st", 2: "nd", 3: "rd"}.get(n, "th")]


func _draw() -> void:
	if _show <= 0.0:
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	var a := _show
	var mid := Vector2(size.x * 0.5, (Look.EDGE + R) * k)
	if _until < INF and _until > Races.LIGHTS:
		Icons.ring(self, "flag", mid, R * k, Color(Look.INK, a), 1.0)
		Look.write(self, "%d" % ceili(_until - Races.LIGHTS), mid + Vector2((R + 10.0) * k, 8.0 * k), 24.0 * k, Color(Look.INK, a))
	elif _until < INF or _green > 0.0:
		var lit := 3 - floori(maxf(_until, 0.0)) if _until < INF else 3
		for i in 3:
			var at := mid + Vector2((i - 1) * 46.0 * k, 8.0 * k)
			draw_circle(at, 19.0 * k, Color(0, 0, 0, 0.5 * a), true, -1.0, true)
			var col := Color(0.36, 0.95, 0.5, a) if _until == INF else (Color(1.0, 0.24, 0.18, a) if i < lit else Color(1, 1, 1, 0.12 * a))
			draw_circle(at, 13.5 * k, col, true, -1.0, true)
	elif _ends > 0.0:
		_result(mid, k, a)
	elif not _run.is_empty():
		_race(mid, k, a)
	Cost.end(&"hud", t0)


func _race(mid: Vector2, k: float, a: float) -> void:
	var words := time(_clock)
	var left := float(_run.left)
	var tone := Look.INK
	if left >= 0.0:                    # the first is through: what is left for us
		words = "%d" % ceili(left)
		tone = Look.LOW
	var lap := "%d/%d" % [_laps.x, _laps.y] if _laps.y > 0 else ""
	var w := (R * 2.0 + 12.0 + 74.0 + (52.0 if lap != "" else 0.0)) * k
	var at := mid - Vector2(w * 0.5 - R * k, 0.0)
	draw_circle(at, R * k, Color(0, 0, 0, 0.42 * a), true, -1.0, true)
	draw_arc(at, (R - 2.0) * k, 0.0, TAU, 48, Color(1, 1, 1, 0.16 * a), 3.4 * k, true)
	if _full > 0.0:
		draw_arc(at, (R - 2.0) * k, -PI * 0.5, -PI * 0.5 + TAU * minf(_full, 1.0), 48, Color(Look.GO, a), 3.4 * k, true)
	if bool(_run.alone):
		Icons.draw(self, "clock", at, R * 0.5 * k, Color(Look.INK, a), false)
	else:
		Look.write(self, "%d" % int(_run.place), at + Vector2(-3.0 * k, 8.0 * k), 25.0 * k, Color(Look.GO if int(_run.place) == 1 else Look.INK, a), 0)
		Look.write(self, "/%d" % int(_run.of), at + Vector2(9.0 * k, 8.0 * k), 12.0 * k, Color(Look.INK, 0.7 * a), 0)
	at.x += (R + 12.0) * k
	Look.write(self, words, at + Vector2(0, 8.0 * k), 23.0 * k, Color(tone, a))
	if lap != "":
		at.x += 78.0 * k
		Icons.draw(self, "lap", at + Vector2(8.0 * k, 0), 8.0 * k, Color(Look.INK, 0.8 * a), false)
		Look.write(self, lap, at + Vector2(21.0 * k, 6.0 * k), 17.0 * k, Color(Look.INK, 0.85 * a))


func _result(mid: Vector2, k: float, a: float) -> void:
	var place := int(_end[1])
	if place == 0:
		Icons.ring(self, "flag", mid, R * k, Color(Look.LOW, a), -1.0)
		return
	var alone := String(_end[6]) == "alone"
	var first := place == 1 and not alone
	var best := float(_end[4]) == 0.0 or float(_end[3]) < float(_end[4])
	var words := time(float(_end[3]))
	var big := nth(place) if not alone else ""
	var h := 36.0 * k
	var w := Look.wide(big, h) + (14.0 * k if big != "" else 0.0) + Look.wide(words, 24.0 * k) + (30.0 * k if best else 0.0)
	var at := mid + Vector2(-w * 0.5, 12.0 * k)
	Look.write(self, big, at, h, Color(Look.GO if first else Look.INK, a))
	at.x += Look.wide(big, h) + (14.0 * k if big != "" else 0.0)
	Look.write(self, words, at, 24.0 * k, Color(Look.GO if best else Look.INK, a))
	if best:
		Icons.draw(self, "star", at + Vector2(Look.wide(words, 24.0 * k) + 18.0 * k, -9.0 * k), 9.0 * k, Color(Look.GO, a), false)
