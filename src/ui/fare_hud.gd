extends Control
## In the back of a cab: what the meter says, inside a ring that fills up along the way. And the dark while a ride is skipped.

const Look := preload("res://src/ui/look.gd")
const Icons := preload("res://src/ui/icons.gd")
const Cost := preload("res://src/core/cost.gd")
const R := 17.0

var above := 0.0                   # px at the bottom that something else takes
var _show := 0.0
var _dark := 0.0
var _pay := 0
var _done := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## pay: $ on the meter, below 0: no meter. done: 0 .. 1 of the way. dark: s it still is.
func tell(delta: float, pay: int, done: float, dark: float) -> void:
	var to := Look.fade(_show, pay >= 0, delta)
	var black := move_toward(_dark, 1.0 if dark > 0.35 else 0.0, delta / 0.35)
	done = snappedf(done, 0.01)
	if to != _show or black != _dark or pay >= 0 and (pay != _pay or done != _done):
		_show = to
		_dark = black
		if pay >= 0:
			_pay = pay
			_done = done
		queue_redraw()


func _draw() -> void:
	var t0 := Cost.begin()
	if _show > 0.0:
		var k := Look.k(self)
		var at := Vector2(size.x * 0.5 - 22.0 * k, size.y - maxf(above, 0.0) - (Look.EDGE + R) * k)
		Icons.ring(self, "cash", at, R * k, Color(Look.INK, _show), _done)
		Look.write(self, "$%d" % _pay, at + Vector2((R + 9.0) * k, 7.0 * k), 21.0 * k, Color(Look.INK, _show))
	if _dark > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, smoothstep(0.0, 1.0, _dark)))
	Cost.end(&"hud", t0)
