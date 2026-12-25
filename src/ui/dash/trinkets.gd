extends Control
## What stands on top of a dash: a dog that nods, a cup, a duck. Which ones is up to the car (its id), so everybody sees the
## same, and they lean, nod and slide with how it is driven. Rows: data/trinkets.json. Units and place are the dash's.

const Paint := preload("res://src/ui/dash/paint.gd")
const Face := preload("res://src/ui/dash/face.gd")
const PATH := "res://data/trinkets.json"
const MOST := 2
const ROOM := 26.0                 # units it can slide
const STEP := 4.0
const BIG := 1.35                  # times what the rows say
const NONE := 0.3                  # share of cars with nothing on it
const PULL := 9.81
const HOP := 3.0                   # m/s it has to change by at once to throw things up


class Thing:
	var row: Dictionary = {}
	var home := Vector2.ZERO           # where it stands, on the edge
	var edge := PackedFloat32Array()   # how high that is, every STEP from ROOM left of it to ROOM right
	var x := 0.0                       # it has slid from there
	var vx := 0.0
	var y := 0.0                       # in the air
	var vy := 0.0
	var a := 0.0                       # rad it leans, or its head does
	var va := 0.0


static var _rows: Dictionary = {}
var things: Array[Thing] = []
var dark := false
var _vel := Vector3.ZERO
var _g := Vector2.ZERO             # to the right and up, in g, smoothed
var _new := true
var _still := 0.0                  # s nothing has moved


static func rows() -> Dictionary:
	if _rows.is_empty():
		_rows = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_rows.erase("_schema")
	return _rows


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## What that car has standing on its dash: ids of rows, at most MOST.
static func of(id: int, model: String) -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = id * 2654435 + 101
	var out: Array = []
	if dice.randf() < NONE:
		return out
	var pool: Dictionary = {}
	for t: String in rows():
		var only: Array = rows()[t].get("cars", [])
		if only.has(model) or only.is_empty():
			pool[t] = float(rows()[t].weight) * (4.0 if not only.is_empty() else 1.0)
	for n in (MOST if dice.randf() < 0.4 else 1):
		var all := 0.0
		for t: String in pool:
			all += float(pool[t])
		var at := dice.randf() * all
		for t: String in pool:
			at -= float(pool[t])
			if at <= 0.0:
				out.append(t)
				pool.erase(t)
				break
	return out


## Another car: other things, on the top edge of that design, clear of its middle.
func dress(id: int, model: String, design: Dictionary) -> void:
	things.clear()
	_new = true
	if not design.has("size"):
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = id * 31 + 7
	var wide := float(design.size[0])
	var side := -1.0 if dice.randf() < 0.5 else 1.0
	for t: String in of(id, model):
		var one := Thing.new()
		one.row = rows()[t]
		var x := wide * (0.5 + side * dice.randf_range(0.27, 0.36))
		one.home = Vector2(x, top(design, x))
		for n in int(ROOM * 2.0 / STEP) + 1:
			one.edge.append(top(design, clampf(x - ROOM + n * STEP, 6.0, wide - 6.0)))
		things.append(one)
		side = -side
	queue_redraw()


## How high a design is at x, in its units from the top.
static func top(design: Dictionary, x: float) -> float:
	var y := float(design.size[1])
	for p: Dictionary in design.parts:
		if p.k != "panel" or x < float(p.at[0]) or x > float(p.at[0]) + float(p.size[0]):
			continue
		var r: Variant = p.get("r", 0.0)
		var line := Paint.plate(Rect2(float(p.at[0]), float(p.at[1]), float(p.size[0]), float(p.size[1])), r if r is Array else [r, r, r, r], float(p.get("arch", 0.0)), float(p.get("slant", 0.0)))
		for i in line.size():
			var a := line[i]
			var b := line[(i + 1) % line.size()]
			if minf(a.x, b.x) <= x and maxf(a.x, b.x) >= x and absf(a.x - b.x) > 0.001:
				y = minf(y, lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))
	return y


## Every frame: vel and q are the car's.
func feel(delta: float, vel: Vector3, q: Quaternion) -> void:
	if things.is_empty() or delta <= 0.0:
		return
	if _new:
		_new = false
		_vel = vel
		_g = Vector2.ZERO
	var jump := vel - _vel
	_vel = vel
	var way := q.inverse() * jump
	if jump.length() > 60.0:           # it was put somewhere else
		return
	var dt := minf(delta, 0.05)
	_g = _g.lerp(Vector2(way.x / delta, way.y / delta) / PULL, 1.0 - exp(-10.0 * dt))
	var ahead := clampf(way.z / delta / PULL, -1.5, 1.5)      # + = braking
	var moved := false
	for t in things:
		var how := String(t.row.moves)
		if absf(way.y) > HOP * 0.4 or jump.length() > HOP:
			t.vy = maxf(t.vy, minf(jump.length() * 16.0, 110.0))
		if t.y > 0.0 or t.vy > 0.0:
			t.y += t.vy * dt
			t.vy -= 420.0 * dt
			if t.y <= 0.0:
				t.y = 0.0
				t.vy = -t.vy * 0.25 if t.vy < -40.0 else 0.0
				t.va += signf(_g.x + 0.01) * 1.5
		var to := clampf(-_g.x * float(t.row.get("lean", 0.5)) - ahead * float(t.row.get("nod", 0.0)), -0.7, 0.7)
		var stiff := float(t.row.get("spring", 160.0))
		t.va += ((to - t.a) * stiff - t.va * float(t.row.get("damp", 5.0))) * dt
		t.a = clampf(t.a + t.va * dt, -0.9, 0.9)
		if how == "slides":
			var rub := float(t.row.get("rub", 0.35))
			if absf(_g.x) > rub or absf(t.vx) > 1.0:
				t.vx += (-_g.x * 300.0 - signf(t.vx) * rub * 200.0) * dt
				t.vx *= exp(-1.5 * dt)
			else:
				t.vx = 0.0
			t.x += t.vx * dt
			if absf(t.x) > ROOM:
				t.x = signf(t.x) * ROOM
				t.vx *= -0.3
		moved = moved or absf(t.va) > 0.02 or absf(t.vx) > 0.5 or t.y > 0.0
	_still = 0.0 if moved else _still + dt
	if _still < 0.3:
		queue_redraw()


func _draw() -> void:
	for t in things:
		var u := (t.x + ROOM) / STEP
		var n := clampi(floori(u), 0, t.edge.size() - 2)
		var at := Vector2(t.home.x + t.x, lerpf(t.edge[n], t.edge[n + 1], u - n) - t.y + 0.8)
		var how := String(t.row.moves)
		var foot := Transform2D(t.a if how == "leans" else 0.0, Vector2(BIG, BIG), 0.0, at)
		draw_set_transform_matrix(foot)
		_shapes(t.row.get("base", []))
		if t.row.has("head"):
			var neck := Vector2(float(t.row.neck[0]), float(t.row.neck[1]))
			draw_set_transform_matrix(foot * Transform2D(t.a, neck) * Transform2D(0.0, -neck))
			_shapes(t.row.head)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## [what, color, numbers ...]: o x y r (rx ry), p x y x y ..., l width x y x y ...
func _shapes(list: Array) -> void:
	for s: Array in list:
		var c := Color(String(s[1]))
		c = Paint.shade(c, Face.DIM) if dark else c
		match String(s[0]):
			"o":
				var r := Vector2(float(s[4]), float(s[5]) if s.size() > 5 else float(s[4]))
				var p := PackedVector2Array()
				for i in 20:
					p.append(Vector2(float(s[2]), float(s[3])) + Vector2.from_angle(i * TAU / 20.0) * r)
				_shape(p, c)
			"p":
				_shape(_points(s, 2), c)
			"l":
				draw_polyline(_points(s, 3), c, float(s[2]), true)


func _shape(p: PackedVector2Array, c: Color) -> void:
	draw_colored_polygon(p, c)
	var edge := p.duplicate()
	edge.append(p[0])
	draw_polyline(edge, Paint.shade(c, 0.6), 0.5, true)


static func _points(s: Array, from: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in range(from, s.size() - 1, 2):
		p.append(Vector2(float(s[i]), float(s[i + 1])))
	return p
