extends RefCounted
## Where things happen: counts in squares of 25 m, by kind. Fed by the debug tools while they are on, or from telemetry files.

const KINDS := ["crimes", "shots", "money", "deaths"]
const CELL := 25.0

static var now: RefCounted = null

var cells: Dictionary = {}         # kind -> {Vector2i: how many}


func add(kind: String, x: float, z: float, n: float = 1.0) -> void:
	var c := Vector2i(floori(x / CELL), floori(z / CELL))
	var d: Dictionary = cells.get_or_add(kind, {})
	d[c] = float(d.get(c, 0.0)) + n


## On a map: world meters, x right and z down.
func paint(c: CanvasItem, kind: String) -> void:
	var d: Dictionary = cells.get(kind, {})
	var top := 0.0
	for n: float in d.values():
		top = maxf(top, n)
	for q: Vector2i in d:
		var k := sqrt(float(d[q]) / top)
		c.draw_rect(Rect2(q.x * CELL, q.y * CELL, CELL, CELL), Color(1.0, 0.75 - 0.65 * k, 0.1, 0.25 + 0.5 * k))
