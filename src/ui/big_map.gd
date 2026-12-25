extends Control
## The whole map, over the picture: M opens it, the mouse or the right stick moves the cross, the wheel or the triggers zoom,
## fire sets our mark and aim takes it away. The world goes on meanwhile, and so do our feet. Names never lie on top of each
## other: districts come first, then streets, then shops, and one that finds no room is left out until one zooms in.

const Look := preload("res://src/ui/look.gd")
const Chart := preload("res://src/ui/chart.gd")
const Sheet := preload("res://src/ui/map_sheet.gd")
const Streets := preload("res://src/roads/streets.gd")
const Prompts := preload("res://src/ui/prompts.gd")
const Cost := preload("res://src/core/cost.gd")
const LEAST := 0.11
const MOST := 4.0
const PAST := 220.0                # px around the picture whose names count too, so none jumps while the map moves
const GRAB := 9.0                  # px: near enough to a mark to stick to it

var sheet := Sheet.new()
var marks: Array = []
var cross := Vector2.ZERO          # world x and z
var zoom := 0.9
var way_left := 0.0                # m along the way, 0: none
var _top := Control.new()
var _names: Array = []             # [name, at, angle, how wide it is for its height]
var _shops: Array = []             # [name, at, is the house left of its door, how wide]
var _areas: Array = []             # [name, at, 0, how wide]
var _taken: Array[Rect2] = []      # px: where a name stands already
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
			_names.append([_said(String(e.name)), at, turn, _wide(_said(String(e.name)))])
	for d: Dictionary in places.get("doors", []):
		if String(d.get("name", "")) != "":
			_shops.append([_said(String(d.name)), Vector2(float(d.x), float(d.z)), sin(float(d.yaw)) > 0.3, _wide(_said(String(d.name)))])
	for n: Array in places.get("names", []):
		_areas.append([String(n[0]), Vector2(float(n[1]), float(n[2])), 0.0, _wide(String(n[0]))])


static func _wide(t: String) -> float:
	return Look.wide(t, 100.0) / 100.0


## "1ST AVENUE" -> "1st Avenue", however many words it has.
static func _said(t: String) -> String:
	return " ".join(Array(t.split(" ", false)).map(func(w: String) -> String: return w if w in ["TV", "return Look.words(w))"] else Look.words(w)))


## One that is no door in a wall.
func add_shop(what: String, at: Vector3) -> void:
	_shops.append([_said(what), Vector2(at.x, at.z), true, _wide(_said(what))])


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
	_taken.clear()
	if zoom <= 0.6:
		for n: Array in _areas:
			var h := 16.0 * k
			for off: float in [0.0, 1.2, -1.2, 2.4]:      # crowded: a line further down or up
				if _name(n, to_map(n[1]) + Vector2(0, off * h), h, Look.INK):
					break
	else:
		var h := clampf(11.0 + 2.0 * zoom, 12.0, 16.0) * k
		for n: Array in _names:
			_name(n, to_map(n[1]), h, Look.INK)
	if zoom > 1.9:
		var h := 13.0 * k
		for s: Array in _shops:
			var p := to_map(s[1])
			if see.grow(PAST * k).has_point(p):
				_top.draw_circle(p, 2.4 * k, Look.GO)
				var half := float(s[3]) * h * 0.5 + 6.0 * k
				_name([s[0], s[1], 0.0, s[3]], p + Vector2(-half if bool(s[2]) else half, 0.0), h, Color(Look.INK, 0.8))
	Chart.paint(_top, marks, to_map, _px(), 0.0, see.grow(-14 * k), Look.k(self))
	var mid := size * 0.5
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_top.draw_line(mid + d * 5 * k, mid + d * 15 * k, Color(0, 0, 0, 0.6), 4 * k)
		_top.draw_line(mid + d * 5 * k, mid + d * 15 * k, Look.INK, 2 * k)
	var lk := Look.k(self)
	_top.draw_rect(Rect2(0, 0, size.x, 44 * lk), Color(Look.DARK, 0.8))
	Look.write(_top, _said(_where) if _where != "" else "Port Halloway", Vector2(26, 30) * lk, 22 * lk, Look.INK)
	var right := Chart.clock(Clock.game_s) + ("" if way_left <= 0.0 else "   " + far(way_left).to_lower() + " to go")
	Look.write(_top, right, Vector2(size.x - 26 * lk, 29 * lk), 18 * lk, Look.INK, 1)
	_top.draw_rect(Rect2(0, size.y - 38 * lk, size.x, 38 * lk), Color(Look.DARK, 0.8))
	var pad: bool = Prompts.Controls.pad
	var x := 26 * lk
	for b: Array in [["Mark", Prompts.cap("fire", pad, Prompts._sony)], ["Remove", Prompts.cap("aim", pad, Prompts._sony)], ["Zoom"] + (["L1", "R1"] if pad and Prompts._sony else (["LB", "RB"] if pad else ["MMB"])), ["Close", ("circle" if Prompts._sony else "B") if pad else Prompts.cap("map", false)]] + ([["Menu", Prompts.cap("map", true, Prompts._sony)]] if pad else []):
		for c: String in b.slice(1):
			var w := Prompts.cap_wide(c, lk)
			Prompts.button(_top, c, Rect2(x, size.y - (19.0 + Prompts.CAP * 0.5) * lk, w, Prompts.CAP * lk), 1.0, lk, false, 0.0)
			x += w + 6 * lk
		Look.write(_top, b[0], Vector2(x + 2 * lk, size.y - 13 * lk), 17 * lk, Look.INK)
		x += Look.wide(b[0], 17 * lk) + 26 * lk
	Cost.end(&"hud", t0)


## A name with its middle at p, turned like its street, if nothing stands there yet. n: a row of _names.
func _name(n: Array, p: Vector2, h: float, col: Color) -> bool:
	if not Rect2(Vector2.ZERO, size).grow(PAST * size.y / 720.0).has_point(p):
		return false
	var half := Vector2(float(n[3]) * h, h) * 0.5
	var turn := float(n[2])
	var c := absf(cos(turn))
	var s := absf(sin(turn))
	var box := Vector2(half.x * c + half.y * s, half.x * s + half.y * c)
	var r := Rect2(p - box, box * 2.0)
	for t in _taken:
		if t.intersects(r):
			return false
	_taken.append(r.grow(h * 0.12))
	_top.draw_set_transform(p, turn)
	Look.write(_top, n[0], Vector2(-half.x, h * 0.35), h, col)
	_top.draw_set_transform(Vector2.ZERO)
	return true


## Feet, then miles.
static func far(m: float) -> String:
	var ft := m * 3.28084
	return "%d FT" % (roundi(ft / 10.0) * 10) if ft < 1000.0 else "%.1f MI" % (ft / 5280.0)
