extends Control
## The needle while a hand is in somebody's pocket: let go on the green. What it shows is src/crime/pockets.gd `mine`.

const Look := preload("res://src/ui/look.gd")
const Cost := preload("res://src/core/cost.gd")
const Pockets := preload("res://src/crime/pockets.gd")
const WIDE := 168.0
const TALL := 13.0
const DARK := Color(0.03, 0.05, 0.055, 0.78)
const GOOD := Color(0.36, 0.86, 0.50)
const EDGE := Color(1.0, 0.72, 0.28, 0.45)
const INK := Color(0.96, 0.97, 0.94)

var _now: Dictionary = {}
var _at := Vector2.INF


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## at: on screen, where the pocket is.
func tell(mine: Dictionary, at: Vector2) -> void:
	if mine.is_empty() and _now.is_empty():
		return
	_now = mine
	_at = at
	queue_redraw()


func _draw() -> void:
	if _now.is_empty() or _at == Vector2.INF:
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	var r := Rect2((_at - Vector2(WIDE * 0.5, -26.0) * k).clamp(Vector2(20, 20) * k, size - Vector2(WIDE + 20, 60) * k), Vector2(WIDE, TALL) * k)
	draw_rect(r.grow(4.0 * k), DARK)
	if bool(_now.loose):
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(float(_now.t) / float(_now.s), 0.0, 1.0), r.size.y)), INK)
	else:
		var a := float(_now.mid) - float(_now.wide) * 0.5
		var close := float(Pockets.table().close)
		var from := maxf(a - close, 0.0)
		draw_rect(Rect2(r.position + Vector2(from * r.size.x, 0), Vector2((minf(a + float(_now.wide) + close, 1.0) - from) * r.size.x, r.size.y)), EDGE)
		draw_rect(Rect2(r.position + Vector2(a * r.size.x, 0), Vector2(float(_now.wide) * r.size.x, r.size.y)), GOOD)
		var x := r.position.x + Pockets.needle(float(_now.t), float(_now.s)) * r.size.x
		draw_rect(Rect2(x - 1.5 * k, r.position.y - 5.0 * k, 3.0 * k, r.size.y + 10.0 * k), INK)
	Cost.end(&"hud", t0)
