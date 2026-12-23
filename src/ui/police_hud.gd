extends Control
## What the police want from us: up to three shields, filled while they see us and blinking while they look, how the cuffs
## are going, and what just happened. Redraws on change.

const VFont := preload("res://src/ui/vfont.gd")
const Cost := preload("res://src/core/cost.gd")
const INK := Color(0.92, 0.94, 0.92)
const LOW := Color(1.0, 0.45, 0.25)
const BLUE := Color(0.42, 0.62, 1.0)
const DARK := Color(0.02, 0.03, 0.03, 0.55)
const WORDS := {"arrested": "ARRESTED", "lost": "YOU LOST THEM", "pull": "PULL OVER", "ticket": "YOU'RE FREE TO GO", "seized": "THEY FOUND IT", "ran": "", "down": ""}

var police: Node = null            # src/police/police.gd
var _now: Array = []
var _note := ""
var _sub := ""
var _left := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func note(what: String, sum: int) -> void:
	_note = String(WORDS.get(what, ""))
	_sub = "THEY TOOK YOUR GUNS%s" % (" AND A $%d FINE" % sum if sum > 0 else "") if what == "arrested" else ("$%d TICKET" % sum if what == "ticket" and sum > 0 else "")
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
	var now := [int(m.heat), bool(m.seen), blink, snappedf(float(m.cuff), 0.05), snappedf(float(m.left), 0.05)]
	if now != _now:
		_now = now
		queue_redraw()


func _draw() -> void:
	if _now.is_empty():
		return
	var t0 := Cost.begin()
	var k := size.y / 720.0
	var heat := int(_now[0])
	if heat > 0:
		var x := size.x - 40 * k
		var y := 40 * k
		for i in 3:
			_shield(Vector2(x - (2 - i) * 34 * k, y), 13 * k, i < heat, bool(_now[2]))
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


func _shield(at: Vector2, r: float, on: bool, lit: bool) -> void:
	var p := PackedVector2Array()
	for q: Vector2 in [Vector2(-1, -1), Vector2(-0.45, -0.82), Vector2(0, -1.12), Vector2(0.45, -0.82), Vector2(1, -1), Vector2(0.95, 0.2), Vector2(0.55, 0.85), Vector2(0, 1.25), Vector2(-0.55, 0.85), Vector2(-0.95, 0.2)]:
		p.append(at + q * r)
	draw_colored_polygon(p, BLUE if on and lit else DARK)
	p.append(p[0])
	draw_polyline(p, INK if on else Color(INK, 0.35), maxf(1.0, r * 0.12))
