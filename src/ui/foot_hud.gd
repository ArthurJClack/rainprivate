extends Control
## On foot: breath and stamina while they matter, a dot to aim with. Redraws on change. What the buttons do is in
## prompts.gd.

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Cost := preload("res://src/core/cost.gd")
const INK := Color(0.92, 0.94, 0.92)
const LOW := Color(1.0, 0.45, 0.25)

var _said: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func tell(stamina: float, breath: float, aiming: bool, waiting: bool) -> void:
	var now := [snappedf(stamina, 0.02), snappedf(breath, 0.02), aiming, waiting]
	if now != _said:
		_said = now
		queue_redraw()


func _draw() -> void:
	if _said.is_empty():
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	var mid := size * 0.5
	if _said[2]:
		draw_circle(mid, 1.8 * k, INK)
	if _said[3]:
		VFont.draw(self, Vector2(mid.x - 60 * k, size.y - 120 * k), "LOADING", 14 * k, INK)
	var y := size.y - 60 * k
	for v: float in [_said[0], _said[1]]:
		if v < 0.99:
			var w := 150.0 * k
			draw_rect(Rect2(mid.x - w * 0.5, y, w, 3 * k), Color(0, 0, 0, 0.4))
			draw_rect(Rect2(mid.x - w * 0.5, y, w * v, 3 * k), LOW if v < 0.3 else INK)
			y -= 9 * k
	Cost.end(&"hud", t0)
