extends RefCounted
## Speed humps on side streets and speed bumps in alleys. mark() decides where, once, when a map is baked, and leaves it in
## the edges (`humps`: m along each), so the mesh (src/bake/road_bake.gd), the drivers (src/traffic/) and the view all have the same ones.

const Graph := preload("res://src/roads/graph.gd")
const TABLE := "res://data/humps.json"
const SQUARE := 8.0

static var _table: Dictionary = {}

var _at: Dictionary = {}               # square -> [[middle, along, m wide to each side, row]]


static func rows() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		_table.erase("_schema")
	return _table


## towns: (x, z) -> bool, only there.
static func mark(g: Graph, towns: Callable) -> void:
	for i in g.edges.size():
		var e := g.edges[i]
		e.erase("humps")
		var row: Dictionary = rows().get(e.cls, {})
		if row.is_empty() or e.deck != "" or e.get("oneway", false):
			continue
		var free := float(e.length) - 2.0 * float(row.clear)
		if free < 0.0:
			continue
		var p: PackedVector3Array = e.points
		var mid := (p[0] + p[p.size() - 1]) * 0.5
		var r := RandomNumberGenerator.new()
		r.seed = hash("hump %d %d" % [roundi(mid.x), roundi(mid.z)])
		if r.randf() >= float(row.share) or not bool(towns.call(mid.x, mid.z)):
			continue
		var n := 1 + floori(free / float(row.apart))
		var list: Array = []
		for k in n:
			list.append(snappedf(float(row.clear) + free * (k + 0.5) / n, 0.01))
		e.humps = list


## [where, which way the road goes] `s` m along an edge.
static func spot(e: Dictionary, s: float) -> Array:
	var p: PackedVector3Array = e.points
	for k in p.size() - 1:
		var d := p[k].distance_to(p[k + 1])
		if s <= d or k == p.size() - 2:
			var dir := (p[k + 1] - p[k]) / maxf(d, 0.001)
			return [p[k] + dir * minf(s, d), dir]
		s -= d
	return [p[0], Vector3.FORWARD]


## m to each side of the middle that one reaches.
static func half(e: Dictionary) -> float:
	return float(e.width) * 0.5 - float(rows()[e.cls].edge)


## m high, `a` m along and `x` m across from its middle.
static func shape(row: Dictionary, wide: float, a: float, x: float) -> float:
	var long := float(row.long) * 0.5
	if absf(a) >= long or absf(x) >= wide:
		return 0.0
	return float(row.high) * 0.5 * (1.0 + cos(PI * a / long)) * minf((wide - absf(x)) / float(row.side), 1.0)


func _init(g: Graph) -> void:
	for e in g.edges:
		for s: float in e.get("humps", []):
			var at := spot(e, s)
			var m: Vector3 = at[0]
			var h := [m, at[1], half(e), rows()[e.cls]]
			var far := half(e) + float(h[3].long)
			for x in range(floori((m.x - far) / SQUARE), floori((m.x + far) / SQUARE) + 1):
				for z in range(floori((m.z - far) / SQUARE), floori((m.z + far) / SQUARE) + 1):
					(_at.get_or_add(Vector2i(x, z), []) as Array).append(h)


## m one stands above the road here. World coordinates.
func lift(x: float, z: float) -> float:
	for h: Array in _at.get(Vector2i(floori(x / SQUARE), floori(z / SQUARE)), []):
		var m: Vector3 = h[0]
		var dir: Vector3 = h[1]
		var dx := x - m.x
		var dz := z - m.z
		var up := shape(h[3], float(h[2]), dx * dir.x + dz * dir.z, dz * dir.x - dx * dir.z)
		if up > 0.0:
			return up
	return 0.0
