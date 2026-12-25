extends Control
## On foot: a dot to aim with, and a ring that turns while the ground is still loading. Stamina and breath go to status.gd.

const Look := preload("res://src/ui/look.gd")
const Status := preload("res://src/ui/status.gd")
const Cost := preload("res://src/core/cost.gd")

var status: Status = null
var _said: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func tell(stamina: float, breath: float, aiming: bool, waiting: bool) -> void:
	for v: Array in [["stamina", "bolt", stamina], ["breath", "lungs", breath]]:
		status.put(v[0], v[1], v[2], Look.LOW if float(v[2]) < 0.3 else Look.INK, float(v[2]) < 0.99, true, 1.5)
	var now := [aiming, waiting]
	if now != _said:
		_said = now
		queue_redraw()
	elif waiting:
		queue_redraw()


func _draw() -> void:
	if _said.is_empty():
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	if _said[0]:
		draw_circle(size * 0.5, 2.6 * k, Color(0, 0, 0, 0.4), true, -1.0, true)
		draw_circle(size * 0.5, 1.7 * k, Look.INK, true, -1.0, true)
	if _said[1]:
		var a := fmod(Time.get_ticks_msec() / 1000.0, 1.0) * TAU
		var at := Vector2(size.x * 0.5, size.y - 60.0 * k)
		draw_arc(at, 11.0 * k, 0.0, TAU, 32, Color(0, 0, 0, 0.4), 3.0 * k, true)
		draw_arc(at, 11.0 * k, a, a + 1.8, 16, Look.INK, 3.0 * k, true)
	Cost.end(&"hud", t0)
