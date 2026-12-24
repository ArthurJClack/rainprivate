extends Control
## The small map, bottom left: the way we look is up (or north, hud/north_up), closer on foot, further out the faster we drive.
## Over it the time, the weather and the street.

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Chart := preload("res://src/ui/chart.gd")
const Sheet := preload("res://src/ui/map_sheet.gd")
const Cost := preload("res://src/core/cost.gd")
const SIZE := Vector2(206, 150)
const EDGE := Vector2(24, 44)      # from the left and the bottom
const ON_FOOT := 1.45              # px per m
const FAST := 0.62

var sheet := Sheet.new()
var marks: Array = []
var head := ""                     # what stands over it
var street := ""
var turn: Array = []               # [m to it, "LEFT", street], at the wheel with a mark on the map
var _frame := Control.new()        # cuts off what is outside
var _top := Control.new()
var _zoom := ON_FOOT
var _at := Vector2.ZERO
var _yaw := 0.0
var _now: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.clip_contents = true
	for c: Control in [_frame, _top]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	_frame.add_child(sheet)
	_frame.add_child(_top)
	_top.draw.connect(_icons)


func rect() -> Rect2:
	var k := Look.k(self)
	return Rect2(Vector2(EDGE.x * k, size.y - (EDGE.y + SIZE.y) * k).round(), (SIZE * k).round())


## at: ours, x and z. speed in m/s, below 0 on foot.
func tell(delta: float, at: Vector2, yaw: float, speed: float) -> void:
	var r := rect()
	_frame.position = r.position
	_frame.size = r.size
	_top.size = r.size
	var want := ON_FOOT if speed < 0.0 else lerpf(1.15, FAST, clampf(speed / 28.0, 0.0, 1.0))
	_zoom = lerpf(_zoom, want, 1.0 - exp(-2.0 * delta))
	_yaw = 0.0 if bool(Settings.value("hud/north_up")) else snappedf(yaw, 0.005)
	_at = at
	sheet.show_at(_at, _yaw, _px(), _mid())
	var far := 0 if turn.is_empty() else ceili(float(turn[0]) / 10.0) * 10
	var now := [r, head, street, far, turn.slice(1)]
	if now != _now:
		_now = now
		queue_redraw()
	_top.queue_redraw()


func _px() -> float:
	return _zoom * Look.k(self)


## We stand below the middle when the map turns: more to see ahead.
func _mid() -> Vector2:
	return _frame.size * Vector2(0.5, 0.5 if bool(Settings.value("hud/north_up")) else 0.64)


func to_map(p: Vector2) -> Vector2:
	return _mid() + ((p - _at) * _px()).rotated(_yaw)


func _icons() -> void:
	var t0 := Cost.begin()
	var k := Look.k(self)
	Chart.paint(_top, marks, to_map, _px(), _yaw, Rect2(Vector2.ZERO, _top.size), k)
	var n := _top.size * 0.5           # north, at the edge
	var p := Chart.edge(Rect2(Vector2.ZERO, _top.size).grow(-9.0 * k), n + Vector2(0, -9999).rotated(_yaw))
	VFont.draw(_top, p - Vector2(3, 4) * k, "N", 8 * k, Look.INK, 1.4 * k)
	_top.draw_rect(Rect2(Vector2.ZERO, _top.size), Color(Look.INK, 0.35), false, maxf(1.0, 1.5 * k))
	Cost.end(&"hud", t0)


func _draw() -> void:
	var k := Look.k(self)
	var r := rect()
	draw_rect(Rect2(r.position + Vector2(0, -38 * k), Vector2(r.size.x, 38 * k)), Look.DARK)
	VFont.draw(self, r.position + Vector2(7, -32) * k, head, 9 * k, Look.INK, 1.3 * k)
	VFont.draw(self, r.position + Vector2(7, -15) * k, VFont.fit(street, 9 * k, r.size.x - 14 * k), 9 * k, Color(Look.INK, 0.75), 1.3 * k)
	if turn.is_empty():
		return
	var feet := float(turn[0]) * 3.281
	var how := "NOW" if feet < 90.0 else "%d FT" % (ceili(feet / 50.0) * 50) if feet < 1000.0 else "%.1f MI" % (feet / 5280.0)
	draw_rect(Rect2(r.position + Vector2(0, -78 * k), Vector2(r.size.x, 36 * k)), Look.DARK)
	var s := -1.0 if String(turn[1]).ends_with("LEFT") else 1.0
	var a := r.position + Vector2(18, -60) * k
	draw_polyline(PackedVector2Array([a + Vector2(-s * 5, 12) * k, a + Vector2(-s * 5, -3) * k, a + Vector2(s * 8, -3) * k]), Look.GO, 3.0 * k)
	draw_polyline(PackedVector2Array([a + Vector2(s * 3, -9) * k, a + Vector2(s * 9, -3) * k, a + Vector2(s * 3, 3) * k]), Look.GO, 3.0 * k)
	VFont.draw(self, r.position + Vector2(38, -72) * k, how, 10 * k, Look.GO, 1.5 * k)
	VFont.draw(self, r.position + Vector2(38, -54) * k, VFont.fit(String(turn[2]), 8 * k, r.size.x - 45 * k), 8 * k, Look.INK, 1.2 * k)
