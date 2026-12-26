extends Control
## What the police want from us, top right: a shield for each step of heat, lit while they see us and blinking while they
## look, a line under them that runs out. Below, for a moment after it changed: what they go by, a symbol each. What still
## fits us is bright, what we have changed since is struck out. And how the cuffs are going. The words for it are on the
## phone (Nobody). Redraws on change.

const Look := preload("res://src/ui/look.gd")
const Icons := preload("res://src/ui/icons.gd")
const Notices := preload("res://src/ui/notices.gd")
const Cost := preload("res://src/core/cost.gd")
const KINDS := {"face": "face", "top": "shirt", "pants": "pants", "blood": "blood", "dye": "paint", "hat": "hat", "mask": "mask", "bag": "bag", "build": "person", "hair": "hair", "beard": "face", "car": "car", "plate": "plate"}
const STAYS := 7.0                 # s
const STEP := 30.0

var police: Node = null            # src/police/police.gd
var notices: Notices = null
var peek := false                  # the wheel button is held: show it all
var _now: Array = []
var _known: Array = []             # [symbol, fits]
var _left := 0.0
var _shown := 0.0
var _heat := 0.0                   # 0 .. 1: the shields are there


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func note(what: String, sum: int) -> void:
	if what == "arrested":             # that has the whole screen: busted.gd
		notices.remember(what, sum)
		return
	notices.event("bribed" if what == "paid" else what, sum)


## What all agencies together go by: [[symbol, does it still fit], ...]
static func known(all: Array) -> Array:
	var out := {}
	for a: Array in all:
		for r: Array in a[2]:
			if r.size() > 2 and KINDS.has(r[2]):
				out[KINDS[r[2]]] = bool(out.get(KINDS[r[2]], false)) or bool(r[1])
	return out.keys().map(func(k: String) -> Array: return [k, out[k]])


## px from the top that are taken.
func below() -> float:
	var k := Look.k(self)
	return (Look.EDGE + 34.0 * _heat + 36.0 * _shown) * k


func _process(delta: float) -> void:
	if police == null:
		return
	var m: Dictionary = police.me
	var heat := int(m.heat)
	var list := known(police.knows) if heat > 0 else []
	if list != _known and not list.is_empty():
		_left = STAYS
	_left = maxf(_left - delta, 0.0) if heat > 0 else 0.0
	if not list.is_empty() or _shown <= 0.0:
		_known = list
	_shown = Look.fade(_shown, (_left > 0.0 or peek) and not list.is_empty(), delta)
	_heat = Look.fade(_heat, heat > 0, delta)
	var lit := bool(m.seen) or fmod(Time.get_ticks_msec() / 1000.0, 0.9) < 0.55
	var now := [heat if heat > 0 else (int(_now[0]) if not _now.is_empty() else 0), bool(m.seen), lit or heat == 0, snappedf(float(m.cuff), 0.02), snappedf(float(m.left), 0.02), _shown, _heat, _known]
	if now != _now:
		_now = now
		queue_redraw()


func _draw() -> void:
	if _now.is_empty():
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	var right := size.x - Look.EDGE * k
	if _heat > 0.0:
		var y := (Look.EDGE + 12.0) * k
		var n := int(_now[0])
		for i in n:
			Icons.draw(self, "shield", Vector2(right - (n - i - 0.5) * 25.0 * k, y), 10.5 * k, Color(Look.BLUE if bool(_now[2]) else Color(0.75, 0.8, 0.85, 0.55), (1.0 if bool(_now[2]) else 0.55) * _heat))
		if not bool(_now[1]):
			var w := n * 25.0 * k
			draw_rect(Rect2(right - w, y + 16.0 * k, w, 2.5 * k), Color(0, 0, 0, 0.4 * _heat))
			draw_rect(Rect2(right - w * float(_now[4]), y + 16.0 * k, w * float(_now[4]), 2.5 * k), Color(Look.INK, _heat))
	if _shown > 0.0:
		var y := (Look.EDGE + 34.0 + 14.0) * k
		var x := right - 12.0 * k
		for i in range(_known.size() - 1, -1, -1):
			var fits := bool(_known[i][1])
			var c := Vector2(x, y)
			Icons.ring(self, _known[i][0], c, 12.0 * k, Color(Look.INK, _shown * (1.0 if fits else 0.4)), -1.0, Color(0.62, 0.10, 0.08, 0.85) if fits else Color(0, 0, 0, 0.4))
			if not fits:
				draw_line(c + Vector2(-8, 8) * k, c + Vector2(8, -8) * k, Color(Look.INK, 0.8 * _shown), 1.8 * k, true)
			x -= STEP * k
	if float(_now[3]) > 0.02:
		Icons.ring(self, "cuffs", Vector2(size.x * 0.5, size.y * 0.64), 25.0 * k, Look.LOW, float(_now[3]))
	Cost.end(&"hud", t0)
