extends Control
## What is in the car we sit in: a line per kind of goods, how much of the room it takes, and whether people can see it.

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Cost := preload("res://src/core/cost.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Models := preload("res://src/vehicles/models.gd")
const Minimap := preload("res://src/ui/minimap.gd")
const WIDE := 172.0

var loads: Loads = null
var _now: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## car: the one we are in, 0: none.
func tell(car: int, model: String) -> void:
	var now: Array = []
	if loads != null and car != 0 and loads.manifest.has(car):
		var sum := {}
		for x: Array in loads.manifest[car]:
			var s: Array = sum.get_or_add(String(Loads.row_of(x[0]).name), [0, 1.0])
			s[0] = int(s[0]) + 1
			s[1] = minf(float(s[1]), float(x[1]))
		var list: Array = []
		for name_: String in sum:
			list.append([name_, sum[name_][0], sum[name_][1]])
		now = [list, clampf(loads.used(car) / maxf(float(Models.row(model).room), 1.0), 0.0, 1.0), Loads.in_the_open(model)]
	if now != _now:
		_now = now
		queue_redraw()


## How far it reaches from the left, 0 when there is nothing in it.
func right() -> float:
	return (Minimap.EDGE.x + Minimap.SIZE.x + 10.0 + WIDE) * Look.k(self) if not _now.is_empty() else 0.0


func _draw() -> void:
	if _now.is_empty():
		return
	var t0 := Cost.begin()
	var k := Look.k(self)
	var list: Array = _now[0]
	var w := WIDE * k
	var h := (38.0 + list.size() * 15.0) * k
	var at := Vector2((Minimap.EDGE.x + Minimap.SIZE.x + 10.0) * k, size.y - Minimap.EDGE.y * k - h)
	draw_rect(Rect2(at, Vector2(w, h)), Look.DARK)
	var open := bool(_now[2])
	VFont.draw(self, at + Vector2(8, 7) * k, "OPEN BED" if open else "IN THE BACK", 9 * k, Look.LOW if open else Look.INK, 1.3 * k)
	var y := at.y + 23 * k
	for r: Array in list:
		VFont.draw(self, Vector2(at.x + 8 * k, y), VFont.fit("%d %s" % [int(r[1]), r[0]], 8 * k, w - 50 * k), 8 * k, Look.INK, 1.2 * k)
		var worth := "%d%%" % roundi(float(r[2]) * 100.0)
		VFont.draw(self, Vector2(at.x + w - 8 * k - VFont.width(worth, 8 * k), y), worth, 8 * k, Look.LOW if float(r[2]) < 0.8 else Color(Look.INK, 0.7), 1.2 * k)
		y += 15 * k
	draw_rect(Rect2(at.x + 8 * k, y + 3 * k, w - 16 * k, 4 * k), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(at.x + 8 * k, y + 3 * k, (w - 16 * k) * float(_now[1]), 4 * k), Look.LOW if float(_now[1]) > 0.95 else Look.GO)
	Cost.end(&"hud", t0)
