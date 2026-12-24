extends Control
## The whole map, over the picture: M opens it, the mouse or the right stick moves the cross, the wheel or the triggers zoom,
## fire sets our mark and aim takes it away. The world goes on meanwhile, and so do our feet.

const VFont := preload("res://src/ui/vfont.gd")
const Look := preload("res://src/ui/look.gd")
const Chart := preload("res://src/ui/chart.gd")
const Sheet := preload("res://src/ui/map_sheet.gd")
const Streets := preload("res://src/roads/streets.gd")
const Prompts := preload("res://src/ui/prompts.gd")
const Cost := preload("res://src/core/cost.gd")
const LEAST := 0.11
const MOST := 4.0
const GRAB := 9.0                  # px: near enough to a mark to stick to it

var sheet := Sheet.new()
var marks: Array = []
var cross := Vector2.ZERO          # world x and z
var zoom := 0.9
var way_left := 0.0                # m along the way, 0: none
var _top := Control.new()
var _names: Array = []             # [name, at, angle]
var _shops: Array = []             # [name, at, is the house left of its door]
var _where := ""
var _edge := Rect2(-1500, -1500, 3000, 3000)
var _asked := Vector2.INF


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false
	add_child(sheet)
	_top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top)
	_top.draw.connect(_over)


func setup(places: Dictionary, graph: Sheet.Graph) -> void:
	sheet.places = places
	for r: Array in places.get("land", []):
		_edge = _edge.expand(Vector2(float(r[0]), float(r[1]))).expand(Vector2(float(r[2]), float(r[3])))
	sheet.graph = graph
	var runs := {}                     # street -> its longest stretches, a name every 300 m or so
	if graph != null:
		for e: Dictionary in graph.edges:
			if String(e.name) == "" or e.cls == "alley" or String(e.deck) in Sheet.Graph.HIDDEN:
				continue
			var p: PackedVector3Array = e.points
			var a := p[p.size() / 2]
			var at := Vector2(a.x, a.z)
			var have: Array = runs.get_or_add(e.name, [])
			if float(e.length) < 60.0 or have.any(func(q: Vector2) -> bool: return q.distance_to(at) < 270.0):
				continue
			have.append(at)
			var d := p[-1] - p[0]
			var turn := atan2(d.z, d.x)
			if absf(turn) > PI * 0.5 + 0.01:
				turn = wrapf(turn + PI, -PI, PI)
			_names.append([String(e.name), at, turn])
	for d: Dictionary in places.get("doors", []):
		if String(d.get("name", "")) != "":
			_shops.append([String(d.name), Vector2(float(d.x), float(d.z)), sin(float(d.yaw)) > 0.3])


## One that is no door in a wall.
func add_shop(what: String, at: Vector3) -> void:
	_shops.append([what, Vector2(at.x, at.z), true])


func open(at: Vector2) -> void:
	visible = true
	cross = at
	_asked = Vector2.INF


func shut() -> void:
	visible = false


func move(px: Vector2) -> void:
	cross += px / _px()
	cross = cross.clamp(_edge.position, _edge.end)


func closer(by: float) -> void:
	zoom = clampf(zoom * pow(1.25, by), LEAST, MOST)


func _px() -> float:
	return zoom * size.y / 720.0


func to_map(p: Vector2) -> Vector2:
	return size * 0.5 + (p - cross) * _px()


## The mark under the cross, if any: where a new pin goes.
func snapped_to() -> Vector2:
	for m: Dictionary in marks:
		if m.kind in ["goal", "pin", "mate"] and to_map(m.at).distance_to(size * 0.5) < GRAB * size.y / 720.0:
			return m.at
	return cross


func tell(graph: Sheet.Graph) -> void:
	if not visible:
		return
	sheet.show_at(cross, 0.0, _px(), size * 0.5)
	if graph != null and (_asked == Vector2.INF or _asked.distance_to(cross) > 4.0):
		_asked = cross
		var n := Streets.nearest(graph, Vector3(cross.x, 0, cross.y) * Vector3(1, 1, 1), false, true)
		_where = String(graph.edges[int(n.edge)].name) if not n.is_empty() and Vector2(n.at.x, n.at.z).distance_to(cross) < 60.0 else ""
	_top.queue_redraw()


func _over() -> void:
	var t0 := Cost.begin()
	var k := size.y / 720.0
	var see := Rect2(Vector2.ZERO, size)
	for n: Array in _names:
		var p := to_map(n[1])
		if see.has_point(p) and zoom > 0.6:
			var h := 8.0 * k
			var t := String(n[0])
			_top.draw_set_transform_matrix(Transform2D(float(n[2]), p))
			_text(t, Vector2(-VFont.width(t, h) * 0.5, -h * 0.5), h, Color(0.03, 0.04, 0.04), Transform2D(float(n[2]), p))
	if zoom <= 0.6:
		for n: Array in sheet.places.get("names", []):
			var h := 9.0 * k
			var t := String(n[0]).to_upper()
			VFont.draw(_top, to_map(Vector2(float(n[1]), float(n[2]))) - Vector2(VFont.width(t, h), h) * 0.5, t, h, Look.INK, 1.7 * k)
	if zoom > 1.9:
		for s: Array in _shops:
			var p := to_map(s[1])
			if see.has_point(p):
				_top.draw_circle(p, 2.0 * k, Look.GO)
				VFont.draw(_top, p + Vector2(-5 * k - VFont.width(String(s[0]), 7 * k) if bool(s[2]) else 5 * k, -4 * k), String(s[0]), 7 * k, Color(Look.INK, 0.85), 1.0)
	Chart.paint(_top, marks, to_map, _px(), 0.0, see.grow(-14 * k), Look.k(self))
	var mid := size * 0.5
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_top.draw_line(mid + d * 5 * k, mid + d * 15 * k, Color(0, 0, 0, 0.6), 4 * k)
		_top.draw_line(mid + d * 5 * k, mid + d * 15 * k, Look.INK, 2 * k)
	var lk := Look.k(self)
	_top.draw_rect(Rect2(0, 0, size.x, 44 * lk), Color(Look.DARK, 0.8))
	VFont.draw(_top, Vector2(26, 14) * lk, _where if _where != "" else "PORT HALLOWAY", 14 * lk, Look.INK, 1.8 * lk)
	var right := Chart.clock(Clock.game_s) + ("" if way_left <= 0.0 else "   " + far(way_left) + " TO GO")
	VFont.draw(_top, Vector2(size.x - 26 * lk - VFont.width(right, 11 * lk), 16 * lk), right, 11 * lk, Look.INK, 1.5 * lk)
	var pad: bool = Prompts.Controls.pad
	var foot := "   ".join(["%s  MARK" % Prompts.cap("fire", pad), "%s  REMOVE" % Prompts.cap("aim", pad), "%s  ZOOM" % ("LB RB" if pad else "WHEEL"), "%s  CLOSE" % Prompts.cap("map", pad)])
	_top.draw_rect(Rect2(0, size.y - 38 * lk, size.x, 38 * lk), Color(Look.DARK, 0.8))
	VFont.draw(_top, Vector2(26 * lk, size.y - 25 * lk), foot, 10 * lk, Look.INK, 1.4 * lk)
	Cost.end(&"hud", t0)


## The stroke font, turned along a street.
func _text(t: String, at: Vector2, h: float, col: Color, xf: Transform2D) -> void:
	_top.draw_set_transform_matrix(xf * Transform2D(0.0, at))
	_top.draw_multiline(VFont._segments(t, h, 1.6, 0.0), col, 1.6 * size.y / 720.0)
	_top.draw_set_transform_matrix(Transform2D())


## Feet, then miles.
static func far(m: float) -> String:
	var ft := m * 3.28084
	return "%d FT" % (roundi(ft / 10.0) * 10) if ft < 1000.0 else "%.1f MI" % (ft / 5280.0)
